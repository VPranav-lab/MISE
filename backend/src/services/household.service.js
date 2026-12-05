import { sequelize } from '../config/database.js';
import { Transaction } from 'sequelize';

import userRepository from '../repositories/user.repository.js';
import workspaceRepository from '../repositories/workspace.repository.js';
import householdRepository from '../repositories/household.repository.js';
import householdMemberRepository from '../repositories/householdMember.repository.js';
import householdInvitationRepository from '../repositories/householdInvitation.repository.js';
import workspaceDataRepository from '../repositories/workspaceData.repository.js';
import lowStockShoppingRepository from '../repositories/lowStockShopping.repository.js';
import lowStockShoppingService from './lowStockShopping.service.js';
import monthlyPlanClosureService from './monthlyPlanClosure.service.js';

import {
    generateInvitationCode
} from '../utils/invitationCode.utils.js';

import AppError from '../utils/AppError.js';

const getVerifiedUser = async (userId, transaction) => {
    const user = await userRepository.findByIdForUpdate(
        userId,
        transaction
    );

    if (!user?.emailVerifiedAt) {
        throw new AppError(
            'Authentication required',
            401,
            'UNAUTHORIZED'
        );
    }

    return user;
};

const createHousehold = async (
    userId,
    { name, timezone }
) => {
    return sequelize.transaction(async (transaction) => {
        const user = await getVerifiedUser(
            userId,
            transaction
        );

        const membership =
            await householdMemberRepository.findByUserId(
                userId,
                transaction
            );

        if (membership) {
            throw new AppError(
                'You already belong to a household',
                409,
                'ALREADY_IN_HOUSEHOLD'
            );
        }

        const personalWorkspace =
            await workspaceRepository.findPersonalByUserId(
                userId,
                transaction
            );

        if (!personalWorkspace) {
            throw new Error('Personal workspace not found');
        }

        const workspaceTimezone =
            timezone || personalWorkspace.timezone;

        const workspace = await workspaceRepository.create(
            {
                workspaceType: 'HOUSEHOLD',
                createdByUserId: userId,
                timezone: workspaceTimezone
            },
            transaction
        );

        const invitationCode = generateInvitationCode();

        const household = await householdRepository.create(
            {
                workspaceId: workspace.id,
                name,
                invitationCode,
                invitationCodeUpdatedAt: new Date()
            },
            transaction
        );

        await householdMemberRepository.create(
            {
                householdId: household.id,
                userId,
                role: 'ADMIN'
            },
            transaction
        );

        await householdInvitationRepository.cancelPendingForInvitee(
            userId,
            transaction
        );

        if (!user.onboardingCompletedAt) {
            await workspaceRepository.updateById(
                personalWorkspace.id,
                {
                    timezone: workspaceTimezone
                },
                transaction
            );

            await userRepository.updateById(
                userId,
                {
                    onboardingCompletedAt: new Date()
                },
                transaction
            );
        }

        return {
            onboardingCompleted: true,
            nextScreen: 'MAIN_APP',
            workspace: {
                id: String(workspace.id),
                mode: 'HOUSEHOLD',
                timezone: workspace.timezone,
                household: {
                    id: String(household.id),
                    name: household.name,
                    role: 'ADMIN'
                }
            },
            invitationCode
        };
    });
};

const getInvitationCode = async (userId) => {
    return withHouseholdAccess(
        userId,
        false,
        async ({ household, transaction }) => {
            const currentHousehold =
                await householdRepository.findByIdWithInvitationCode(
                    household.id,
                    transaction
                );

            if (!currentHousehold) {
                throw new AppError(
                    'Household not found',
                    404,
                    'HOUSEHOLD_NOT_FOUND'
                );
            }

            return {
                householdId: String(currentHousehold.id),
                householdName: currentHousehold.name,
                invitationCode: currentHousehold.invitationCode,
                updatedAt:
                    currentHousehold.invitationCodeUpdatedAt
            };
        }
    );
};

const serializeInvitationUser = (user) => ({
    id: String(user.id),
    username: user.username,
    firstName: user.firstName,
    lastName: user.lastName
});

const requireHouseholdMembership = async (
    userId,
    transaction
) => {
    const membership =
        await householdMemberRepository.findByUserId(
            userId,
            transaction
        );

    if (!membership) {
        throw new AppError(
            'You do not belong to a household',
            403,
            'HOUSEHOLD_MEMBERSHIP_REQUIRED'
        );
    }

    return membership;
};

const lockCurrentHousehold = async (
    userId,
    transaction
) => {
    const membership =
        await requireHouseholdMembership(
            userId,
            transaction
        );

    const household =
        await householdRepository.findByIdForUpdate(
            membership.householdId,
            transaction
        );

    if (!household) {
        throw new AppError(
            'Household not found',
            404,
            'HOUSEHOLD_NOT_FOUND'
        );
    }

    const currentMembership =
        await householdMemberRepository.findByHouseholdAndUser(
            household.id,
            userId,
            transaction
        );

    if (!currentMembership) {
        throw new AppError(
            'Household membership is required',
            403,
            'HOUSEHOLD_MEMBERSHIP_REQUIRED'
        );
    }

    return household;
};

const sendInvitation = async (userId, { username }) => {
    await requireHouseholdMembership(userId);

    const target =
        await userRepository.findByUsername(username);

    if (!target?.emailVerifiedAt) {
        throw new AppError(
            'Eligible user not found',
            404,
            'USER_NOT_FOUND'
        );
    }

    const inviterId = String(userId);
    const inviteeId = String(target.id);

    if (inviterId === inviteeId) {
        throw new AppError(
            'You cannot invite yourself',
            400,
            'CANNOT_INVITE_SELF'
        );
    }

    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const userIds = [inviterId, inviteeId].sort(
                (a, b) => BigInt(a) < BigInt(b) ? -1 : 1
            );

            const lockedUsers = new Map();

            for (const id of userIds) {
                const user =
                    await userRepository.findByIdForUpdate(
                        id,
                        transaction
                    );

                lockedUsers.set(id, user);
            }

            const inviter = lockedUsers.get(inviterId);
            const invitee = lockedUsers.get(inviteeId);

            if (
                !inviter?.emailVerifiedAt ||
                !inviter.onboardingCompletedAt
            ) {
                throw new AppError(
                    'Household access is required',
                    403,
                    'HOUSEHOLD_ACCESS_REQUIRED'
                );
            }

            if (
                !invitee?.emailVerifiedAt ||
                invitee.username.toLowerCase() !==
                    username.toLowerCase()
            ) {
                throw new AppError(
                    'Eligible user not found',
                    404,
                    'USER_NOT_FOUND'
                );
            }

            const household =
                await lockCurrentHousehold(
                    inviterId,
                    transaction
                );

            const inviteeMembership =
                await householdMemberRepository.findByUserId(
                    inviteeId,
                    transaction
                );

            if (inviteeMembership) {
                throw new AppError(
                    'This user already belongs to a household',
                    409,
                    'INVITEE_ALREADY_IN_HOUSEHOLD'
                );
            }

            const existingInvitation =
                await householdInvitationRepository.findPending(
                    household.id,
                    inviteeId,
                    transaction
                );

            if (existingInvitation) {
                throw new AppError(
                    'A pending invitation already exists',
                    409,
                    'INVITATION_ALREADY_EXISTS'
                );
            }

            const invitation =
                await householdInvitationRepository.create(
                    {
                        householdId: household.id,
                        inviterUserId: inviterId,
                        inviteeUserId: inviteeId,
                        status: 'PENDING'
                    },
                    transaction
                );

            return {
                id: String(invitation.id),
                household: {
                    id: String(household.id),
                    name: household.name
                },
                inviter: serializeInvitationUser(inviter),
                invitee: serializeInvitationUser(invitee),
                status: invitation.status,
                createdAt: invitation.createdAt
            };
        }
    );
};

const getSentInvitations = async (userId) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            await getVerifiedUser(
                userId,
                transaction
            );

            const household =
                await lockCurrentHousehold(
                    userId,
                    transaction
                );

            const invitations =
                await householdInvitationRepository.findPendingSent(
                    household.id,
                    transaction
                );

            return {
                household: {
                    id: String(household.id),
                    name: household.name
                },
                invitations: invitations.map((invitation) => ({
                    id: String(invitation.id),
                    inviter: serializeInvitationUser(
                        invitation.inviter
                    ),
                    invitee: serializeInvitationUser(
                        invitation.invitee
                    ),
                    status: invitation.status,
                    createdAt: invitation.createdAt
                }))
            };
        }
    );
};

const getReceivedInvitations = async (userId) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            await getVerifiedUser(
                userId,
                transaction
            );

            const membership =
                await householdMemberRepository.findByUserId(
                    userId,
                    transaction
                );

            if (membership) {
                throw new AppError(
                    'Household members cannot receive invitations',
                    403,
                    'ALREADY_IN_HOUSEHOLD'
                );
            }

            const invitations =
                await householdInvitationRepository.findPendingReceived(
                    userId,
                    transaction
                );

            return {
                invitations: invitations.map((invitation) => ({
                    id: String(invitation.id),
                    household: {
                        id: String(invitation.household.id),
                        name: invitation.household.name
                    },
                    inviter: serializeInvitationUser(
                        invitation.inviter
                    ),
                    status: invitation.status,
                    createdAt: invitation.createdAt
                }))
            };
        }
    );
};

const requirePersonalUser = async (
    userId,
    transaction
) => {
    const user = await getVerifiedUser(
        userId,
        transaction
    );

    const membership =
        await householdMemberRepository.findByUserId(
            userId,
            transaction
        );

    if (membership) {
        throw new AppError(
            'You already belong to a household',
            409,
            'ALREADY_IN_HOUSEHOLD'
        );
    }

    return user;
};

const completeHouseholdJoin = async (
    user,
    household,
    invitation,
    timezone,
    transaction
) => {
    const workspace =
        await workspaceRepository.findById(
            household.workspaceId,
            transaction
        );

    if (
        !workspace ||
        workspace.workspaceType !== 'HOUSEHOLD'
    ) {
        throw new Error('Household workspace not found');
    }

    const personalWorkspace =
        await workspaceRepository.findPersonalByUserId(
            user.id,
            transaction
        );

    if (!personalWorkspace) {
        throw new Error('Personal workspace not found');
    }

    await householdMemberRepository.create(
        {
            householdId: household.id,
            userId: user.id,
            role: 'MEMBER'
        },
        transaction
    );

    if (invitation) {
        const [affectedRows] =
            await householdInvitationRepository.updatePendingStatus(
                invitation.id,
                'ACCEPTED',
                transaction
            );

        if (affectedRows !== 1) {
            throw new AppError(
                'Invitation is no longer pending',
                409,
                'INVITATION_NOT_PENDING'
            );
        }
    }

    await householdInvitationRepository.cancelPendingForInvitee(
        user.id,
        transaction
    );

    if (!user.onboardingCompletedAt) {
        await workspaceRepository.updateById(
            personalWorkspace.id,
            {
                timezone: timezone || workspace.timezone
            },
            transaction
        );

        await userRepository.updateById(
            user.id,
            {
                onboardingCompletedAt: new Date()
            },
            transaction
        );
    }

    return {
        onboardingCompleted: true,
        nextScreen: 'MAIN_APP',
        workspace: {
            id: String(workspace.id),
            mode: 'HOUSEHOLD',
            timezone: workspace.timezone,
            household: {
                id: String(household.id),
                name: household.name,
                role: 'MEMBER'
            }
        }
    };
};

const joinHousehold = async (
    userId,
    { invitationCode, timezone }
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const user =
                await requirePersonalUser(
                    userId,
                    transaction
                );

            const existingHousehold =
                await householdRepository.findByInvitationCode(
                    invitationCode,
                    transaction
                );

            if (!existingHousehold) {
                throw new AppError(
                    'Invalid household invitation code',
                    404,
                    'INVALID_INVITATION_CODE'
                );
            }

            const household =
                await householdRepository.findByIdWithInvitationCodeForUpdate(
                    existingHousehold.id,
                    transaction
                );

            if (
                !household ||
                household.invitationCode !== invitationCode
            ) {
                throw new AppError(
                    'Invalid household invitation code',
                    404,
                    'INVALID_INVITATION_CODE'
                );
            }

            const invitation =
                await householdInvitationRepository.findPending(
                    household.id,
                    user.id,
                    transaction
                );

            return completeHouseholdJoin(
                user,
                household,
                invitation,
                timezone,
                transaction
            );
        }
    );
};

const getPendingInvitationForUser = async (
    invitationId,
    userId,
    transaction
) => {
    const existingInvitation =
        await householdInvitationRepository.findById(
            invitationId,
            transaction
        );

    if (
        !existingInvitation ||
        String(existingInvitation.inviteeUserId) !== String(userId)
    ) {
        throw new AppError(
            'Invitation not found',
            404,
            'INVITATION_NOT_FOUND'
        );
    }

    const household =
        await householdRepository.findByIdForUpdate(
            existingInvitation.householdId,
            transaction
        );

    if (!household) {
        throw new AppError(
            'Invitation not found',
            404,
            'INVITATION_NOT_FOUND'
        );
    }

    const invitation =
        await householdInvitationRepository.findByIdForUpdate(
            invitationId,
            transaction
        );

    if (
        !invitation ||
        String(invitation.inviteeUserId) !== String(userId) ||
        String(invitation.householdId) !== String(household.id)
    ) {
        throw new AppError(
            'Invitation not found',
            404,
            'INVITATION_NOT_FOUND'
        );
    }

    if (invitation.status !== 'PENDING') {
        throw new AppError(
            'Invitation is no longer pending',
            409,
            'INVITATION_NOT_PENDING'
        );
    }

    return {
        household,
        invitation
    };
};

const acceptInvitation = async (
    userId,
    invitationId,
    { timezone } = {}
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const user =
                await requirePersonalUser(
                    userId,
                    transaction
                );

            const { household, invitation } =
                await getPendingInvitationForUser(
                    invitationId,
                    userId,
                    transaction
                );

            return completeHouseholdJoin(
                user,
                household,
                invitation,
                timezone,
                transaction
            );
        }
    );
};

const declineInvitation = async (
    userId,
    invitationId
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            await requirePersonalUser(
                userId,
                transaction
            );

            const { invitation } =
                await getPendingInvitationForUser(
                    invitationId,
                    userId,
                    transaction
                );

            const [affectedRows] =
                await householdInvitationRepository.updatePendingStatus(
                    invitation.id,
                    'DECLINED',
                    transaction
                );

            if (affectedRows !== 1) {
                throw new AppError(
                    'Invitation is no longer pending',
                    409,
                    'INVITATION_NOT_PENDING'
                );
            }

            return {
                invitationId: String(invitation.id),
                status: 'DECLINED'
            };
        }
    );
};

const withHouseholdAccess = async (
    userId,
    adminOnly,
    operation,
    targetUserId = null
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const actorId = String(userId);

            const userIds = [
                ...new Set([
                    actorId,
                    ...(targetUserId === null
                        ? []
                        : [String(targetUserId)])
                ])
            ].sort((a, b) => {
                if (BigInt(a) === BigInt(b)) return 0;
                return BigInt(a) < BigInt(b) ? -1 : 1;
            });

            const lockedUsers = new Map();

            for (const id of userIds) {
                const user =
                    await userRepository.findByIdForUpdate(
                        id,
                        transaction
                    );

                lockedUsers.set(id, user);
            }

            const user = lockedUsers.get(actorId);

            if (!user?.emailVerifiedAt) {
                throw new AppError(
                    'Authentication required',
                    401,
                    'UNAUTHORIZED'
                );
            }

            if (!user.onboardingCompletedAt) {
                throw new AppError(
                    'Complete onboarding before accessing this feature',
                    403,
                    'ONBOARDING_REQUIRED'
                );
            }

            const household =
                await lockCurrentHousehold(
                    actorId,
                    transaction
                );

            const membership =
                await householdMemberRepository.findByHouseholdAndUser(
                    household.id,
                    actorId,
                    transaction
                );

            if (!membership) {
                throw new AppError(
                    'Household membership is required',
                    403,
                    'HOUSEHOLD_MEMBERSHIP_REQUIRED'
                );
            }

            if (adminOnly && membership.role !== 'ADMIN') {
                throw new AppError(
                    'Household administrator permission is required',
                    403,
                    'ADMIN_PERMISSION_REQUIRED'
                );
            }

            return operation({
                user,
                household,
                membership,
                transaction
            });
        }
    );
};

const getCurrentHousehold = async (userId) => {
    return withHouseholdAccess(
        userId,
        false,
        async ({ household, membership, transaction }) => {
            const workspace =
                await workspaceRepository.findById(
                    household.workspaceId,
                    transaction
                );

            if (
                !workspace ||
                workspace.workspaceType !== 'HOUSEHOLD'
            ) {
                throw new Error('Household workspace not found');
            }

            const memberCount =
                await householdMemberRepository.countByHouseholdId(
                    household.id,
                    transaction
                );

            return {
                id: String(household.id),
                name: household.name,
                workspaceId: String(workspace.id),
                timezone: workspace.timezone,
                role: membership.role,
                memberCount,
                createdAt: household.createdAt,
                updatedAt: household.updatedAt
            };
        }
    );
};

const getHouseholdMembers = async (userId) => {
    return withHouseholdAccess(
        userId,
        false,
        async ({ household, transaction }) => {
            const members =
                await householdMemberRepository.findAllByHouseholdId(
                    household.id,
                    transaction
                );

            return {
                householdId: String(household.id),
                memberCount: members.length,
                members: members.map((member) => ({
                    id: String(member.id),
                    userId: String(member.userId),
                    username: member.user.username,
                    firstName: member.user.firstName,
                    lastName: member.user.lastName,
                    role: member.role,
                    joinedAt: member.joinedAt,
                    isCurrentUser:
                        String(member.userId) === String(userId)
                }))
            };
        }
    );
};

const renameHousehold = async (
    userId,
    { name }
) => {
    return withHouseholdAccess(
        userId,
        true,
        async ({ household, transaction }) => {
            if (household.name !== name) {
                await householdRepository.updateById(
                    household.id,
                    { name },
                    transaction
                );
            }

            return {
                id: String(household.id),
                name
            };
        }
    );
};

const regenerateInvitationCode = async (userId) => {
    return withHouseholdAccess(
        userId,
        true,
        async ({ household, transaction }) => {
            const currentHousehold =
                await householdRepository.findByIdWithInvitationCodeForUpdate(
                    household.id,
                    transaction
                );

            if (!currentHousehold) {
                throw new AppError(
                    'Household not found',
                    404,
                    'HOUSEHOLD_NOT_FOUND'
                );
            }

            let invitationCode;

            do {
                invitationCode = generateInvitationCode();
            } while (
                invitationCode === currentHousehold.invitationCode
            );

            const updatedAt = new Date();

            await householdRepository.updateById(
                household.id,
                {
                    invitationCode,
                    invitationCodeUpdatedAt: updatedAt
                },
                transaction
            );

            return {
                householdId: String(household.id),
                householdName: household.name,
                invitationCode,
                updatedAt
            };
        }
    );
};

const getPersonalContext = async (
    userId,
    transaction
) => {
    const workspace =
        await workspaceRepository.findPersonalByUserId(
            userId,
            transaction
        );

    if (!workspace) {
        throw new Error('Personal workspace not found');
    }

    return {
        onboardingCompleted: true,
        nextScreen: 'MAIN_APP',
        workspace: {
            id: String(workspace.id),
            mode: 'PERSONAL',
            timezone: workspace.timezone,
            household: null
        }
    };
};

const ensureDepartureAllowed = async (
    workspaceId,
    userId,
    transaction
) => {
    const pendingRestocks =
        await workspaceDataRepository.countPendingRestocks(
            workspaceId,
            userId,
            transaction
        );

    if (pendingRestocks > 0) {
        throw new AppError(
            'Purchased items must be restocked before leaving the household',
            409,
            'PENDING_RESTOCKS',
            { pendingRestocks }
        );
    }
};

const detachMember = async (
    household,
    userId,
    transaction
) => {
    const workspace =
        await workspaceRepository.findByIdForUpdate(
            household.workspaceId,
            transaction
        );

    if (
        !workspace ||
        workspace.workspaceType !== 'HOUSEHOLD'
    ) {
        throw new Error('Invalid household workspace');
    }

    await monthlyPlanClosureService.processWorkspacePlansInTransaction(
        String(workspace.id),
        transaction,
        new Date()
    );

    await ensureDepartureAllowed(
        household.workspaceId,
        userId,
        transaction
    );

    const claimedLowStockTasks =
        await lowStockShoppingRepository.findClaimedByBuyerForUpdate(
            household.workspaceId,
            userId,
            transaction
        );

    await workspaceDataRepository.releaseMemberClaims(
        household.workspaceId,
        userId,
        transaction
    );

    for (const task of claimedLowStockTasks) {
        await lowStockShoppingService.reconcileReleasedTask(
            household.workspaceId,
            task,
            transaction
        );
    }

    await householdInvitationRepository.cancelPendingByInviter(
        household.id,
        userId,
        transaction
    );

    const affectedRows =
        await householdMemberRepository.deleteByHouseholdAndUser(
            household.id,
            userId,
            transaction
        );

    if (affectedRows !== 1) {
        throw new AppError(
            'Household member not found',
            404,
            'MEMBER_NOT_FOUND'
        );
    }
};

const leaveHousehold = async (userId) => {
    return withHouseholdAccess(
        userId,
        false,
        async ({
            household,
            membership,
            transaction
        }) => {
            if (membership.role === 'ADMIN') {
                throw new AppError(
                    'Transfer administration or delete the household before leaving',
                    409,
                    'ADMIN_CANNOT_LEAVE'
                );
            }

            const context =
                await getPersonalContext(
                    userId,
                    transaction
                );

            await detachMember(
                household,
                userId,
                transaction
            );

            return {
                leftHousehold: true,
                previousHouseholdId: String(household.id),
                ...context
            };
        }
    );
};

const removeMember = async (
    adminUserId,
    targetUserId
) => {
    return withHouseholdAccess(
        adminUserId,
        true,
        async ({ household, transaction }) => {
            if (
                String(adminUserId) === String(targetUserId)
            ) {
                throw new AppError(
                    'You cannot remove yourself',
                    400,
                    'CANNOT_REMOVE_SELF'
                );
            }

            const targetMembership =
                await householdMemberRepository.findByHouseholdAndUser(
                    household.id,
                    targetUserId,
                    transaction
                );

            if (!targetMembership) {
                throw new AppError(
                    'Household member not found',
                    404,
                    'MEMBER_NOT_FOUND'
                );
            }

            if (targetMembership.role === 'ADMIN') {
                throw new AppError(
                    'A household administrator cannot be removed',
                    409,
                    'CANNOT_REMOVE_ADMIN'
                );
            }

            await getPersonalContext(
                targetUserId,
                transaction
            );

            await detachMember(
                household,
                targetUserId,
                transaction
            );

            return {
                removed: true,
                householdId: String(household.id),
                userId: String(targetUserId)
            };
        },
        targetUserId
    );
};

const transferAdministration = async (
    adminUserId,
    { userId: targetUserId }
) => {
    return withHouseholdAccess(
        adminUserId,
        true,
        async ({ household, transaction }) => {
            if (
                String(adminUserId) === String(targetUserId)
            ) {
                throw new AppError(
                    'You are already the household administrator',
                    400,
                    'ALREADY_ADMIN'
                );
            }

            const targetMembership =
                await householdMemberRepository.findByHouseholdAndUser(
                    household.id,
                    targetUserId,
                    transaction
                );

            if (!targetMembership) {
                throw new AppError(
                    'Household member not found',
                    404,
                    'MEMBER_NOT_FOUND'
                );
            }

            if (targetMembership.role !== 'MEMBER') {
                throw new AppError(
                    'Invalid administrator transfer target',
                    409,
                    'INVALID_ADMIN_TARGET'
                );
            }

            const admins =
                await householdMemberRepository.findAdminsByHouseholdId(
                    household.id,
                    transaction
                );

            if (
                admins.length !== 1 ||
                String(admins[0].userId) !== String(adminUserId)
            ) {
                throw new Error(
                    'Invalid household administration state'
                );
            }

            const [demoted] =
                await householdMemberRepository.updateRole(
                    household.id,
                    adminUserId,
                    'MEMBER',
                    transaction
                );

            const [promoted] =
                await householdMemberRepository.updateRole(
                    household.id,
                    targetUserId,
                    'ADMIN',
                    transaction
                );

            if (demoted !== 1 || promoted !== 1) {
                throw new Error(
                    'Administrator transfer failed'
                );
            }

            await workspaceRepository.updateById(
                household.workspaceId,
                {
                    createdByUserId: targetUserId
                },
                transaction
            );

            return {
                transferred: true,
                householdId: String(household.id),
                previousAdmin: {
                    userId: String(adminUserId),
                    role: 'MEMBER'
                },
                newAdmin: {
                    userId: String(targetUserId),
                    role: 'ADMIN'
                }
            };
        },
        targetUserId
    );
};

const deleteHousehold = async (userId) => {
    return withHouseholdAccess(
        userId,
        true,
        async ({ household, transaction }) => {
            const context =
                await getPersonalContext(
                    userId,
                    transaction
                );

            const workspace =
                await workspaceRepository.findByIdForUpdate(
                    household.workspaceId,
                    transaction
                );

            if (
                !workspace ||
                workspace.workspaceType !== 'HOUSEHOLD'
            ) {
                throw new Error('Invalid household workspace');
            }

            const memberCount =
                await householdMemberRepository.countByHouseholdId(
                    household.id,
                    transaction
                );

            await workspaceDataRepository.deleteWorkspaceData(
                workspace.id,
                transaction
            );

            const deletedHouseholds =
                await householdRepository.deleteById(
                    household.id,
                    transaction
                );

            if (deletedHouseholds !== 1) {
                throw new Error('Household deletion failed');
            }

            const deletedWorkspaces =
                await workspaceRepository.deleteById(
                    workspace.id,
                    transaction
                );

            if (deletedWorkspaces !== 1) {
                throw new Error('Workspace deletion failed');
            }

            return {
                deleted: true,
                householdId: String(household.id),
                affectedMembers: memberCount,
                ...context
            };
        }
    );
};

export default {
    createHousehold,
    getInvitationCode,
    sendInvitation,
    getSentInvitations,
    getReceivedInvitations,
    joinHousehold,
    acceptInvitation,
    declineInvitation,
    getCurrentHousehold,
    getHouseholdMembers,
    renameHousehold,
    regenerateInvitationCode,
    leaveHousehold,
    removeMember,
    transferAdministration,
    deleteHousehold
};

import { Transaction } from 'sequelize';

import { sequelize } from '../config/database.js';

import userRepository from '../repositories/user.repository.js';
import workspaceRepository from '../repositories/workspace.repository.js';
import householdRepository from '../repositories/household.repository.js';
import householdMemberRepository from '../repositories/householdMember.repository.js';

import AppError from '../utils/AppError.js';

const validateWorkspaceId = (workspaceId) => {
    if (!workspaceId) {
        throw new AppError(
            'Workspace ID is required',
            400,
            'WORKSPACE_ID_REQUIRED'
        );
    }

    if (
        typeof workspaceId !== 'string' ||
        !/^[1-9]\d{0,19}$/.test(workspaceId) ||
        BigInt(workspaceId) > 18446744073709551615n
    ) {
        throw new AppError(
            'Invalid workspace ID',
            400,
            'INVALID_WORKSPACE_ID'
        );
    }

    return workspaceId;
};

const workspaceChanged = () => {
    return new AppError(
        'Your active workspace has changed. Refresh workspace context',
        409,
        'WORKSPACE_CONTEXT_CHANGED'
    );
};

const resolveActiveWorkspace = async (
    userId,
    expectedWorkspaceId,
    transaction
) => {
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

    if (!user.onboardingCompletedAt) {
        throw new AppError(
            'Complete onboarding before accessing this feature',
            403,
            'ONBOARDING_REQUIRED'
        );
    }

    const membership =
        await householdMemberRepository.findByUserId(
            userId,
            transaction
        );

    if (membership) {
        const household =
            await householdRepository.findByIdForUpdate(
                membership.householdId,
                transaction
            );

        if (!household) {
            throw workspaceChanged();
        }

        const currentMembership =
            await householdMemberRepository.findByHouseholdAndUser(
                household.id,
                userId,
                transaction
            );

        if (!currentMembership) {
            throw workspaceChanged();
        }

        if (
            String(household.workspaceId) !== expectedWorkspaceId
        ) {
            throw workspaceChanged();
        }

        const workspace =
            await workspaceRepository.findByIdForUpdate(
                household.workspaceId,
                transaction
            );

        if (
            !workspace ||
            workspace.workspaceType !== 'HOUSEHOLD'
        ) {
            throw new Error('Household workspace not found');
        }

        return Object.freeze({
            id: String(workspace.id),
            userId: String(userId),
            mode: 'HOUSEHOLD',
            timezone: workspace.timezone,
            householdId: String(household.id),
            role: currentMembership.role
        });
    }

    const personalWorkspace =
        await workspaceRepository.findPersonalByUserId(
            userId,
            transaction
        );

    if (!personalWorkspace) {
        throw new Error('Personal workspace not found');
    }

    if (
        String(personalWorkspace.id) !== expectedWorkspaceId
    ) {
        throw workspaceChanged();
    }

    const workspace =
        await workspaceRepository.findByIdForUpdate(
            personalWorkspace.id,
            transaction
        );

    if (
        !workspace ||
        workspace.workspaceType !== 'PERSONAL' ||
        String(workspace.createdByUserId) !== String(userId)
    ) {
        throw new Error('Invalid personal workspace');
    }

    return Object.freeze({
        id: String(workspace.id),
        userId: String(userId),
        mode: 'PERSONAL',
        timezone: workspace.timezone,
        householdId: null,
        role: null
    });
};

const withWorkspaceAccess = async (
    userId,
    workspaceId,
    operation
) => {
    const expectedWorkspaceId =
        validateWorkspaceId(workspaceId);

    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const workspace = await resolveActiveWorkspace(
                userId,
                expectedWorkspaceId,
                transaction
            );

            return operation({
                workspace,
                transaction
            });
        }
    );
};

const authorizeWorkspace = async (
    userId,
    workspaceId
) => {
    return withWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace }) => workspace
    );
};

export default {
    authorizeWorkspace,
    withWorkspaceAccess
};

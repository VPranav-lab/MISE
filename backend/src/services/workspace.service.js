
import { sequelize } from '../config/database.js';
import { Transaction } from 'sequelize';
import householdRepository from '../repositories/household.repository.js';
import userRepository from '../repositories/user.repository.js';
import workspaceRepository from '../repositories/workspace.repository.js';
import householdMemberRepository from '../repositories/householdMember.repository.js';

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


const buildContext = async (user, transaction) => {
    if (!user.onboardingCompletedAt) {
        return {
            onboardingCompleted: false,
            nextScreen: 'ONBOARDING',
            workspace: null
        };
    }

    const membership =
        await householdMemberRepository.findByUserId(
            user.id,
            transaction
        );

    if (membership) {
        const household =
            await householdRepository.findByIdForUpdate(
                membership.householdId,
                transaction
            );

        if (household) {
            const currentMembership =
                await householdMemberRepository.findByHouseholdAndUser(
                    household.id,
                    user.id,
                    transaction
                );

            if (currentMembership) {
                const workspace =
                    await workspaceRepository.findById(
                        household.workspaceId,
                        transaction
                    );

                if (
                    !workspace ||
                    workspace.workspaceType !== 'HOUSEHOLD'
                ) {
                    throw new Error(
                        'Household workspace not found'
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
                            role: currentMembership.role
                        }
                    }
                };
            }
        }
    }

    const workspace =
        await workspaceRepository.findPersonalByUserId(
            user.id,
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



const getContext = async (userId) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const user = await getVerifiedUser(
                userId,
                transaction
            );

            return buildContext(user, transaction);
        }
    );
};


const completePersonalOnboarding = async (
    userId,
    { timezone }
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
                'You are already a household member',
                409,
                'ALREADY_IN_HOUSEHOLD'
            );
        }

        if (user.onboardingCompletedAt) {
            return buildContext(user, transaction);
        }

        const workspace =
            await workspaceRepository.findPersonalByUserId(
                userId,
                transaction
            );

        if (!workspace) {
            throw new Error('Personal workspace not found');
        }

        const completedAt = new Date();

        await workspaceRepository.updateById(
            workspace.id,
            { timezone },
            transaction
        );

        await userRepository.updateById(
            userId,
            {
                onboardingCompletedAt: completedAt
            },
            transaction
        );

        user.onboardingCompletedAt = completedAt;

        return buildContext(user, transaction);
    });
};

export default {
    getContext,
    completePersonalOnboarding
};

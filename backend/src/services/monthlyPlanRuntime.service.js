import { Transaction } from 'sequelize';

import {
    sequelize
} from '../config/database.js';

import workspaceRepository
    from '../repositories/workspace.repository.js';

import workspaceAccessService
    from './workspaceAccess.service.js';

import monthlyPlanClosureService
    from './monthlyPlanClosure.service.js';

const processWorkspacePlans = async (
    workspaceId
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS.READ_COMMITTED
        },
        async (transaction) => {
            const workspace =
                await workspaceRepository.findByIdForUpdate(
                    workspaceId,
                    transaction
                );

            if (!workspace) {
                return null;
            }

            return monthlyPlanClosureService
                .processWorkspacePlansInTransaction(
                    String(workspace.id),
                    transaction,
                    new Date()
                );
        }
    );
};

const withShoppingWorkspaceAccess = async (
    userId,
    workspaceId,
    operation
) => {
    let processedTransitions = false;

    try {
        return await workspaceAccessService
            .withWorkspaceAccess(
                userId,
                workspaceId,
                async ({ workspace, transaction }) => {
                    const now = new Date();

                    const result =
                        await monthlyPlanClosureService
                            .processWorkspacePlansInTransaction(
                                workspace.id,
                                transaction,
                                now
                            );

                    processedTransitions =
                        result.closedPlanCount > 0 ||
                        result.activatedPlanCount > 0;

                    return operation({
                        workspace,
                        transaction,
                        now
                    });
                }
            );
    } catch (error) {
        if (processedTransitions) {
            try {
                await processWorkspacePlans(
                    workspaceId
                );
            } catch (processingError) {
                console.error(
                    '[MONTHLY PLAN] Recovery failed for workspace',
                    String(workspaceId),
                    processingError.message
                );
            }
        }

        throw error;
    }
};

export default {
    processWorkspacePlans,
    withShoppingWorkspaceAccess
};
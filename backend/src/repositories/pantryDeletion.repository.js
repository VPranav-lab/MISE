
import { Op } from 'sequelize';

import {
    ShoppingItem,
    Alert
} from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const deleteUnclaimedLowStockTasks = (
    workspaceId,
    pantryItemId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.destroy({
        where: {
            workspaceId,
            sourcePantryItemId: pantryItemId,
            source: 'LOW_STOCK',
            status: 'TO_BUY',
            assignedTo: null
        },
        transaction
    });
};

const resolveBatchAlerts = (
    workspaceId,
    pantryBatchId,
    transaction
) => {
    requireTransaction(transaction);

    return Alert.update(
        {
            status: 'RESOLVED',
            resolvedAt: new Date()
        },
        {
            where: {
                workspaceId,
                pantryBatchId,
                status: 'ACTIVE'
            },
            transaction
        }
    );
};

const resolveItemAlerts = (
    workspaceId,
    pantryItemId,
    batchIds,
    transaction
) => {
    requireTransaction(transaction);

    const references = [
        {
            pantryItemId
        }
    ];

    if (batchIds.length > 0) {
        references.push({
            pantryBatchId: {
                [Op.in]: batchIds
            }
        });
    }

    return Alert.update(
        {
            status: 'RESOLVED',
            resolvedAt: new Date()
        },
        {
            where: {
                workspaceId,
                status: 'ACTIVE',
                [Op.or]: references
            },
            transaction
        }
    );
};

export default {
    deleteUnclaimedLowStockTasks,
    resolveBatchAlerts,
    resolveItemAlerts
};

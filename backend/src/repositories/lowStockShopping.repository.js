
import { Op } from 'sequelize';

import {
    ShoppingItem
} from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findPendingForUpdate = (
    workspaceId,
    pantryItemId,
    productKey,
    unit,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.findAll({
        where: {
            workspaceId,
            source: 'LOW_STOCK',
            status: {
                [Op.in]: [
                    'TO_BUY',
                    'CLAIMED',
                    'PURCHASED_AWAITING_PANTRY'
                ]
            },
            [Op.or]: [
                {
                    sourcePantryItemId: pantryItemId
                },
                {
                    lowStockProductKey: productKey,
                    unit
                }
            ]
        },
        order: [['id', 'ASC']],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const create = (
    workspaceId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.create(
        {
            ...data,
            workspaceId,
            source: 'LOW_STOCK',
            activeList: 'QUICK',
            status: 'TO_BUY',
            addedBy: null,
            assignedTo: null
        },
        { transaction }
    );
};

const updateUnclaimed = (
    workspaceId,
    taskId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(data, {
        where: {
            id: taskId,
            workspaceId,
            source: 'LOW_STOCK',
            status: 'TO_BUY',
            assignedTo: null
        },
        fields: [
            'name',
            'ingredientId',
            'quantity',
            'sourcePantryItemId',
            'lowStockProductKey'
        ],
        transaction
    });
};

const updateProductReference = (
    workspaceId,
    taskId,
    pantryItemId,
    productKey,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(
        {
            sourcePantryItemId: pantryItemId,
            lowStockProductKey: productKey
        },
        {
            where: {
                id: taskId,
                workspaceId,
                source: 'LOW_STOCK',
                status: {
                    [Op.in]: [
                        'TO_BUY',
                        'CLAIMED',
                        'PURCHASED_AWAITING_PANTRY'
                    ]
                }
            },
            transaction
        }
    );
};

const deleteUnclaimed = (
    workspaceId,
    taskId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.destroy({
        where: {
            id: taskId,
            workspaceId,
            source: 'LOW_STOCK',
            status: 'TO_BUY',
            assignedTo: null
        },
        transaction
    });
};

const findClaimedByBuyerForUpdate = (
    workspaceId,
    buyerUserId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.findAll({
        where: {
            workspaceId,
            assignedTo: buyerUserId,
            activeList: 'QUICK',
            source: 'LOW_STOCK',
            status: 'CLAIMED'
        },
        order: [
            ['id', 'ASC']
        ],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

export default {
    findPendingForUpdate,
    findClaimedByBuyerForUpdate,
    create,
    updateUnclaimed,
    updateProductReference,
    deleteUnclaimed
};
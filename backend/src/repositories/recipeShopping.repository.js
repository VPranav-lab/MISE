
import { Op } from 'sequelize';

import {
    ShoppingItem
} from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findPendingByRecipeForUpdate = (
    workspaceId,
    recipeId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.findAll({
        where: {
            workspaceId,
            source: 'RECIPE',
            sourceRecipeId: String(recipeId),
            status: {
                [Op.in]: [
                    'TO_BUY',
                    'CLAIMED',
                    'PURCHASED_AWAITING_PANTRY'
                ]
            }
        },
        order: [['id', 'ASC']],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
}

const create = (
    workspaceId,
    {
        recipeId,
        ingredientId,
        name,
        quantity,
        unit,
        userId
    },
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.create({
        workspaceId,
        ingredientId: ingredientId ?? null,
        name,
        quantity,
        unit,
        activeList: 'QUICK',
        status: 'TO_BUY',
        source: 'RECIPE',
        sourceRecipeId: String(recipeId),
        addedBy: userId,
        assignedTo: null
    }, {
        transaction
    });
};

const updateUnclaimedQuantity = async (
    workspaceId,
    taskId,
    quantity,
    transaction
) => {
    requireTransaction(transaction);

    const [affectedRows] = await ShoppingItem.update(
        {quantity},
        {
            where: {
                id: taskId,
                workspaceId,
                source: 'RECIPE',
                activeList: 'QUICK',
                status: 'TO_BUY',
                assignedTo: null
            },
            fields: ['quantity'],
            transaction
        }
    );
    return affectedRows === 1;
};

export default {
    findPendingByRecipeForUpdate,
    create,
    updateUnclaimedQuantity
};

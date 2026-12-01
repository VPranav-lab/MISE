
import {
    PantryBatch,
    PantryItem
} from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findParent = (
    workspaceId,
    pantryItemId,
    transaction
) => {
    return PantryItem.findOne({
        where: {
            id: pantryItemId,
            workspaceId
        },
        attributes: ['id'],
        transaction
    });
};

const create = async (
    workspaceId,
    pantryItemId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    const parent = await findParent(
        workspaceId,
        pantryItemId,
        transaction
    );

    if (!parent) {
        throw new Error('Pantry item not found in workspace');
    }

    return PantryBatch.create(
        {
            ...data,
            pantryItemId
        },
        { transaction }
    );
};

const findById = (
    workspaceId,
    pantryItemId,
    batchId,
    transaction
) => {
    return PantryBatch.findOne({
        where: {
            id: batchId,
            pantryItemId
        },
        include: [
            {
                model: PantryItem,
                as: 'pantryItem',
                attributes: [],
                where: { workspaceId },
                required: true
            }
        ],
        transaction
    });
};

const findAllByPantryItemId = (
    workspaceId,
    pantryItemId,
    transaction
) => {
    return PantryBatch.findAll({
        where: { pantryItemId },
        include: [
            {
                model: PantryItem,
                as: 'pantryItem',
                attributes: [],
                where: { workspaceId },
                required: true
            }
        ],
        order: [
            ['createdAt', 'ASC'],
            ['id', 'ASC']
        ],
        transaction
    });
};

const findAllForUpdate = async (
    workspaceId,
    pantryItemId,
    transaction
) => {
    requireTransaction(transaction);

    const parent = await findParent(
        workspaceId,
        pantryItemId,
        transaction
    );

    if (!parent) {
        return [];
    }

    return PantryBatch.findAll({
        where: { pantryItemId },
        order: [['id', 'ASC']],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const updateById = async (
    workspaceId,
    pantryItemId,
    batchId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    const parent = await findParent(
        workspaceId,
        pantryItemId,
        transaction
    );

    if (!parent) {
        return [0];
    }

    return PantryBatch.update(data, {
        where: {
            id: batchId,
            pantryItemId
        },
        fields: [
            'quantity',
            'storageLocation',
            'expiryDate'
        ],
        transaction
    });
};

const deleteById = async (
    workspaceId,
    pantryItemId,
    batchId,
    transaction
) => {
    requireTransaction(transaction);

    const parent = await findParent(
        workspaceId,
        pantryItemId,
        transaction
    );

    if (!parent) {
        return 0;
    }

    return PantryBatch.destroy({
        where: {
            id: batchId,
            pantryItemId
        },
        transaction
    });
};

export default {
    create,
    findById,
    findAllByPantryItemId,
    findAllForUpdate,
    updateById,
    deleteById
};

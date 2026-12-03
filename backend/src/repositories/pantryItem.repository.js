
import {
    PantryItem,
    PantryBatch,
    Ingredient
} from '../models/index.js';

const itemIncludes = () => [
    {
        model: Ingredient,
        as: 'ingredient',
        attributes: ['id', 'canonicalName'],
        required: false
    },
    {
        model: PantryBatch,
        as: 'batches',
        required: false
    }
];

const create = (
    workspaceId,
    data,
    transaction
) => {
    return PantryItem.create(
        {
            ...data,
            workspaceId
        },
        { transaction }
    );
};

const findById = (
    workspaceId,
    itemId,
    transaction
) => {
    return PantryItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        transaction
    });
};

const findByIdForUpdate = (
    workspaceId,
    itemId,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    return PantryItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findByIdWithBatches = (
    workspaceId,
    itemId,
    transaction
) => {
    return PantryItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        include: itemIncludes(),
        transaction
    });
};

const findAllByWorkspaceId = (
    workspaceId,
    transaction
) => {
    return PantryItem.findAll({
        where: { workspaceId },
        include: itemIncludes(),
        order: [
            ['name', 'ASC'],
            ['id', 'ASC']
        ],
        transaction
    });
};

const findByIdentity = (
    workspaceId,
    { name, barcode = null, unit },
    transaction
) => {
    const where = {
        workspaceId,
        unit
    };

    if (barcode !== null) {
        where.barcode = barcode;
    } else {
        where.barcode = null;
        where.name = name;
    }

    return PantryItem.findOne({
        where,
        transaction
    });
};

const findAllByIngredientId = (
    workspaceId,
    ingredientId,
    transaction
) => {
    return PantryItem.findAll({
        where: {
            workspaceId,
            ingredientId
        },
        include: itemIncludes(),
        transaction
    });
};

const updateById = (
    workspaceId,
    itemId,
    data,
    transaction
) => {
    return PantryItem.update(data, {
        where: {
            id: itemId,
            workspaceId
        },
        fields: [
            'name',
            'ingredientId',
            'barcode',
            'imageUrl',
            'imagePublicId',
            'minimumStock',
            'packageQuantity',
            'packageUnit'
        ],
        transaction
    });
};

const deleteById = (
    workspaceId,
    itemId,
    transaction
) => {
    return PantryItem.destroy({
        where: {
            id: itemId,
            workspaceId
        },
        transaction
    });
};

export default {
    create,
    findById,
    findByIdForUpdate,
    findByIdWithBatches,
    findAllByWorkspaceId,
    findByIdentity,
    findAllByIngredientId,
    updateById,
    deleteById
};

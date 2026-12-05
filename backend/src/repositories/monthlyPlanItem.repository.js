import {
    MonthlyPlanItem,
    ShoppingItem,
    Ingredient,
    User
} from '../models/index.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const userAttributes = [
    'id',
    'username',
    'firstName',
    'lastName'
];

const detailsInclude = [
    {
        model: Ingredient,
        as: 'ingredient',
        attributes: ['id', 'canonicalName']
    },
    {
        model: User,
        as: 'contributor',
        attributes: userAttributes
    },
    {
        model: User,
        as: 'closureBuyer',
        attributes: userAttributes
    },
    {
        model: ShoppingItem,
        as: 'shoppingItem',
        include: [
            {
                model: User,
                as: 'buyer',
                attributes: userAttributes
            }
        ]
    }
];

const findAllWithDetails = (
    workspaceId,
    planId,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.findAll({
        where: {
            workspaceId,
            monthlyPlanId: planId
        },
        include: detailsInclude,
        order: [
            ['createdAt', 'ASC'],
            ['id', 'ASC']
        ],
        transaction
    });
};

const findByIdWithDetails = (
    workspaceId,
    itemId,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        include: detailsInclude,
        transaction
    });
};

const findByIdForUpdate = (
    workspaceId,
    itemId,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findShoppingItemForUpdate = (
    workspaceId,
    monthlyItemId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.findOne({
        where: {
            workspaceId,
            monthlyPlanItemId: monthlyItemId
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const create = (
    workspaceId,
    planId,
    userId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.create(
        {
            workspaceId,
            monthlyPlanId: planId,
            ingredientId: data.ingredientId ?? null,
            name: data.name,
            quantity: data.quantity,
            unit: data.unit,
            priority: data.priority,
            notes: data.notes ?? null,
            addedBy: userId
        },
        { transaction }
    );
};

const createShoppingItem = (
    workspaceId,
    monthlyItemId,
    userId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.create(
        {
            workspaceId,
            monthlyPlanItemId: monthlyItemId,
            ingredientId: data.ingredientId ?? null,
            name: data.name,
            quantity: data.quantity,
            unit: data.unit,
            notes: data.notes ?? null,
            activeList: SHOPPING_LISTS.MONTHLY,
            status: SHOPPING_STATUSES.TO_BUY,
            source: SHOPPING_SOURCES.MANUAL,
            addedBy: userId,
            assignedTo: null
        },
        { transaction }
    );
};

const update = (
    item,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return item.update(data, {
        fields: [
            'name',
            'quantity',
            'unit',
            'priority',
            'notes',
            'ingredientId'
        ],
        transaction
    });
};

const updateShoppingItem = (
    item,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return item.update(data, {
        fields: [
            'name',
            'quantity',
            'unit',
            'notes',
            'ingredientId'
        ],
        transaction
    });
};

const deleteShoppingItem = (
    item,
    transaction
) => {
    requireTransaction(transaction);

    return item.destroy({ transaction });
};

const deleteItem = (
    item,
    transaction
) => {
    requireTransaction(transaction);

    return item.destroy({ transaction });
};
const findAllForUpdate = (
    workspaceId,
    planId,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.findAll({
        where: {
            workspaceId,
            monthlyPlanId: planId
        },
        order: [
            ['id', 'ASC']
        ],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const saveClosureSnapshot = (
    workspaceId,
    planId,
    itemId,
    shoppingItem,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlanItem.update(
        {
            statusAtClosure: shoppingItem.status,
            buyerAtClosure:
                shoppingItem.assignedTo ?? null,
            purchasedAtClosure:
                shoppingItem.purchasedAt ?? null
        },
        {
            where: {
                id: itemId,
                workspaceId,
                monthlyPlanId: planId,
                statusAtClosure: null
            },
            transaction
        }
    );
};

export default {
    findAllWithDetails,
    findByIdWithDetails,
    findByIdForUpdate,
    findAllForUpdate,
    findShoppingItemForUpdate,
    create,
    createShoppingItem,
    update,
    updateShoppingItem,
    deleteShoppingItem,
    deleteItem,
    saveClosureSnapshot
};
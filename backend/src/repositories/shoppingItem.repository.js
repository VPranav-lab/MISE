import { Op } from 'sequelize';

import {
    ShoppingItem,
    Ingredient,
    User
} from '../models/index.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES,
    PENDING_SHOPPING_STATUSES
} from '../config/shopping.config.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const itemIncludes = () => [
    {
        model: Ingredient,
        as: 'ingredient',
        attributes: ['id', 'canonicalName'],
        required: false
    },
    {
        model: User,
        as: 'contributor',
        attributes: ['id', 'username', 'firstName', 'lastName'],
        required: false
    },
    {
        model: User,
        as: 'buyer',
        attributes: ['id', 'username', 'firstName', 'lastName'],
        required: false
    }
];

const findPendingQuick = (workspaceId, transaction) => {
    requireTransaction(transaction);

    return ShoppingItem.findAll({
        where: {
            workspaceId,
            activeList: SHOPPING_LISTS.QUICK,
            status: {
                [Op.in]: PENDING_SHOPPING_STATUSES
            }
        },
        include: itemIncludes(),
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

    return ShoppingItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        include: itemIncludes(),
        transaction
    });
};

const findByIdForUpdate = (
    workspaceId,
    itemId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.findOne({
        where: {
            id: itemId,
            workspaceId
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const createManual = (
    workspaceId,
    userId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.create(
        {
            workspaceId,
            name: data.name,
            quantity: data.quantity,
            unit: data.unit,
            notes: data.notes ?? null,
            ingredientId: data.ingredientId ?? null,
            activeList: SHOPPING_LISTS.QUICK,
            source: SHOPPING_SOURCES.MANUAL,
            status: SHOPPING_STATUSES.TO_BUY,
            addedBy: userId,
            assignedTo: null
        },
        { transaction }
    );
};

const unclaimedManualWhere = (workspaceId, itemId) => ({
    id: itemId,
    workspaceId,
    activeList: SHOPPING_LISTS.QUICK,
    source: SHOPPING_SOURCES.MANUAL,
    status: SHOPPING_STATUSES.TO_BUY,
    monthlyPlanItemId: null,
    assignedTo: null
});

const updateUnclaimedManual = (
    workspaceId,
    itemId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(data, {
        where: unclaimedManualWhere(workspaceId, itemId),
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

const deleteUnclaimedManual = (
    workspaceId,
    itemId,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.destroy({
        where: unclaimedManualWhere(workspaceId, itemId),
        transaction
    });
};
const updateBuyerState = (
    workspaceId,
    itemId,
    expectedStatus,
    expectedBuyerId,
    data,
    transaction,
    activeList = SHOPPING_LISTS.QUICK
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(
        {
            status: data.status,
            assignedTo: data.assignedTo,
            claimedAt: data.claimedAt
        },
        {
            where: {
                id: itemId,
                workspaceId,
                activeList,
                status: expectedStatus,
                assignedTo: expectedBuyerId
            },
            transaction
        }
    );
};

const updatePurchaseState = (
    workspaceId,
    itemId,
    expectedStatus,
    expectedBuyerId,
    buyerUserId,
    purchasedAt,
    transaction,
    activeList = SHOPPING_LISTS.QUICK
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(
        {
            status:
                SHOPPING_STATUSES.PURCHASED_AWAITING_PANTRY,
            assignedTo: buyerUserId,
            purchasedAt
        },
        {
            where: {
                id: itemId,
                workspaceId,
                activeList,
                status: expectedStatus,
                assignedTo: expectedBuyerId,
                purchasedAt: null,
                restockedAt: null
            },
            transaction
        }
    );
};
const updateRestockState = (
    workspaceId,
    itemId,
    buyerUserId,
    pantryItemId,
    restockedAt,
    transaction,
    activeList = SHOPPING_LISTS.QUICK
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(
        {
            status: SHOPPING_STATUSES.RESTOCKED,
            restockedPantryItemId: pantryItemId,
            restockedAt
        },
        {
            where: {
                id: itemId,
                workspaceId,
                activeList,
                status:
                    SHOPPING_STATUSES.PURCHASED_AWAITING_PANTRY,
                assignedTo: buyerUserId,
                purchasedAt: {
                    [Op.ne]: null
                },
                restockedAt: null
            },
            transaction
        }
    );
};
const rollOverMonthlyItem = (
    workspaceId,
    itemId,
    monthlyItemId,
    expectedStatus,
    rolledOverAt,
    transaction
) => {
    requireTransaction(transaction);

    return ShoppingItem.update(
        {
            activeList: SHOPPING_LISTS.QUICK,
            source: SHOPPING_SOURCES.MONTHLY_ROLLOVER,
            rolledOverAt
        },
        {
            where: {
                id: itemId,
                workspaceId,
                monthlyPlanItemId: monthlyItemId,
                activeList: SHOPPING_LISTS.MONTHLY,
                source: SHOPPING_SOURCES.MANUAL,
                status: expectedStatus,
                rolledOverAt: null
            },
            transaction
        }
    );
};

export default {
    findPendingQuick,
    findByIdWithDetails,
    findByIdForUpdate,
    createManual,
    updateUnclaimedManual,
    deleteUnclaimedManual,
    updateBuyerState,
    updatePurchaseState,
    updateRestockState,
    rollOverMonthlyItem
};
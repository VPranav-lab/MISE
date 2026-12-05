import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

import {
    normalizeQuantity
} from './quantity.utils.js';
import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

const nullableId = (value) => {
    return value == null ? null : String(value);
};

const serializeUser = (user) => {
    if (!user) {
        return null;
    }

    const displayName = [
        user.firstName,
        user.lastName
    ].filter(Boolean).join(' ').trim();

    return {
        id: String(user.id),
        username: user.username,
        firstName: user.firstName,
        lastName: user.lastName,
        displayName: displayName || user.username
    };
};

export const getShoppingItemPermissions = (
    item,
    workspace,
    planStatus = null
) => {
    const userId = String(workspace.userId);

    const isPersonal =
        workspace.mode === 'PERSONAL';

    const isHousehold =
        workspace.mode === 'HOUSEHOLD';

    const isAdmin =
        isHousehold &&
        workspace.role === 'ADMIN';

    const isAddedByMe =
        nullableId(item.addedBy) === userId;

    const isAssignedToMe =
        nullableId(item.assignedTo) === userId;

    const isQuick =
        item.activeList === SHOPPING_LISTS.QUICK;

    const isActiveMonthly =
        item.activeList === SHOPPING_LISTS.MONTHLY &&
        planStatus === MONTHLY_PLAN_STATUSES.ACTIVE;

    const isLifecycleAvailable =
        isQuick || isActiveMonthly;

    const isUnassigned =
        item.status === SHOPPING_STATUSES.TO_BUY &&
        item.assignedTo == null;

    const isClaimed =
        item.status === SHOPPING_STATUSES.CLAIMED;

    const isPurchased =
        item.status ===
        SHOPPING_STATUSES.PURCHASED_AWAITING_PANTRY;

    const isEditableManual =
        isQuick &&
        isUnassigned &&
        item.source === SHOPPING_SOURCES.MANUAL &&
        item.monthlyPlanItemId == null;

    const canManageManual =
        isEditableManual &&
        (
            isPersonal ||
            isAdmin ||
            (isHousehold && isAddedByMe)
        );

    const canPurchasePersonal =
        isPersonal &&
        isUnassigned;

    const canPurchaseHousehold =
        isHousehold &&
        isClaimed &&
        isAssignedToMe;

    return {
        canEdit: canManageManual,
        canDelete: canManageManual,

        canClaim:
            isLifecycleAvailable &&
            isHousehold &&
            isUnassigned,

        canAssign:
            isLifecycleAvailable &&
            isAdmin &&
            isUnassigned,

        canRelease:
            isLifecycleAvailable &&
            isHousehold &&
            isClaimed &&
            (isAssignedToMe || isAdmin),

        canMarkBought:
            isLifecycleAvailable &&
            (
                canPurchasePersonal ||
                canPurchaseHousehold
            ),

        canRestock:
            isLifecycleAvailable &&
            isPurchased &&
            isAssignedToMe
    };
};

export const serializeShoppingItem = (
    item,
    workspace,
    planStatus = null
) => {
    const contributor = serializeUser(
        item.contributor
    );

    const buyer = serializeUser(
        item.buyer
    );

    const isAddedByMe =
        nullableId(item.addedBy) ===
        String(workspace.userId);

    const isAssignedToMe =
        nullableId(item.assignedTo) ===
        String(workspace.userId);

    return {
        id: String(item.id),
        workspaceId: String(item.workspaceId),
        monthlyPlanItemId: nullableId(
            item.monthlyPlanItemId
        ),
        ingredientId: nullableId(item.ingredientId),
        ingredient: item.ingredient
            ? {
                id: String(item.ingredient.id),
                canonicalName:
                    item.ingredient.canonicalName
            }
            : null,
        name: item.name,
        quantity: normalizeQuantity(item.quantity),
        unit: item.unit,
        notes: item.notes ?? null,
        activeList: item.activeList,
        status: item.status,
        source: item.source,
        sourceRecipeId: item.sourceRecipeId ?? null,
        sourcePantryItemId: nullableId(
            item.sourcePantryItemId
        ),
        restockedPantryItemId: nullableId(
            item.restockedPantryItemId
        ),
        addedBy: nullableId(item.addedBy),
        assignedTo: nullableId(item.assignedTo),
        contributor,
        buyer,
        isSystemGenerated:
            item.source === SHOPPING_SOURCES.LOW_STOCK,
        isAddedByMe,
        isAssignedToMe,
        claimedAt: item.claimedAt ?? null,
        purchasedAt: item.purchasedAt ?? null,
        restockedAt: item.restockedAt ?? null,
        rolledOverAt: item.rolledOverAt ?? null,
        createdAt: item.createdAt ?? null,
        updatedAt: item.updatedAt ?? null,
        permissions: getShoppingItemPermissions(
            item,
            workspace,
            planStatus
        )
    };
};
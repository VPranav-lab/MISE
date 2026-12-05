import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

import {
    normalizeQuantity
} from './quantity.utils.js';
import {
    getShoppingItemPermissions
} from './shoppingItem.serializer.js';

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

export const getMonthlyPlanItemPermissions = (
    item,
    shoppingItem,
    workspace,
    planStatus
) => {
    const isOpen =
        planStatus === MONTHLY_PLAN_STATUSES.PLANNING ||
        planStatus === MONTHLY_PLAN_STATUSES.ACTIVE;

    const isPersonal =
        workspace.mode === 'PERSONAL';

    const isHouseholdAdmin =
        workspace.mode === 'HOUSEHOLD' &&
        workspace.role === 'ADMIN';

    const isContributor =
        nullableId(item.addedBy) ===
        String(workspace.userId);

    const isEligible =
        isOpen &&
        shoppingItem?.activeList === SHOPPING_LISTS.MONTHLY &&
        shoppingItem?.source === SHOPPING_SOURCES.MANUAL &&
        shoppingItem?.status === SHOPPING_STATUSES.TO_BUY &&
        shoppingItem?.assignedTo == null &&
        item.statusAtClosure == null;

    const canManage =
        isEligible &&
        (
            isPersonal ||
            isHouseholdAdmin ||
            isContributor
        );

    const canUseLifecycle =
        planStatus === MONTHLY_PLAN_STATUSES.ACTIVE &&
        shoppingItem?.activeList === SHOPPING_LISTS.MONTHLY &&
        item.statusAtClosure == null;

    const lifecyclePermissions = canUseLifecycle
        ? getShoppingItemPermissions(
            shoppingItem,
            workspace,
            planStatus
        )
        : null;

    return {
        canEdit: canManage,
        canDelete: canManage,
        canClaim: lifecyclePermissions?.canClaim ?? false,
        canAssign: lifecyclePermissions?.canAssign ?? false,
        canRelease: lifecyclePermissions?.canRelease ?? false,
        canMarkBought:
            lifecyclePermissions?.canMarkBought ?? false,
        canRestock:
            lifecyclePermissions?.canRestock ?? false
    };
};

export const serializeMonthlyPlanItem = (
    item,
    workspace,
    planStatus
) => {
    const shoppingItem = item.shoppingItem;

    if (!shoppingItem) {
        throw new Error(
            'Monthly plan item has no linked shopping task'
        );
    }

    const isClosed =
        planStatus === MONTHLY_PLAN_STATUSES.CLOSED;

    if (
        isClosed &&
        item.statusAtClosure == null
    ) {
        throw new Error(
            'Closed monthly item has no closure snapshot'
        );
    }

    const status = isClosed
        ? item.statusAtClosure
        : shoppingItem.status;

    const assignedTo = nullableId(
        isClosed
            ? item.buyerAtClosure
            : shoppingItem.assignedTo
    );

    const buyer = isClosed
        ? serializeUser(item.closureBuyer)
        : serializeUser(shoppingItem.buyer);

    return {
        id: String(item.id),
        workspaceId: String(item.workspaceId),
        monthlyPlanId: String(item.monthlyPlanId),
        shoppingItemId: String(shoppingItem.id),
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
        priority: item.priority,
        notes: item.notes ?? null,
        status,
        statusAtClosure:
            item.statusAtClosure ?? null,
        addedBy: nullableId(item.addedBy),
        assignedTo,
        contributor: serializeUser(item.contributor),
        buyer,
        isAddedByMe:
            nullableId(item.addedBy) ===
            String(workspace.userId),
        isAssignedToMe:
            assignedTo === String(workspace.userId),
        purchasedAt: isClosed
            ? item.purchasedAtClosure ?? null
            : shoppingItem.purchasedAt ?? null,
        wasRolledOver:
            isClosed &&
            status !== SHOPPING_STATUSES.RESTOCKED,
        createdAt: item.createdAt ?? null,
        updatedAt: item.updatedAt ?? null,
        permissions: getMonthlyPlanItemPermissions(
            item,
            shoppingItem,
            workspace,
            planStatus
        )
    };
};
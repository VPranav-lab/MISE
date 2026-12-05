import monthlyPlanRuntimeService
    from './monthlyPlanRuntime.service.js';

import ingredientService
    from './ingredient.service.js';

import shoppingItemRepository
    from '../repositories/shoppingItem.repository.js';

import AppError from '../utils/AppError.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

import {
    serializeShoppingItem,
    getShoppingItemPermissions
} from '../utils/shoppingItem.serializer.js';

import {
    normalizeQuantity,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';

const shoppingItemNotFound = () => {
    return new AppError(
        'Shopping item not found',
        404,
        'SHOPPING_ITEM_NOT_FOUND'
    );
};

const shoppingItemChanged = () => {
    return new AppError(
        'Shopping item has changed. Refresh the shopping list',
        409,
        'SHOPPING_ITEM_CHANGED'
    );
};

const getQuickItemWithDetails = async (
    workspaceId,
    itemId,
    transaction
) => {
    const item =
        await shoppingItemRepository.findByIdWithDetails(
            workspaceId,
            itemId,
            transaction
        );

    if (
        !item ||
        item.activeList !== SHOPPING_LISTS.QUICK
    ) {
        throw shoppingItemNotFound();
    }

    return item;
};

const getLockedQuickItem = async (
    workspaceId,
    itemId,
    transaction
) => {
    const item =
        await shoppingItemRepository.findByIdForUpdate(
            workspaceId,
            itemId,
            transaction
        );

    if (
        !item ||
        item.activeList !== SHOPPING_LISTS.QUICK
    ) {
        throw shoppingItemNotFound();
    }

    return item;
};

const assertManualManagementAllowed = (
    item,
    workspace,
    action
) => {
    const isEligible =
        item.activeList === SHOPPING_LISTS.QUICK &&
        item.source === SHOPPING_SOURCES.MANUAL &&
        item.status === SHOPPING_STATUSES.TO_BUY &&
        item.monthlyPlanItemId == null &&
        item.assignedTo == null;

    if (!isEligible) {
        throw new AppError(
            'Only unclaimed manual shopping items can be edited or deleted',
            409,
            'SHOPPING_ITEM_NOT_MANAGEABLE'
        );
    }

    const permissions =
        getShoppingItemPermissions(
            item,
            workspace
        );

    const allowed = action === 'DELETE'
        ? permissions.canDelete
        : permissions.canEdit;

    if (!allowed) {
        throw new AppError(
            'You do not have permission to manage this shopping item',
            403,
            'SHOPPING_ITEM_FORBIDDEN'
        );
    }
};

const getQuickShoppingList = async (
    userId,
    workspaceId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const records =
                await shoppingItemRepository.findPendingQuick(
                    workspace.id,
                    transaction
                );

            const items = records.map(
                (item) => serializeShoppingItem(
                    item,
                    workspace
                )
            );

            const sections = {
                toBuy: [],
                claimed: [],
                purchasedAwaitingPantry: []
            };

            for (const item of items) {
                switch (item.status) {
                    case SHOPPING_STATUSES.TO_BUY:
                        sections.toBuy.push(item);
                        break;

                    case SHOPPING_STATUSES.CLAIMED:
                        sections.claimed.push(item);
                        break;

                    case SHOPPING_STATUSES
                        .PURCHASED_AWAITING_PANTRY:
                        sections.purchasedAwaitingPantry
                            .push(item);
                        break;
                }
            }

            return {
                workspaceId: workspace.id,
                activeList: SHOPPING_LISTS.QUICK,
                workspaceMode: workspace.mode,
                role: workspace.role,
                currentUserId: workspace.userId,
                summary: {
                    totalPending: items.length,
                    toBuyCount: sections.toBuy.length,
                    claimedCount: sections.claimed.length,
                    purchasedAwaitingPantryCount:
                        sections.purchasedAwaitingPantry.length,
                    assignedToMeCount: items.filter(
                        (item) => item.isAssignedToMe
                    ).length
                },
                sections
            };
        }
    );
};

const createShoppingItem = async (
    userId,
    workspaceId,
    data
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const ingredient =
                await ingredientService.matchIngredient(
                    data.name,
                    transaction
                );

            const createdItem =
                await shoppingItemRepository.createManual(
                    workspace.id,
                    workspace.userId,
                    {
                        name: data.name,
                        quantity: data.quantity,
                        unit: data.unit,
                        notes: data.notes ?? null,
                        ingredientId: ingredient?.id ?? null
                    },
                    transaction
                );

            const item =
                await getQuickItemWithDetails(
                    workspace.id,
                    createdItem.id,
                    transaction
                );

            return {
                workspaceId: workspace.id,
                item: serializeShoppingItem(
                    item,
                    workspace
                )
            };
        }
    );
};

const getShoppingItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const item =
                await getQuickItemWithDetails(
                    workspace.id,
                    itemId,
                    transaction
                );

            return {
                workspaceId: workspace.id,
                item: serializeShoppingItem(
                    item,
                    workspace
                )
            };
        }
    );
};

const updateShoppingItem = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const item =
                await getLockedQuickItem(
                    workspace.id,
                    itemId,
                    transaction
                );

            assertManualManagementAllowed(
                item,
                workspace,
                'EDIT'
            );

            const currentQuantity =
                normalizeQuantity(item.quantity);

            const nextQuantity =
                data.quantity ?? currentQuantity;

            const nextUnit =
                data.unit ?? item.unit;

            if (
                !isQuantityCompatibleWithUnit(
                    nextQuantity,
                    nextUnit
                )
            ) {
                throw new AppError(
                    'Quantity is incompatible with the measurement unit',
                    400,
                    'VALIDATION_ERROR',
                    [
                        {
                            field: 'body.quantity',
                            message:
                                'Quantity is incompatible with the resulting measurement unit'
                        }
                    ]
                );
            }

            const changes = {};

            if (
                data.name !== undefined &&
                data.name !== item.name
            ) {
                const ingredient =
                    await ingredientService.matchIngredient(
                        data.name,
                        transaction
                    );

                changes.name = data.name;
                changes.ingredientId =
                    ingredient?.id ?? null;
            }

            if (
                data.quantity !== undefined &&
                nextQuantity !== currentQuantity
            ) {
                changes.quantity = nextQuantity;
            }

            if (
                data.unit !== undefined &&
                data.unit !== item.unit
            ) {
                changes.unit = data.unit;
            }

            if (
                data.notes !== undefined &&
                data.notes !== (item.notes ?? null)
            ) {
                changes.notes = data.notes;
            }

            const changed =
                Object.keys(changes).length > 0;

            if (changed) {
                const [updatedCount] =
                    await shoppingItemRepository
                        .updateUnclaimedManual(
                            workspace.id,
                            itemId,
                            changes,
                            transaction
                        );

                if (updatedCount !== 1) {
                    throw shoppingItemChanged();
                }
            }

            const updatedItem =
                await getQuickItemWithDetails(
                    workspace.id,
                    itemId,
                    transaction
                );

            return {
                workspaceId: workspace.id,
                changed,
                item: serializeShoppingItem(
                    updatedItem,
                    workspace
                )
            };
        }
    );
};

const deleteShoppingItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const item =
                await getLockedQuickItem(
                    workspace.id,
                    itemId,
                    transaction
                );

            assertManualManagementAllowed(
                item,
                workspace,
                'DELETE'
            );

            const deletedCount =
                await shoppingItemRepository
                    .deleteUnclaimedManual(
                        workspace.id,
                        itemId,
                        transaction
                    );

            if (deletedCount !== 1) {
                throw shoppingItemChanged();
            }

            return {
                workspaceId: workspace.id,
                itemId: String(item.id),
                deleted: true
            };
        }
    );
};

export default {
    getQuickShoppingList,
    createShoppingItem,
    getShoppingItem,
    updateShoppingItem,
    deleteShoppingItem
};
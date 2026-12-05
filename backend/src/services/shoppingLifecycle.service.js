import monthlyPlanRuntimeService from './monthlyPlanRuntime.service.js';
import householdMemberRepository from '../repositories/householdMember.repository.js';
import shoppingItemRepository from '../repositories/shoppingItem.repository.js';
import AppError from '../utils/AppError.js';
import pantryService from './pantry.service.js';
import pantryItemRepository from '../repositories/pantryItem.repository.js';
import monthlyPlanRepository from '../repositories/monthlyPlan.repository.js';
import monthlyPlanItemRepository from '../repositories/monthlyPlanItem.repository.js';
import monthlyPlanTimingService from './monthlyPlanTiming.service.js';
import lowStockShoppingService from './lowStockShopping.service.js';
import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

import {
    serializeShoppingItem,
    getShoppingItemPermissions
} from '../utils/shoppingItem.serializer.js';

import {
    serializeMonthlyPlanItem
} from '../utils/monthlyPlanItem.serializer.js';

const assertHouseholdWorkspace = (workspace) => {
    if (workspace.mode !== 'HOUSEHOLD') {
        throw new AppError(
            'This shopping action is only available in household workspaces',
            403,
            'SHOPPING_HOUSEHOLD_ONLY'
        );
    }
};

const assertAdmin = (workspace) => {
    if (workspace.role !== 'ADMIN') {
        throw new AppError(
            'Only household administrators can assign buyers',
            403,
            'SHOPPING_ADMIN_REQUIRED'
        );
    }
};

const getLockedLifecycleItem = async (
    workspace,
    itemId,
    transaction,
    now
) => {
    const item =
        await shoppingItemRepository.findByIdForUpdate(
            workspace.id,
            itemId,
            transaction
        );

    if (!item) {
        throw new AppError(
            'Shopping item not found',
            404,
            'SHOPPING_ITEM_NOT_FOUND'
        );
    }

    if (item.activeList === SHOPPING_LISTS.QUICK) {
        return {
            item,
            planStatus: null
        };
    }

    if (item.activeList !== SHOPPING_LISTS.MONTHLY) {
        throw new Error(
            'Invalid shopping item list type'
        );
    }

    if (item.monthlyPlanItemId == null) {
        throw new Error(
            'Monthly shopping task has no linked monthly requirement'
        );
    }

    const monthlyItem =
        await monthlyPlanItemRepository.findByIdForUpdate(
            workspace.id,
            item.monthlyPlanItemId,
            transaction
        );

    if (!monthlyItem) {
        throw new Error(
            'Linked monthly requirement could not be resolved'
        );
    }

    const plan =
        await monthlyPlanRepository.findByIdForUpdate(
            workspace.id,
            monthlyItem.monthlyPlanId,
            transaction
        );

    if (!plan) {
        throw new Error(
            'Linked monthly plan could not be resolved'
        );
    }

    const planStatus =
        await monthlyPlanTimingService.resolveEffectiveStatus(
            workspace.id,
            plan,
            now,
            transaction
        );

    if (
        planStatus === MONTHLY_PLAN_STATUSES.PLANNING
    ) {
        throw new AppError(
            'Purchasing is unavailable until the monthly plan becomes active',
            409,
            'MONTHLY_PLAN_NOT_ACTIVE'
        );
    }

    if (
        planStatus === MONTHLY_PLAN_STATUSES.CLOSED ||
        monthlyItem.statusAtClosure != null
    ) {
        throw new AppError(
            'Closed monthly plans are read-only',
            409,
            'MONTHLY_PLAN_CLOSED'
        );
    }

    return {
        item,
        planStatus
    };
};

const assertItemUnassigned = (item) => {
    if (
        item.status !== SHOPPING_STATUSES.TO_BUY ||
        item.assignedTo != null
    ) {
        throw new AppError(
            'Shopping item is no longer available for claiming or assignment',
            409,
            'SHOPPING_ITEM_NOT_CLAIMABLE'
        );
    }
};

const assertItemClaimed = (item) => {
    if (item.status !== SHOPPING_STATUSES.CLAIMED) {
        throw new AppError(
            'Only claimed shopping items can be released',
            409,
            'SHOPPING_ITEM_NOT_CLAIMED'
        );
    }
};

const assertPermission = (allowed) => {
    if (!allowed) {
        throw new AppError(
            'You do not have permission to perform this shopping action',
            403,
            'SHOPPING_ITEM_FORBIDDEN'
        );
    }
};

const getItemResponse = async (
    workspace,
    itemId,
    transaction,
    planStatus = null
) => {
    const item =
        await shoppingItemRepository.findByIdWithDetails(
            workspace.id,
            itemId,
            transaction
        );

    if (!item) {
        throw new AppError(
            'Shopping item not found',
            404,
            'SHOPPING_ITEM_NOT_FOUND'
        );
    }

    const response = {
        workspaceId: workspace.id,
        item: serializeShoppingItem(
            item,
            workspace,
            planStatus
        )
    };

    if (item.activeList === SHOPPING_LISTS.MONTHLY) {
        const monthlyItem =
            await monthlyPlanItemRepository.findByIdWithDetails(
                workspace.id,
                item.monthlyPlanItemId,
                transaction
            );

        if (!monthlyItem) {
            throw new Error(
                'Linked monthly requirement could not be retrieved'
            );
        }

        response.planStatus = planStatus;

        response.monthlyItem =
            serializeMonthlyPlanItem(
                monthlyItem,
                workspace,
                planStatus
            );
    }

    return response;
};

const applyBuyerTransition = async (
    workspace,
    item,
    data,
    transaction,
    planStatus = null
) => {
    const [updatedCount] =
        await shoppingItemRepository.updateBuyerState(
            workspace.id,
            item.id,
            item.status,
            item.assignedTo ?? null,
            data,
            transaction,
            item.activeList
        );

    if (updatedCount !== 1) {
        throw new AppError(
            'Shopping item has changed. Refresh the shopping list',
            409,
            'SHOPPING_ITEM_CHANGED'
        );
    }

    if (
        item.source === SHOPPING_SOURCES.LOW_STOCK &&
        item.status === SHOPPING_STATUSES.CLAIMED &&
        data.status === SHOPPING_STATUSES.TO_BUY
    ) {
        const result =
            await lowStockShoppingService.reconcileReleasedTask(
                workspace.id,
                item,
                transaction
            );

        if (result.removed) {
            return {
                workspaceId: workspace.id,
                itemId: String(item.id),
                removed: true,
                item: null
            };
        }
    }

    return getItemResponse(
        workspace,
        item.id,
        transaction,
        planStatus
    );
};

const claimShoppingItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            assertHouseholdWorkspace(workspace);

            const {
                item,
                planStatus
            } = await getLockedLifecycleItem(
                workspace,
                itemId,
                transaction,
                now
            );

            assertItemUnassigned(item);

            const permissions =
                getShoppingItemPermissions(
                    item,
                    workspace,
                    planStatus
                );

            assertPermission(
                permissions.canClaim
            );

            return applyBuyerTransition(
                workspace,
                item,
                {
                    status: SHOPPING_STATUSES.CLAIMED,
                    assignedTo: workspace.userId,
                    claimedAt: now
                },
                transaction,
                planStatus
            );
        }
    );
};

const assignShoppingItem = async (
    userId,
    workspaceId,
    itemId,
    buyerUserId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            assertHouseholdWorkspace(workspace);
            assertAdmin(workspace);

            const {
                item,
                planStatus
            } = await getLockedLifecycleItem(
                workspace,
                itemId,
                transaction,
                now
            );

            assertItemUnassigned(item);

            const permissions =
                getShoppingItemPermissions(
                    item,
                    workspace,
                    planStatus
                );

            assertPermission(
                permissions.canAssign
            );

            const buyerMembership =
                await householdMemberRepository.findByHouseholdAndUser(
                    workspace.householdId,
                    buyerUserId,
                    transaction
                );

            if (!buyerMembership) {
                throw new AppError(
                    'The selected buyer is not a member of this household',
                    400,
                    'SHOPPING_BUYER_NOT_MEMBER'
                );
            }

            return applyBuyerTransition(
                workspace,
                item,
                {
                    status: SHOPPING_STATUSES.CLAIMED,
                    assignedTo: String(
                        buyerMembership.userId
                    ),
                    claimedAt: now
                },
                transaction,
                planStatus
            );
        }
    );
};

const releaseShoppingItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            assertHouseholdWorkspace(workspace);

            const {
                item,
                planStatus
            } = await getLockedLifecycleItem(
                workspace,
                itemId,
                transaction,
                now
            );

            assertItemClaimed(item);

            const permissions =
                getShoppingItemPermissions(
                    item,
                    workspace,
                    planStatus
                );

            assertPermission(
                permissions.canRelease
            );

            return applyBuyerTransition(
                workspace,
                item,
                {
                    status: SHOPPING_STATUSES.TO_BUY,
                    assignedTo: null,
                    claimedAt: null
                },
                transaction,
                planStatus
            );
        }
    );
};

const purchaseShoppingItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const {
                item,
                planStatus
            } = await getLockedLifecycleItem(
                workspace,
                itemId,
                transaction,
                now
            );

            const isPersonal =
                workspace.mode === 'PERSONAL';

            const isHousehold =
                workspace.mode === 'HOUSEHOLD';

            const isValidPersonalState =
                isPersonal &&
                item.status === SHOPPING_STATUSES.TO_BUY &&
                item.assignedTo == null;

            const isValidHouseholdState =
                isHousehold &&
                item.status === SHOPPING_STATUSES.CLAIMED &&
                item.assignedTo != null;

            if (
                !isValidPersonalState &&
                !isValidHouseholdState
            ) {
                throw new AppError(
                    'Shopping item cannot be purchased from its current status',
                    409,
                    'SHOPPING_ITEM_NOT_PURCHASABLE'
                );
            }

            const permissions =
                getShoppingItemPermissions(
                    item,
                    workspace,
                    planStatus
                );

            assertPermission(
                permissions.canMarkBought
            );

            const [updatedCount] =
                await shoppingItemRepository.updatePurchaseState(
                    workspace.id,
                    item.id,
                    item.status,
                    item.assignedTo ?? null,
                    workspace.userId,
                    now,
                    transaction,
                    item.activeList
                );

            if (updatedCount !== 1) {
                throw new AppError(
                    'Shopping item has changed. Refresh the shopping list',
                    409,
                    'SHOPPING_ITEM_CHANGED'
                );
            }

            return getItemResponse(
                workspace,
                item.id,
                transaction,
                planStatus
            );
        }
    );
};

const resolveRestockProduct = async (
    workspace,
    item,
    data,
    transaction
) => {
    if (item.source !== SHOPPING_SOURCES.LOW_STOCK) {
        return {
            data,
            barcode: null
        };
    }

    if (data.unit !== item.unit) {
        throw new AppError(
            'Restocking unit must match the original low-stock product unit',
            409,
            'SHOPPING_RESTOCK_UNIT_MISMATCH'
        );
    }

    if (item.sourcePantryItemId != null) {
        const sourceItem =
            await pantryItemRepository.findByIdForUpdate(
                workspace.id,
                item.sourcePantryItemId,
                transaction
            );

        if (!sourceItem) {
            throw new AppError(
                'The original pantry product could not be resolved',
                409,
                'SHOPPING_RESTOCK_PRODUCT_UNAVAILABLE'
            );
        }

        if (sourceItem.unit !== data.unit) {
            throw new AppError(
                'Restocking unit must match the original pantry product unit',
                409,
                'SHOPPING_RESTOCK_UNIT_MISMATCH'
            );
        }

        return {
            data: {
                ...data,
                name: sourceItem.name,
                unit: sourceItem.unit
            },
            barcode: sourceItem.barcode ?? null
        };
    }

    const productKey =
        item.lowStockProductKey ?? '';

    if (productKey.startsWith('B:')) {
        const barcode = productKey.slice(2);

        if (!/^\d{1,32}$/.test(barcode)) {
            throw new AppError(
                'The original product barcode is invalid',
                409,
                'SHOPPING_RESTOCK_PRODUCT_UNAVAILABLE'
            );
        }

        return {
            data: {
                ...data,
                name: item.name,
                unit: item.unit
            },
            barcode
        };
    }

    if (productKey.startsWith('N:')) {
        const name = productKey.slice(2).trim();

        if (!name || name.length > 150) {
            throw new AppError(
                'The original product name is invalid',
                409,
                'SHOPPING_RESTOCK_PRODUCT_UNAVAILABLE'
            );
        }

        return {
            data: {
                ...data,
                name,
                unit: item.unit
            },
            barcode: null
        };
    }

    throw new AppError(
        'The original low-stock product identity could not be resolved',
        409,
        'SHOPPING_RESTOCK_PRODUCT_UNAVAILABLE'
    );
};

const restockShoppingItem = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const {
                item,
                planStatus
            } = await getLockedLifecycleItem(
                workspace,
                itemId,
                transaction,
                now
            );

            if (
                item.status !==
                SHOPPING_STATUSES.PURCHASED_AWAITING_PANTRY
            ) {
                throw new AppError(
                    'Shopping item is not awaiting pantry restocking',
                    409,
                    'SHOPPING_ITEM_NOT_RESTOCKABLE'
                );
            }

            const permissions =
                getShoppingItemPermissions(
                    item,
                    workspace,
                    planStatus
                );

            assertPermission(
                permissions.canRestock
            );

            const restockProduct =
                await resolveRestockProduct(
                    workspace,
                    item,
                    data,
                    transaction
                );

            const pantryResult =
                await pantryService.createPantryItemInTransaction(
                    workspace,
                    transaction,
                    restockProduct.data,
                    {
                        barcode: restockProduct.barcode,

                        beforeReconcile: async ({
                            pantryItemId
                        }) => {
                            const [updatedCount] =
                                await shoppingItemRepository.updateRestockState(
                                    workspace.id,
                                    item.id,
                                    workspace.userId,
                                    pantryItemId,
                                    now,
                                    transaction,
                                    item.activeList
                                );

                            if (updatedCount !== 1) {
                                throw new AppError(
                                    'Shopping item has changed. Refresh the shopping list',
                                    409,
                                    'SHOPPING_ITEM_CHANGED'
                                );
                            }
                        }
                    }
                );

            const response =
                await getItemResponse(
                    workspace,
                    item.id,
                    transaction,
                    planStatus
                );

            return {
                ...response,
                pantry: {
                    ...pantryResult,
                    addedQuantity: data.quantity
                }
            };
        }
    );
};

export default {
    claimShoppingItem,
    assignShoppingItem,
    releaseShoppingItem,
    purchaseShoppingItem,
    restockShoppingItem
};
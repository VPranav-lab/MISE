import lowStockShoppingRepository from '../repositories/lowStockShopping.repository.js';
import pantryItemRepository from '../repositories/pantryItem.repository.js';
import pantryBatchRepository from '../repositories/pantryBatch.repository.js';

import {
    toScaledQuantity,
    fromScaledQuantity,
    resolveMinimumStock,
    getDefaultQuantityStep,
    sumQuantities
} from '../utils/quantity.utils.js';

import {
    MAX_QUANTITY_SCALED
} from '../config/pantry.config.js';

import AppError from '../utils/AppError.js';

const getProductKey = (item) => {
    return item.barcode == null
        ? `N:${item.name.trim()}`
        : `B:${item.barcode}`;
};

const calculateSuggestedQuantity = (
    item,
    totalQuantity
) => {
    const current =
        toScaledQuantity(totalQuantity);

    const minimum =
        toScaledQuantity(
            resolveMinimumStock(
                item.minimumStock,
                item.unit
            )
        );

    if (
        minimum === 0n ||
        current > minimum
    ) {
        return null;
    }

    const step = toScaledQuantity(
        getDefaultQuantityStep(item.unit)
    );

    const maximum =
        item.unit === 'PIECES' ||
        item.unit === 'PACKS'
            ? MAX_QUANTITY_SCALED -
                MAX_QUANTITY_SCALED % 1000n
            : MAX_QUANTITY_SCALED;

    let target = minimum + step;

    if (target > maximum) {
        target = maximum;
    }

    const suggested = target - current;

    if (suggested <= 0n) {
        return null;
    }

    return fromScaledQuantity(suggested);
};

const isUnclaimed = (task) => {
    return (
        task.status === 'TO_BUY' &&
        task.assignedTo == null
    );
};

const findPendingTask = async (
    workspaceId,
    item,
    transaction
) => {
    const productKey = getProductKey(item);

    const tasks =
        await lowStockShoppingRepository.findPendingForUpdate(
            workspaceId,
            item.id,
            productKey,
            item.unit,
            transaction
        );

    if (tasks.length > 1) {
        throw new AppError(
            'Conflicting automatic shopping tasks exist for this product',
            409,
            'LOW_STOCK_TASK_CONFLICT'
        );
    }

    const task = tasks[0] ?? null;

    if (
        task &&
        task.sourcePantryItemId != null &&
        String(task.sourcePantryItemId) !==
            String(item.id)
    ) {
        throw new AppError(
            'Automatic shopping task belongs to another pantry item',
            409,
            'LOW_STOCK_TASK_CONFLICT'
        );
    }

    return {
        task,
        productKey
    };
};

const reconcile = async (
    workspaceId,
    item,
    totalQuantity,
    transaction
) => {
    const suggestedQuantity =
        calculateSuggestedQuantity(
            item,
            totalQuantity
        );

    const { task, productKey } =
        await findPendingTask(
            workspaceId,
            item,
            transaction
        );

    if (task) {
        if (!isUnclaimed(task)) {
            if (
                String(task.sourcePantryItemId) !==
                    String(item.id) ||
                task.lowStockProductKey !==
                    productKey
            ) {
                await lowStockShoppingRepository.updateProductReference(
                    workspaceId,
                    task.id,
                    item.id,
                    productKey,
                    transaction
                );
            }

            return String(task.id);
        }

        if (suggestedQuantity === null) {
            await lowStockShoppingRepository.deleteUnclaimed(
                workspaceId,
                task.id,
                transaction
            );

            return null;
        }

        await lowStockShoppingRepository.updateUnclaimed(
            workspaceId,
            task.id,
            {
                name: item.name,
                ingredientId:
                    item.ingredientId ?? null,
                quantity: suggestedQuantity,
                sourcePantryItemId: item.id,
                lowStockProductKey: productKey
            },
            transaction
        );

        return String(task.id);
    }

    if (suggestedQuantity === null) {
        return null;
    }

    const createdTask =
        await lowStockShoppingRepository.create(
            workspaceId,
            {
                name: item.name,
                ingredientId:
                    item.ingredientId ?? null,
                quantity: suggestedQuantity,
                unit: item.unit,
                sourcePantryItemId: item.id,
                lowStockProductKey: productKey
            },
            transaction
        );

    return String(createdTask.id);
};

const removeUnclaimedForItem = async (
    workspaceId,
    item,
    transaction
) => {
    const { task } = await findPendingTask(
        workspaceId,
        item,
        transaction
    );

    if (!task || !isUnclaimed(task)) {
        return 0;
    }

    return lowStockShoppingRepository.deleteUnclaimed(
        workspaceId,
        task.id,
        transaction
    );
};

const reconcileReleasedTask = async (
    workspaceId,
    task,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    if (
        String(task.workspaceId) !== String(workspaceId) ||
        task.source !== 'LOW_STOCK' ||
        task.activeList !== 'QUICK' ||
        task.status !== 'CLAIMED'
    ) {
        throw new Error(
            'Invalid automatic shopping task for release reconciliation'
        );
    }

    let pantryItem = null;

    if (task.sourcePantryItemId != null) {
        pantryItem =
            await pantryItemRepository.findByIdForUpdate(
                workspaceId,
                task.sourcePantryItemId,
                transaction
            );

        if (!pantryItem) {
            throw new Error(
                'Referenced pantry item could not be resolved'
            );
        }
    } else {
        const productKey =
            task.lowStockProductKey ?? '';

        let identity;

        if (productKey.startsWith('B:')) {
            const barcode = productKey.slice(2);

            if (!/^\d{1,32}$/.test(barcode)) {
                throw new Error(
                    'Invalid automatic shopping product barcode'
                );
            }

            identity = {
                name: task.name,
                barcode,
                unit: task.unit
            };
        } else if (productKey.startsWith('N:')) {
            const name = productKey.slice(2).trim();

            if (!name || name.length > 150) {
                throw new Error(
                    'Invalid automatic shopping product name'
                );
            }

            identity = {
                name,
                barcode: null,
                unit: task.unit
            };
        } else {
            throw new Error(
                'Invalid automatic shopping product identity'
            );
        }

        const existingItem =
            await pantryItemRepository.findByIdentity(
                workspaceId,
                identity,
                transaction
            );

        if (!existingItem) {
            return {
                itemId: String(task.id),
                removed: false
            };
        }

        pantryItem =
            await pantryItemRepository.findByIdForUpdate(
                workspaceId,
                existingItem.id,
                transaction
            );

        if (!pantryItem) {
            throw new Error(
                'Pantry product changed during reconciliation'
            );
        }
    }

    if (pantryItem.unit !== task.unit) {
        throw new Error(
            'Automatic shopping task has an incompatible pantry unit'
        );
    }

    const batches =
        await pantryBatchRepository.findAllForUpdate(
            workspaceId,
            pantryItem.id,
            transaction
        );

    const totalQuantity = sumQuantities(
        batches.map((batch) => batch.quantity)
    );

    const reconciledTaskId = await reconcile(
        workspaceId,
        pantryItem,
        totalQuantity,
        transaction
    );

    if (
        reconciledTaskId !== null &&
        reconciledTaskId !== String(task.id)
    ) {
        throw new AppError(
            'Conflicting automatic shopping tasks exist for this product',
            409,
            'LOW_STOCK_TASK_CONFLICT'
        );
    }

    return {
        itemId: String(task.id),
        removed: reconciledTaskId === null
    };
};

export default {
    getProductKey,
    calculateSuggestedQuantity,
    reconcile,
    removeUnclaimedForItem,
    reconcileReleasedTask
};

import workspaceAccessService from './workspaceAccess.service.js';
import ingredientService from './ingredient.service.js';
import pantryImageService from './pantryImage.service.js';
import pantryDeletionRepository from '../repositories/pantryDeletion.repository.js';
import pantryItemRepository from '../repositories/pantryItem.repository.js';
import pantryBatchRepository from '../repositories/pantryBatch.repository.js';
import lowStockShoppingService from './lowStockShopping.service.js';
import pantryConsumptionService from './pantryConsumption.service.js';
import pantryAlertService
    from './pantryAlert.service.js';

import notificationEventService
    from './notificationEvent.service.js';
import {
    toScaledQuantity,
    fromScaledQuantity,
    normalizeQuantity,
    resolveMinimumStock,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';

import {
    MAX_QUANTITY_SCALED
} from '../config/pantry.config.js';

import {
    serializePantryItem
} from '../utils/pantryItem.serializer.js';

import AppError from '../utils/AppError.js';

const ensureStockCapacity = (
    batches,
    additionalQuantity
) => {
    const currentQuantity = batches.reduce(
        (total, batch) =>
            total + toScaledQuantity(batch.quantity),
        0n
    );

    const newTotal =
        currentQuantity +
        toScaledQuantity(additionalQuantity);

    if (newTotal > MAX_QUANTITY_SCALED) {
        throw new AppError(
            'Total pantry quantity exceeds the allowed limit',
            409,
            'STOCK_LIMIT_EXCEEDED'
        );
    }
};

const ensurePackageCompatibility = (
    item,
    data
) => {
    if (data.packageQuantity == null) {
        return;
    }

    const storedQuantity =
        item.packageQuantity == null
            ? null
            : normalizeQuantity(item.packageQuantity);

    if (
        storedQuantity !==
            normalizeQuantity(data.packageQuantity) ||
        item.packageUnit !== data.packageUnit
    ) {
        throw new AppError(
            'Package information differs from the existing pantry item. Edit the item before adding stock',
            409,
            'PACKAGE_INFORMATION_MISMATCH'
        );
    }
};

const createPantryItemInTransaction = async (
    workspace,
    transaction,
    data,
    {
        barcode = null,
        beforeReconcile
    } = {}
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    const userId = workspace.userId;

    const name = data.name
        .trim()
        .replace(/\s+/g, ' ');

    let item =
        await pantryItemRepository.findByIdentity(
            workspace.id,
            {
                name,
                barcode,
                unit: data.unit
            },
            transaction
        );

    let createdItem = false;

    if (item) {
        item =
            await pantryItemRepository.findByIdForUpdate(
                workspace.id,
                item.id,
                transaction
            );

        if (!item) {
            throw new AppError(
                'Pantry item not found',
                404,
                'PANTRY_ITEM_NOT_FOUND'
            );
        }

        ensurePackageCompatibility(
            item,
            data
        );

        const batches =
            await pantryBatchRepository.findAllForUpdate(
                workspace.id,
                item.id,
                transaction
            );

        ensureStockCapacity(
            batches,
            data.quantity
        );
    } else {
        const ingredient =
            await ingredientService.matchIngredient(
                name,
                transaction
            );

        const minimumStock =
            resolveMinimumStock(
                data.minimumStock,
                data.unit
            );

        item = await pantryItemRepository.create(
            workspace.id,
            {
                name,
                ingredientId: ingredient?.id ?? null,
                barcode,
                imageUrl: null,
                unit: data.unit,
                minimumStock,
                packageQuantity:
                    data.packageQuantity ?? null,
                packageUnit:
                    data.packageUnit ?? null,
                createdBy: userId
            },
            transaction
        );

        createdItem = true;
    }

    const batch = await pantryBatchRepository.create(
        workspace.id,
        item.id,
        {
            quantity: data.quantity,
            storageLocation: data.storageLocation,
            expiryDate: data.expiryDate ?? null,
            createdBy: userId
        },
        transaction
    );

    if (beforeReconcile) {
        await beforeReconcile({
            pantryItemId: String(item.id),
            addedBatchId: String(batch.id)
        });
    }

    return {
        createdItem,
        addedBatchId: String(batch.id),
        item: await getUpdatedPantryItem(
            workspace,
            item.id,
            transaction
        )
    };
};

const createPantryItem = async (
    userId,
    workspaceId,
    data
) => {
    return workspaceAccessService.withWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) =>
            createPantryItemInTransaction(
                workspace,
                transaction,
                data
            )
    );
};


const EXPIRING_STATUSES = new Set([
    'EXPIRED',
    'EXPIRES_TODAY',
    'EXPIRING_SOON'
]);

const matchesSearch = (
    item,
    search,
    matchedIngredientId
) => {
    if (!search) {
        return true;
    }

    const name =
        ingredientService.normalizeIngredientName(
            item.name
        );

    const canonicalName = item.ingredient
        ? ingredientService.normalizeIngredientName(
            item.ingredient.canonicalName
        )
        : '';

    const barcode = item.barcode ?? '';

    return (
        name.includes(search) ||
        canonicalName.includes(search) ||
        barcode.includes(search) ||
        (
            matchedIngredientId !== null &&
            item.ingredient?.id === matchedIngredientId
        )
    );
};

const matchesFilter = (item, filter) => {
    if (filter === 'EXPIRING') {
        return EXPIRING_STATUSES.has(
            item.expiryStatus
        );
    }

    if (filter === 'LOW_STOCK') {
        return item.lowStock;
    }

    return true;
};

const matchesStorageLocation = (
    item,
    storageLocation
) => {
    if (!storageLocation) {
        return true;
    }

    return item.storageLocations.includes(
        storageLocation
    );
};

const getPantryItems = async (
    userId,
    workspaceId,
    {
        search = '',
        filter = 'ALL',
        storageLocation
    } = {}
) => {
    return workspaceAccessService.withWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const now = new Date();

            const normalizedSearch =
                ingredientService.normalizeIngredientName(
                    search
                );

            const matchedIngredient = normalizedSearch
                ? await ingredientService.matchIngredient(
                    normalizedSearch,
                    transaction
                )
                : null;

            const matchedIngredientId = matchedIngredient
                ? String(matchedIngredient.id)
                : null;

            const records =
                await pantryItemRepository.findAllByWorkspaceId(
                    workspace.id,
                    transaction
                );

            const allItems = records.map(
                (item) => serializePantryItem(
                    item,
                    workspace.timezone,
                    now
                )
            );

            const activeItems = allItems.filter(
                (item) =>
                    toScaledQuantity(item.totalQuantity) > 0n
            );

            const items = activeItems.filter(
                (item) =>
                    matchesSearch(
                        item,
                        normalizedSearch,
                        matchedIngredientId
                    ) &&
                    matchesFilter(
                        item,
                        filter
                    ) &&
                    matchesStorageLocation(
                        item,
                        storageLocation
                    )
            );

            return {
                workspaceId: workspace.id,
                timezone: workspace.timezone,
                totalCount: activeItems.length,
                filteredCount: items.length,
                summary: {
                    all: activeItems.length,
                    expiring: activeItems.filter(
                        (item) =>
                            EXPIRING_STATUSES.has(
                                item.expiryStatus
                            )
                    ).length,
                    lowStock: activeItems.filter(
                        (item) => item.lowStock
                    ).length
                },
                filters: {
                    search,
                    filter,
                    storageLocation:
                        storageLocation ?? null
                },
                items
            };
        }
    );
};

const getPantryItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return workspaceAccessService.withWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const item =
                await pantryItemRepository.findByIdWithBatches(
                    workspace.id,
                    itemId,
                    transaction
                );

            if (!item) {
                throw new AppError(
                    'Pantry item not found',
                    404,
                    'PANTRY_ITEM_NOT_FOUND'
                );
            }

            const serializedItem = serializePantryItem(
                item,
                workspace.timezone
            );

            if (
                toScaledQuantity(
                    serializedItem.totalQuantity
                ) === 0n
            ) {
                throw new AppError(
                    'Pantry item not found',
                    404,
                    'PANTRY_ITEM_NOT_FOUND'
                );
            }

            return serializedItem;
        }
    );
};

const withLockedPantryStock = async (
    userId,
    workspaceId,
    itemId,
    operation
) => {
    return workspaceAccessService.withWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction }) => {
            const item =
                await pantryItemRepository.findByIdForUpdate(
                    workspace.id,
                    itemId,
                    transaction
                );

            if (!item) {
                throw new AppError(
                    'Pantry item not found',
                    404,
                    'PANTRY_ITEM_NOT_FOUND'
                );
            }

            const batches =
                await pantryBatchRepository.findAllForUpdate(
                    workspace.id,
                    item.id,
                    transaction
                );

            const total = batches.reduce(
                (sum, batch) =>
                    sum + toScaledQuantity(batch.quantity),
                0n
            );

            if (total === 0n) {
                throw new AppError(
                    'Pantry item has no remaining stock',
                    409,
                    'INVALID_PANTRY_STOCK'
                );
            }

            return operation({
                workspace,
                transaction,
                item,
                batches,
                total
            });
        }
    );
};

const ensureCompatibleQuantity = (
    quantity,
    unit
) => {
    if (
        !isQuantityCompatibleWithUnit(
            quantity,
            unit
        ) ||
        toScaledQuantity(quantity) === 0n
    ) {
        throw new AppError(
            'Quantity is incompatible with the measurement unit',
            400,
            'INVALID_QUANTITY_FOR_UNIT'
        );
    }
};

const requireExistingBatch = (
    batches,
    batchId
) => {
    const batch = batches.find(
        (record) =>
            String(record.id) === String(batchId)
    );

    if (!batch) {
        throw new AppError(
            'Pantry batch not found',
            404,
            'PANTRY_BATCH_NOT_FOUND'
        );
    }

    return batch;
};


const getUpdatedPantryItem = async (
    workspace,
    itemId,
    transaction
) => {
    const item =
        await pantryItemRepository.findByIdWithBatches(
            workspace.id,
            itemId,
            transaction
        );

    if (!item) {
        throw new Error(
            'Unable to retrieve updated pantry item'
        );
    }

    const now = new Date();

    const serialized = serializePantryItem(
        item,
        workspace.timezone,
        now
    );

    if (
        toScaledQuantity(
            serialized.totalQuantity
        ) === 0n
    ) {
        throw new Error(
            'Pantry stock invariant violated'
        );
    }

    await lowStockShoppingService.reconcile(
        workspace.id,
        item,
        serialized.totalQuantity,
        transaction
    );

    const alertResult =
        await pantryAlertService.reconcileItemAlerts(
            workspace,
            serialized,
            transaction,
            now
        );

    await notificationEventService.queueAlertEvents(
        workspace,
        alertResult.createdAlerts,
        transaction,
        now
    );

    return serialized;
};

const sortBatchesForConsumption = (batches) => {
    return [...batches].sort((first, second) => {
        if (
            first.expiryDate != null &&
            second.expiryDate == null
        ) {
            return -1;
        }

        if (
            first.expiryDate == null &&
            second.expiryDate != null
        ) {
            return 1;
        }

        if (
            first.expiryDate != null &&
            second.expiryDate != null &&
            first.expiryDate !== second.expiryDate
        ) {
            return first.expiryDate < second.expiryDate
                ? -1
                : 1;
        }

        const timeDifference =
            new Date(first.createdAt).getTime() -
            new Date(second.createdAt).getTime();

        if (timeDifference !== 0) {
            return timeDifference;
        }

        const firstId = BigInt(first.id);
        const secondId = BigInt(second.id);

        if (firstId < secondId) return -1;
        if (firstId > secondId) return 1;

        return 0;
    });
};

const throwDeletionRequired = (
    item,
    total
) => {
    throw new AppError(
        'Deleting the pantry item requires confirmation',
        409,
        'ITEM_DELETION_REQUIRED',
        {
            itemId: String(item.id),
            currentQuantity: fromScaledQuantity(total),
            unit: item.unit
        }
    );
};

const addPantryBatch = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item,
            batches
        }) => {
            ensureCompatibleQuantity(
                data.quantity,
                item.unit
            );

            ensureStockCapacity(
                batches,
                data.quantity
            );

            const batch =
                await pantryBatchRepository.create(
                    workspace.id,
                    item.id,
                    {
                        quantity: data.quantity,
                        storageLocation:
                            data.storageLocation,
                        expiryDate:
                            data.expiryDate ?? null,
                        createdBy: userId
                    },
                    transaction
                );

            return {
                addedBatchId: String(batch.id),
                addedQuantity: normalizeQuantity(
                    data.quantity
                ),
                item: await getUpdatedPantryItem(
                    workspace,
                    item.id,
                    transaction
                )
            };
        }
    );
};

const consumePantryQuantity = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item,
            batches,
            total
        }) => {
            ensureCompatibleQuantity(
                data.quantity,
                item.unit
            );

            const requested =
                toScaledQuantity(data.quantity);

            if (requested > total) {
                throw new AppError(
                    'Requested quantity exceeds available stock',
                    409,
                    'INSUFFICIENT_STOCK',
                    {
                        currentQuantity:
                            fromScaledQuantity(total),
                        requestedQuantity:
                            fromScaledQuantity(requested)
                    }
                );
            }

            if (requested === total) {
                throwDeletionRequired(
                    item,
                    total
                );
            }

            let remaining = requested;

            const removedBatchIds = [];
            const updatedBatchIds = [];

            const orderedBatches =
                sortBatchesForConsumption(
                    batches.filter(
                        (batch) =>
                            toScaledQuantity(batch.quantity) > 0n
                    )
                );

            for (const batch of orderedBatches) {
                if (remaining === 0n) {
                    break;
                }

                const available =
                    toScaledQuantity(batch.quantity);

                
                    if (remaining >= available) {
                        await pantryDeletionRepository.resolveBatchAlerts(
                            workspace.id,
                            batch.id,
                            transaction
                        );

                        await pantryBatchRepository.deleteById(
                            workspace.id,
                            item.id,
                            batch.id,
                            transaction
                        );


                    remaining -= available;

                    removedBatchIds.push(
                        String(batch.id)
                    );
                } else {
                    const updatedQuantity =
                        fromScaledQuantity(
                            available - remaining
                        );

                    await pantryBatchRepository.updateById(
                        workspace.id,
                        item.id,
                        batch.id,
                        {
                            quantity: updatedQuantity
                        },
                        transaction
                    );

                    updatedBatchIds.push(
                        String(batch.id)
                    );

                    remaining = 0n;
                }
            }

            if (remaining !== 0n) {
                throw new Error(
                    'Unable to complete stock reduction'
                );
            }

            await pantryConsumptionService.recordConsumption(
                {
                    workspaceId: workspace.id,
                    userId,
                    itemId: item.id,
                    quantity: fromScaledQuantity(requested),
                    consumptionType: 'PARTIAL'
                },
                transaction
            );

            return {
                consumedQuantity:
                    fromScaledQuantity(requested),
                removedBatchIds,
                updatedBatchIds,
                item: await getUpdatedPantryItem(
                    workspace,
                    item.id,
                    transaction
                )
            };
        }
    );
};

const updatePantryBatch = async (
    userId,
    workspaceId,
    itemId,
    batchId,
    data
) => {
    return withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item,
            batches,
            total
        }) => {
            const batch = requireExistingBatch(
                batches,
                batchId
            );

            const updates = {};

            if (data.quantity !== undefined) {
                ensureCompatibleQuantity(
                    data.quantity,
                    item.unit
                );

                const previousQuantity =
                    toScaledQuantity(batch.quantity);

                const newQuantity =
                    toScaledQuantity(data.quantity);

                const newTotal =
                    total -
                    previousQuantity +
                    newQuantity;

                if (
                    newTotal >
                    MAX_QUANTITY_SCALED
                ) {
                    throw new AppError(
                        'Total pantry quantity exceeds the allowed limit',
                        409,
                        'STOCK_LIMIT_EXCEEDED'
                    );
                }

                updates.quantity =
                    fromScaledQuantity(newQuantity);
            }

            if (
                data.storageLocation !== undefined
            ) {
                updates.storageLocation =
                    data.storageLocation;
            }

            if (data.expiryDate !== undefined) {
                updates.expiryDate =
                    data.expiryDate;
            }

            await pantryBatchRepository.updateById(
                workspace.id,
                item.id,
                batch.id,
                updates,
                transaction
            );

            return {
                updatedBatchId: String(batch.id),
                item: await getUpdatedPantryItem(
                    workspace,
                    item.id,
                    transaction
                )
            };
        }
    );
};

const deletePantryBatch = async (
    userId,
    workspaceId,
    itemId,
    batchId
) => {
    return withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item,
            batches,
            total
        }) => {
            const batch = requireExistingBatch(
                batches,
                batchId
            );

            const batchQuantity =
                toScaledQuantity(batch.quantity);

            if (total - batchQuantity === 0n) {
                throwDeletionRequired(
                    item,
                    total
                );
            }

            
            await pantryDeletionRepository.resolveBatchAlerts(
                workspace.id,
                batch.id,
                transaction
            );

            await pantryBatchRepository.deleteById(
                workspace.id,
                item.id,
                batch.id,
                transaction
            );


            return {
                deletedBatchId: String(batch.id),
                removedQuantity:
                    fromScaledQuantity(batchQuantity),
                item: await getUpdatedPantryItem(
                    workspace,
                    item.id,
                    transaction
                )
            };
        }
    );
};

const updatePantryItem = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item
        }) => {
            const updates = {};

            if (data.name !== undefined) {
                const name = data.name
                    .trim()
                    .replace(/\s+/g, ' ');

                if (item.barcode == null) {
                    const existingItem =
                        await pantryItemRepository.findByIdentity(
                            workspace.id,
                            {
                                name,
                                barcode: null,
                                unit: item.unit
                            },
                            transaction
                        );

                    if (
                        existingItem &&
                        String(existingItem.id) !==
                            String(item.id)
                    ) {
                        throw new AppError(
                            'A pantry item with this name and unit already exists',
                            409,
                            'PANTRY_ITEM_ALREADY_EXISTS'
                        );
                    }
                }

                updates.name = name;

                const previousName =
                    ingredientService.normalizeIngredientName(
                        item.name
                    );

                const updatedName =
                    ingredientService.normalizeIngredientName(
                        name
                    );

                if (previousName !== updatedName) {
                    const ingredient =
                        await ingredientService.matchIngredient(
                            name,
                            transaction
                        );

                    updates.ingredientId =
                        ingredient?.id ?? null;
                }
            }

            if (data.minimumStock !== undefined) {
                if (
                    !isQuantityCompatibleWithUnit(
                        data.minimumStock,
                        item.unit
                    )
                ) {
                    throw new AppError(
                        'Minimum stock is incompatible with the measurement unit',
                        400,
                        'INVALID_MINIMUM_STOCK'
                    );
                }

                updates.minimumStock =
                    resolveMinimumStock(
                        data.minimumStock,
                        item.unit
                    );
            }

            if (data.packageQuantity !== undefined) {
                updates.packageQuantity =
                    data.packageQuantity == null
                        ? null
                        : normalizeQuantity(
                            data.packageQuantity
                        );

                updates.packageUnit =
                    data.packageUnit ?? null;
            }

            if (Object.keys(updates).length > 0) {
                await pantryItemRepository.updateById(
                    workspace.id,
                    item.id,
                    updates,
                    transaction
                );
            }

            return getUpdatedPantryItem(
                workspace,
                item.id,
                transaction
            );
        }
    );
};


const deletePantryItem = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    let imagePublicIdToDelete = null;

    const result = await withLockedPantryStock(
        userId,
        workspaceId,
        itemId,
        async ({
            workspace,
            transaction,
            item,
            batches,
            total
        }) => {
            if (data.confirm !== true) {
                throw new AppError(
                    'Pantry item deletion requires confirmation',
                    400,
                    'DELETION_CONFIRMATION_REQUIRED'
                );
            }

            ensureCompatibleQuantity(
                data.expectedTotalQuantity,
                item.unit
            );

            const expectedQuantity =
                toScaledQuantity(
                    data.expectedTotalQuantity
                );

            if (expectedQuantity !== total) {
                throw new AppError(
                    'Pantry quantity has changed. Review the current quantity before confirming deletion',
                    409,
                    'PANTRY_QUANTITY_CHANGED',
                    {
                        itemId: String(item.id),
                        expectedTotalQuantity:
                            fromScaledQuantity(
                                expectedQuantity
                            ),
                        currentTotalQuantity:
                            fromScaledQuantity(total),
                        unit: item.unit
                    }
                );
            }

            let removedShoppingTasks = 0;
            let replenishmentTaskId = null;

            if (data.reason === 'REMOVED') {
                removedShoppingTasks =
                    await lowStockShoppingService.removeUnclaimedForItem(
                        workspace.id,
                        item,
                        transaction
                    );
            } else if (data.reason === 'CONSUMED') {
                await pantryConsumptionService.recordConsumption(
                    {
                        workspaceId: workspace.id,
                        userId,
                        itemId: item.id,
                        quantity: fromScaledQuantity(total),
                        consumptionType: 'COMPLETE'
                    },
                    transaction
                );

                replenishmentTaskId =
                    await lowStockShoppingService.reconcile(
                        workspace.id,
                        item,
                        '0.000',
                        transaction
                    );
            }

            const batchIds = batches.map(
                (batch) => String(batch.id)
            );

            await pantryDeletionRepository.resolveItemAlerts(
                workspace.id,
                item.id,
                batchIds,
                transaction
            );

            const deleted =
                await pantryItemRepository.deleteById(
                    workspace.id,
                    item.id,
                    transaction
                );

            if (deleted !== 1) {
                throw new Error(
                    'Unable to delete pantry item'
                );
            }

            imagePublicIdToDelete =
                item.imagePublicId ?? null;

            return {
                deleted: true,
                itemId: String(item.id),
                name: item.name,
                reason: data.reason,
                removedQuantity:
                    fromScaledQuantity(total),
                unit: item.unit,
                removedBatchCount: batches.length,
                removedShoppingTasks,
                replenishmentTaskId
            };
        }
    );

    if (imagePublicIdToDelete) {
        await pantryImageService.deleteStoredImage(
            imagePublicIdToDelete
        );
    }

    return result;
};

export default {
    createPantryItem,
    createPantryItemInTransaction,
    getPantryItems,
    getPantryItem,
    addPantryBatch,
    consumePantryQuantity,
    updatePantryBatch,
    deletePantryBatch,
    updatePantryItem,
    deletePantryItem
};




import {
    normalizeQuantity,
    sumQuantities,
    resolveMinimumStock,
    isLowStock,
    toScaledQuantity,
    getDefaultQuantityStep
} from './quantity.utils.js';

import {
    daysUntilExpiry,
    getExpiryStatus
} from './expiryDate.utils.js';

export const serializePantryItem = (
    item,
    timezone,
    now = new Date()
) => {
    const batches = (item.batches ?? [])
        .filter(
            (batch) => toScaledQuantity(batch.quantity) > 0n
        );

    const totalQuantity = sumQuantities(
        batches.map((batch) => batch.quantity)
    );

    const minimumStock = resolveMinimumStock(
        item.minimumStock,
        item.unit
    );

    const storageLocations = [
        ...new Set(
            batches.map((batch) => batch.storageLocation)
        )
    ].sort();

    const expiryDates = batches
        .map((batch) => batch.expiryDate)
        .filter((expiryDate) => expiryDate != null)
        .sort();

    const nextExpiryDate = expiryDates[0] ?? null;

    const storageQuantities = storageLocations.map(
        (storageLocation) => ({
            storageLocation,
            quantity: sumQuantities(
                batches
                    .filter(
                        (batch) =>
                            batch.storageLocation === storageLocation
                    )
                    .map((batch) => batch.quantity)
            )
        })
    );

    return {
        id: String(item.id),
        workspaceId: String(item.workspaceId),
        name: item.name,
        ingredient: item.ingredient
            ? {
                id: String(item.ingredient.id),
                canonicalName: item.ingredient.canonicalName
            }
            : null,
        barcode: item.barcode ?? null,
        imageUrl: item.imageUrl ?? null,
        unit: item.unit,
        totalQuantity,
        minimumStock,
        quantityStep: getDefaultQuantityStep(item.unit),
        lowStock: isLowStock(
            totalQuantity,
            minimumStock
        ),
        packageQuantity:
            item.packageQuantity == null
                ? null
                : normalizeQuantity(item.packageQuantity),
        packageUnit: item.packageUnit ?? null,
        storageLocations,
        storageQuantities,
        nextExpiryDate,
        daysUntilExpiry: daysUntilExpiry(
            nextExpiryDate,
            timezone,
            now
        ),
        expiryStatus: getExpiryStatus(
            nextExpiryDate,
            timezone,
            now
        ),
        batchCount: batches.length,
        batches: batches.map((batch) => ({
            id: String(batch.id),
            quantity: normalizeQuantity(batch.quantity),
            storageLocation: batch.storageLocation,
            expiryDate: batch.expiryDate ?? null,
            daysUntilExpiry: daysUntilExpiry(
                batch.expiryDate,
                timezone,
                now
            ),
            expiryStatus: getExpiryStatus(
                batch.expiryDate,
                timezone,
                now
            ),
            createdAt: batch.createdAt,
            updatedAt: batch.updatedAt
        })),
        createdAt: item.createdAt,
        updatedAt: item.updatedAt
    };
};

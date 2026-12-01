
import { z } from 'zod';

import {
    PANTRY_UNITS,
    PACKAGE_UNITS,
    STORAGE_LOCATIONS
} from '../config/pantry.config.js';

import {
    isValidQuantity,
    normalizeQuantity,
    toScaledQuantity,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';

import {
    isValidDateOnly
} from '../utils/expiryDate.utils.js';

export const pantryUnitSchema = z.enum(PANTRY_UNITS);

export const packageUnitSchema = z.enum(PACKAGE_UNITS);

export const storageLocationSchema = z.enum(
    STORAGE_LOCATIONS
);

export const pantryNameSchema = z.string()
    .trim()
    .min(1, 'Product name is required')
    .max(150, 'Product name cannot exceed 150 characters');

export const quantitySchema = z.union([
    z.string(),
    z.number()
])
    .refine(
        isValidQuantity,
        'Quantity must be non-negative with up to three decimal places'
    )
    .transform(normalizeQuantity);

export const positiveQuantitySchema = quantitySchema.refine(
    (value) => toScaledQuantity(value) > 0n,
    'Quantity must be greater than zero'
);

export const minimumStockSchema = quantitySchema;

export const expiryDateSchema = z.string()
    .refine(
        isValidDateOnly,
        'Expiry date must be a valid YYYY-MM-DD date'
    )
    .nullable();

export const barcodeSchema = z.string()
    .trim()
    .regex(
        /^\d{1,32}$/,
        'Invalid barcode format'
    );

export const idSchema = z.string().refine(
    (value) =>
        /^[1-9]\d{0,19}$/.test(value) &&
        BigInt(value) <= 18446744073709551615n,
    'Invalid ID'
);

export const pantryItemParamsSchema = z.strictObject({
    itemId: idSchema
});

export const pantryBatchParamsSchema = z.strictObject({
    itemId: idSchema,
    batchId: idSchema
});

const packageFields = {
    packageQuantity: positiveQuantitySchema
        .nullable()
        .optional(),
    packageUnit: packageUnitSchema
        .nullable()
        .optional()
};

const validatePackage = (data, context) => {
    const hasQuantity =
        data.packageQuantity !== null &&
        data.packageQuantity !== undefined;

    const hasUnit =
        data.packageUnit !== null &&
        data.packageUnit !== undefined;

    if (hasQuantity !== hasUnit) {
        context.addIssue({
            code: 'custom',
            path: ['packageQuantity'],
            message: 'Package quantity and package unit must be provided together'
        });
    }

    if (
        hasQuantity &&
        hasUnit &&
        !isQuantityCompatibleWithUnit(
            data.packageQuantity,
            data.packageUnit
        )
    ) {
        context.addIssue({
            code: 'custom',
            path: ['packageQuantity'],
            message: 'Package quantity is incompatible with the package unit'
        });
    }
};

export const createPantryItemSchema = z.strictObject({
    name: pantryNameSchema,
    quantity: positiveQuantitySchema,
    unit: pantryUnitSchema,
    storageLocation: storageLocationSchema,
    expiryDate: expiryDateSchema.default(null),
    minimumStock: minimumStockSchema.optional(),
    ...packageFields
}).superRefine((data, context) => {
    if (
        !isQuantityCompatibleWithUnit(
            data.quantity,
            data.unit
        )
    ) {
        context.addIssue({
            code: 'custom',
            path: ['quantity'],
            message: 'Quantity is incompatible with the measurement unit'
        });
    }

    if (
        data.minimumStock !== undefined &&
        !isQuantityCompatibleWithUnit(
            data.minimumStock,
            data.unit
        )
    ) {
        context.addIssue({
            code: 'custom',
            path: ['minimumStock'],
            message: 'Minimum stock is incompatible with the measurement unit'
        });
    }

    validatePackage(data, context);
});

export const addPantryBatchSchema = z.strictObject({
    quantity: positiveQuantitySchema,
    storageLocation: storageLocationSchema,
    expiryDate: expiryDateSchema.default(null)
});

export const consumeQuantitySchema = z.strictObject({
    quantity: positiveQuantitySchema
});

export const updatePantryItemSchema = z.strictObject({
    name: pantryNameSchema.optional(),
    minimumStock: minimumStockSchema.optional(),
    ...packageFields
}).superRefine((data, context) => {
    if (Object.keys(data).length === 0) {
        context.addIssue({
            code: 'custom',
            message: 'At least one field must be provided'
        });
    }

    const quantityProvided =
        data.packageQuantity !== undefined;

    const unitProvided =
        data.packageUnit !== undefined;

    if (quantityProvided !== unitProvided) {
        context.addIssue({
            code: 'custom',
            path: ['packageQuantity'],
            message: 'Both package fields must be updated together'
        });
    }

    validatePackage(data, context);
});

export const updatePantryBatchSchema = z.strictObject({
    quantity: positiveQuantitySchema.optional(),
    storageLocation: storageLocationSchema.optional(),
    expiryDate: expiryDateSchema.optional()
}).refine(
    (data) => Object.keys(data).length > 0,
    'At least one field must be provided'
);

export const pantryQuerySchema = z.strictObject({
    search: z.string()
        .trim()
        .max(150)
        .default(''),
    filter: z.enum([
        'ALL',
        'EXPIRING',
        'LOW_STOCK'
    ]).default('ALL'),
    storageLocation: storageLocationSchema.optional()
});

export const deletePantryItemSchema = z.strictObject({
    confirm: z.literal(true),
    reason: z.enum([
        'CONSUMED',
        'REMOVED'
    ]),
    expectedTotalQuantity: positiveQuantitySchema
});


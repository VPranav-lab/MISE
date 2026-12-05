import { z } from 'zod';

import {
    SHOPPING_NAME_MAX_LENGTH,
    SHOPPING_NOTES_MAX_LENGTH
} from '../config/shopping.config.js';

import {
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';
import {
    idSchema,
    pantryUnitSchema,
    positiveQuantitySchema,
    createPantryItemSchema
} from './pantry.validation.js';
import {
    MONTHLY_PLAN_PRIORITIES
} from '../config/monthlyPlan.config.js';

const shoppingNameSchema = z.string()
    .trim()
    .min(1, 'Item name is required')
    .max(SHOPPING_NAME_MAX_LENGTH);

const shoppingNotesSchema = z.string()
    .trim()
    .max(SHOPPING_NOTES_MAX_LENGTH)
    .nullable()
    .transform((value) => value === '' ? null : value);

const validateQuantityAndUnit = (data, context) => {
    if (
        data.quantity !== undefined &&
        data.unit !== undefined &&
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
};

export const shoppingItemParamsSchema = z.strictObject({
    itemId: idSchema
});

export const createShoppingItemSchema = z.strictObject({
    name: shoppingNameSchema,
    quantity: positiveQuantitySchema,
    unit: pantryUnitSchema,
    notes: shoppingNotesSchema.default(null)
}).superRefine(validateQuantityAndUnit);

export const updateShoppingItemSchema = z.strictObject({
    name: shoppingNameSchema.optional(),
    quantity: positiveQuantitySchema.optional(),
    unit: pantryUnitSchema.optional(),
    notes: shoppingNotesSchema.optional()
}).superRefine((data, context) => {
    if (Object.keys(data).length === 0) {
        context.addIssue({
            code: 'custom',
            message: 'At least one field must be provided'
        });
    }

    validateQuantityAndUnit(data, context);
});

export const assignShoppingBuyerSchema = z.strictObject({
    userId: idSchema
});

export const emptyShoppingActionBodySchema =
    z.strictObject({}).optional();

export const restockShoppingItemSchema =
    createPantryItemSchema;

const monthlyYearSchema = z.number()
    .int()
    .min(1000)
    .max(9999);

const monthlyMonthSchema = z.number()
    .int()
    .min(1)
    .max(12);

const monthlyPrioritySchema = z.enum([
    MONTHLY_PLAN_PRIORITIES.ESSENTIAL,
    MONTHLY_PLAN_PRIORITIES.OPTIONAL
]);

export const monthlyPlanQuerySchema = z.strictObject({
    year: z.string()
        .regex(/^\d{4}$/)
        .transform(Number)
        .pipe(monthlyYearSchema)
        .optional(),

    month: z.string()
        .regex(/^(0?[1-9]|1[0-2])$/)
        .transform(Number)
        .pipe(monthlyMonthSchema)
        .optional()
}).superRefine((data, context) => {
    if (
        (data.year === undefined) !==
        (data.month === undefined)
    ) {
        context.addIssue({
            code: 'custom',
            path: ['month'],
            message: 'Year and month must be provided together'
        });
    }
});

export const createMonthlyPlanItemSchema =
    z.strictObject({
        year: monthlyYearSchema,
        month: monthlyMonthSchema,
        name: shoppingNameSchema,
        quantity: positiveQuantitySchema,
        unit: pantryUnitSchema,
        priority: monthlyPrioritySchema,
        notes: shoppingNotesSchema.default(null)
    }).superRefine(validateQuantityAndUnit);

export const updateMonthlyPlanItemSchema =
    z.strictObject({
        name: shoppingNameSchema.optional(),
        quantity: positiveQuantitySchema.optional(),
        unit: pantryUnitSchema.optional(),
        priority: monthlyPrioritySchema.optional(),
        notes: shoppingNotesSchema.optional()
    }).superRefine((data, context) => {
        if (Object.keys(data).length === 0) {
            context.addIssue({
                code: 'custom',
                message: 'At least one field must be provided'
            });
        }

        validateQuantityAndUnit(data, context);
    });
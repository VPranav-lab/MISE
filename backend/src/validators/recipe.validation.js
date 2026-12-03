
import { z } from 'zod';

export const recipeSearchQuerySchema = z.strictObject({
    query: z.string()
        .trim()
        .min(1, 'Search query is required')
        .max(100, 'Search query cannot exceed 100 characters')
});

export const recipeParamsSchema = z.strictObject({
    recipeId: z.string()
        .regex(/^\d{1,32}$/, 'Invalid recipe ID')
});

export const recipeIngredientParamsSchema = z.strictObject({
    ingredientName: z.string()
        .trim()
        .min(1, 'Ingredient name is required')
        .max(100, 'Ingredient name cannot exceed 100 characters')
});

export const recipeDiscoveryQuerySchema = z.strictObject({
    query: z.string()
        .trim()
        .max(100, 'Search query cannot exceed 100 characters')
        .optional()
        .default(''),

    filter: z.enum([
        'ALL',
        'IN_MY_PANTRY',
        'QUICK_MEALS'
    ])
        .optional()
        .default('ALL')
});

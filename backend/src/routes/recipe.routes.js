
import { Router } from 'express';

import recipeController
    from '../controllers/recipe.controller.js';

import authenticate
    from '../middleware/auth.middleware.js';

import requireOnboarding
    from '../middleware/onboarding.middleware.js';

import requireWorkspace
    from '../middleware/workspace.middleware.js';

import validate
    from '../middleware/validate.middleware.js';

import {
    recipeSearchQuerySchema,
    recipeParamsSchema,
    recipeIngredientParamsSchema,
    recipeDiscoveryQuerySchema
} from '../validators/recipe.validation.js';

const router = Router();

router.use(authenticate);
router.use(requireOnboarding);
router.use(requireWorkspace);

router.get(
    '/discover',
    validate({
        query: recipeDiscoveryQuerySchema
    }),
    recipeController.discoverRecipes
);

router.get(
    '/search',
    validate({
        query: recipeSearchQuerySchema
    }),
    recipeController.searchRecipes
);

router.get(
    '/categories',
    recipeController.getRecipeCategories
);

router.get(
    '/areas',
    recipeController.getRecipeAreas
);

router.get(
    '/ingredients',
    recipeController.getRecipeIngredients
);

router.get(
    '/by-ingredient/:ingredientName',
    validate({
        params: recipeIngredientParamsSchema
    }),
    recipeController.getRecipesByIngredient
);

router.get(
    '/:recipeId/preview',
    validate({
        params: recipeParamsSchema
    }),
    recipeController.getRecipePreview
);

router.post(
    '/:recipeId/shopping-list',
    validate({
        params: recipeParamsSchema
    }),
    recipeController.addMissingIngredientsToShopping
);

router.get(
    '/:recipeId',
    validate({
        params: recipeParamsSchema
    }),
    recipeController.getRecipeById
);

export default router;

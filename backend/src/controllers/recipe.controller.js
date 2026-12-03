
import mealDbService from '../services/mealDb.service.js';
import recipeDiscoveryService
    from '../services/recipeDiscovery.service.js';
import recipeRecommendationService
    from '../services/recipeRecommendation.service.js';
import recipePantryMatchService from '../services/recipePantryMatch.service.js';
import {
    buildRecipeShoppingPlan
} from '../utils/recipeShoppingPlan.utils.js';
import recipePreviewService
    from '../services/recipePreview.service.js';
import recipeShoppingService
    from '../services/recipeShopping.service.js';
const buildPantrySummary = (matches) => {
    const summary = {
        totalIngredients: matches.length,
        availableCount: 0,
        partiallyAvailableCount: 0,
        missingCount: 0,
        quantityUnverifiedCount: 0,
        unmatchedCount: 0,
        expiringSoonCount: 0,
        expiredOnlyCount: 0
    };

    for (const match of matches) {
        switch (match.status) {
            case 'AVAILABLE':
                summary.availableCount += 1;
                break;

            case 'PARTIALLY_AVAILABLE':
                summary.partiallyAvailableCount += 1;
                break;

            case 'MISSING':
                summary.missingCount += 1;
                break;

            case 'QUANTITY_UNVERIFIED':
                summary.quantityUnverifiedCount += 1;
                break;

            case 'UNMATCHED_INGREDIENT':
                summary.unmatchedCount += 1;
                break;
        }

        if (match.expiry?.expiringSoon) {
            summary.expiringSoonCount += 1;
        }

        if (match.expiry?.expiredOnly) {
            summary.expiredOnlyCount += 1;
        }
    }

    return {
        ...summary,

        allAvailable:
            matches.length > 0 &&
            summary.availableCount === matches.length,

        hasMissingIngredients:
            summary.missingCount > 0 ||
            summary.partiallyAvailableCount > 0,

        hasUnverifiedIngredients:
            summary.quantityUnverifiedCount > 0 ||
            summary.unmatchedCount > 0
    };
};


const enrichRecipeWithPantry = (
    recipe,
    matches
) => {
    const ingredients = recipe.ingredients.map(
        (ingredient, index) => {
            const match = matches[index];

            return {
                ...ingredient,

                pantry: {
                    status: match.status,

                    stockPresence:
                        match.stockPresence,

                    matchMethod:
                        match.matchMethod,

                    ingredient:
                        match.ingredient,

                    required:
                        match.required,

                    available:
                        match.available,

                    missing:
                        match.missing,

                    expiry:
                        match.expiry,

                    allocation:
                        match.allocation ?? null
                }
            };
        }
    );

    const {
        shoppingCandidates,
        shoppingReviewCandidates
    } = buildRecipeShoppingPlan(matches);

    return {
        ...recipe,

        ingredients,

        pantryMatch: {
            ...buildPantrySummary(matches),

            shoppingCandidateCount:
                shoppingCandidates.length,

            shoppingReviewCount:
                shoppingReviewCandidates.length,

            hasShoppingCandidates:
                shoppingCandidates.length > 0,

            hasShoppingReview:
                shoppingReviewCandidates.length > 0
        },

        shoppingCandidates,

        shoppingReviewCandidates
    };
};


const searchRecipes = async (req, res) => {
    const recipes = await mealDbService.searchMealsByName(
        req.validated.query.query
    );

    return res.status(200).json({
        success: true,
        message: 'Recipes retrieved successfully',
        data: {
            recipes
        }
    });
};


const getRecipeById = async (req, res) => {
    const recipe = await mealDbService.getMealById(
        req.validated.params.recipeId
    );

    const matches =
        await recipePantryMatchService.matchRecipeIngredients({
            userId: req.auth.userId,
            workspaceId: req.workspace.id,
            recipeIngredients: recipe.ingredients
        });

    const enrichedRecipe = enrichRecipeWithPantry(
        recipe,
        matches
    );

    const [recommendation] =
        await recipeRecommendationService.rankRecipes({
            recipes: [enrichedRecipe],
            filter: 'ALL'
        });

    const result = {
        ...enrichedRecipe,

        durationMinutes:
            recommendation.durationMinutes,

        difficulty:
            recommendation.difficulty,

        metadata:
            recommendation.metadata,

        isQuickMeal:
            recommendation.isQuickMeal,

        ingredientAvailability:
            recommendation.ingredientAvailability,

        recommendation:
            recommendation.recommendation
    };

    res.set('Cache-Control', 'no-store');

    return res.status(200).json({
        success: true,
        message: 'Recipe retrieved successfully',
        data: {
            recipe: result
        }
    });
};


const getRecipesByIngredient = async (req, res) => {
    const recipes =
        await mealDbService.filterMealsByIngredient(
            req.validated.params.ingredientName
        );

    return res.status(200).json({
        success: true,
        message: 'Recipes retrieved successfully',
        data: {
            recipes
        }
    });
};

const getRecipeCategories = async (req, res) => {
    const categories = await mealDbService.getCategories();

    return res.status(200).json({
        success: true,
        message: 'Recipe categories retrieved successfully',
        data: {
            categories
        }
    });
};

const getRecipeAreas = async (req, res) => {
    const areas = await mealDbService.getAreas();

    return res.status(200).json({
        success: true,
        message: 'Recipe areas retrieved successfully',
        data: {
            areas
        }
    });
};

const getRecipeIngredients = async (req, res) => {
    const ingredients = await mealDbService.getIngredients();

    return res.status(200).json({
        success: true,
        message: 'Recipe ingredients retrieved successfully',
        data: {
            ingredients
        }
    });
};

const discoverRecipes = async (req, res) => {
    const { query, filter } = req.validated.query;

    const result =
        await recipeDiscoveryService.discoverRecipes({
            userId: req.auth.userId,
            workspaceId: req.workspace.id,
            query,
            filter
        });

    res.set('Cache-Control', 'no-store');

    return res.status(200).json({
        success: true,
        message: 'Recipes discovered successfully',
        data: result
    });
};

const getRecipePreview = async (req, res) => {
    const preview =
        await recipePreviewService.getRecipePreview(
            req.validated.params.recipeId
        );

    res.set('Cache-Control', 'no-store');

    return res.status(200).json({
        success: true,
        message: 'Recipe preview retrieved successfully',
        data: {
            preview
        }
    });
};

const addMissingIngredientsToShopping = async (
    req,
    res
) => {
    const result =
        await recipeShoppingService
            .addMissingIngredientsToShopping({
                userId: req.auth.userId,

                workspaceId: req.workspace.id,

                recipeId:
                    req.validated.params.recipeId
            });

    res.set('Cache-Control', 'no-store');

    return res.status(200).json({
        success: true,

        message:
            'Recipe shopping requirements processed successfully',

        data: result
    });
};


export default {
    discoverRecipes,
    searchRecipes,
    getRecipeById,
    getRecipePreview,
    addMissingIngredientsToShopping,
    getRecipesByIngredient,
    getRecipeCategories,
    getRecipeAreas,
    getRecipeIngredients
};

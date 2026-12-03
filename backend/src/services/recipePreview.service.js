
import mealDbService from './mealDb.service.js';

const buildPreviewSteps = (steps) => {
    if (!Array.isArray(steps)) {
        return [];
    }

    return steps.map((step, index) => {
        const title = String(
            step.title ?? ''
        ).trim();

        const instruction = String(
            step.instruction ?? ''
        ).trim();

        return {
            stepNumber: index + 1,

            title: title || null,

            text: title || instruction
        };
    });
};

const buildPreviewIngredients = (ingredients) => {
    if (!Array.isArray(ingredients)) {
        return [];
    }

    return ingredients.map((ingredient) => ({
        name: ingredient.name,

        measure: ingredient.measure ?? null
    }));
};

const getRecipePreview = async (recipeId) => {
    const recipe =
        await mealDbService.getMealById(recipeId);
    const steps = buildPreviewSteps(
        recipe.steps
    );
    return {
        id: recipe.id,
        name: recipe.name,
        ingredients: buildPreviewIngredients(
            recipe.ingredients
        ),
        steps,
        totalSteps: steps.length
    };
};
export default {
    getRecipePreview
};

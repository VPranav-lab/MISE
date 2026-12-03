
import mealDbService from './mealDb.service.js';

import recipePantryMatchService
    from './recipePantryMatch.service.js';

import recipeRecommendationService
    from './recipeRecommendation.service.js';

const MAX_DISCOVERY_INGREDIENTS = 3;
const MAX_CANDIDATE_RECIPES = 12;
const LOOKUP_CONCURRENCY = 4;
const FALLBACK_LETTERS = ['a', 'b'];

const normalizeName = (value) => {
    return String(value ?? '')
        .normalize('NFKC')
        .trim()
        .replace(/\s+/g, ' ')
        .toLowerCase();
};

const uniqueRecipes = (recipes) => {
    const unique = new Map();

    for (const recipe of recipes) {
        if (!recipe?.id) {
            continue;
        }

        const id = String(recipe.id);

        if (!unique.has(id)) {
            unique.set(id, recipe);
        }
    }

    return [...unique.values()];
};

const mapInBatches = async (
    values,
    concurrency,
    operation
) => {
    const results = [];

    for (
        let index = 0;
        index < values.length;
        index += concurrency
    ) {
        const batch = values.slice(
            index,
            index + concurrency
        );

        const batchResults = await Promise.all(
            batch.map(operation)
        );

        results.push(...batchResults);
    }

    return results;
};

const selectProviderIngredients = (
    discoverySeeds,
    providerIngredients
) => {
    const providerLookup = new Map(
        providerIngredients.map((ingredient) => [
            normalizeName(ingredient),
            ingredient
        ])
    );

    const selected = new Set();

    for (const seed of discoverySeeds) {
        for (const name of seed.names) {
            const providerName =
                providerLookup.get(name);

            if (
                !providerName ||
                selected.has(providerName)
            ) {
                continue;
            }

            selected.add(providerName);
            break;
        }

        if (
            selected.size >=
            MAX_DISCOVERY_INGREDIENTS
        ) {
            break;
        }
    }

    return [...selected];
};

const collectCandidateIds = (resultLists) => {
    const ids = new Set();

    const maxLength = Math.max(
        0,
        ...resultLists.map((list) => list.length)
    );

    for (let index = 0; index < maxLength; index += 1) {
        for (const list of resultLists) {
            const recipe = list[index];

            if (recipe?.id) {
                ids.add(String(recipe.id));
            }

            if (ids.size >= MAX_CANDIDATE_RECIPES) {
                return [...ids];
            }
        }
    }

    return [...ids];
};

const discoverPantryCandidates = async (context) => {
    let candidates = [];

    if (context.discoverySeeds.length > 0) {
        const providerIngredients =
            await mealDbService.getIngredients();

        const selectedIngredients =
            selectProviderIngredients(
                context.discoverySeeds,
                providerIngredients
            );

        const resultLists = await Promise.all(
            selectedIngredients.map((ingredient) =>
                mealDbService.filterMealsByIngredient(
                    ingredient
                )
            )
        );

        const candidateIds =
            collectCandidateIds(resultLists);

        const meals = await mapInBatches(
            candidateIds,
            LOOKUP_CONCURRENCY,

            (id) =>
                mealDbService.getMealForMatchingById(id)
        );

        candidates = uniqueRecipes(
            meals.filter(Boolean)
        );
    }

    if (candidates.length < MAX_CANDIDATE_RECIPES) {
        for (const letter of FALLBACK_LETTERS) {
            const fallbackMeals =
                await mealDbService
                    .listMealsForMatchingByLetter(letter);

            candidates = uniqueRecipes([
                ...candidates,
                ...fallbackMeals
            ]);

            if (
                candidates.length >=
                MAX_CANDIDATE_RECIPES
            ) {
                break;
            }
        }
    }

    return candidates.slice(
        0,
        MAX_CANDIDATE_RECIPES
    );
};

const attachPantryMatches = (
    recipe,
    context
) => {
    const matches =
        recipePantryMatchService
            .matchRecipeIngredientsInContext({
                context,
                recipeIngredients: recipe.ingredients
            });

    return {
        ...recipe,

        ingredients: recipe.ingredients.map(
            (ingredient, index) => ({
                ...ingredient,
                pantry: matches[index]
            })
        )
    };
};

const discoverRecipes = async ({
    userId,
    workspaceId,
    query = '',
    filter = 'ALL'
}) => {
    const searchTerm = String(query ?? '').trim();

    let candidates;

    if (searchTerm) {
        const searchResults =
            await mealDbService.searchMealsForMatching(
                searchTerm
            );

        candidates = uniqueRecipes(searchResults)
            .slice(0, MAX_CANDIDATE_RECIPES);
    } else {
        const discoveryContext =
            await recipePantryMatchService
                .loadPantryContext({
                    userId,
                    workspaceId
                });

        candidates = await discoverPantryCandidates(
            discoveryContext
        );
    }

    const matchingContext =
        await recipePantryMatchService
            .loadPantryContext({
                userId,
                workspaceId
            });

    const enrichedRecipes = candidates.map(
        (recipe) =>
            attachPantryMatches(
                recipe,
                matchingContext
            )
    );

    const recipes =
        await recipeRecommendationService.rankRecipes({
            recipes: enrichedRecipes,
            filter
        });

    return {
        query: searchTerm || null,
        filter,
        candidateCount: candidates.length,
        returnedCount: recipes.length,
        recipes
    };
};

export default {
    discoverRecipes
};

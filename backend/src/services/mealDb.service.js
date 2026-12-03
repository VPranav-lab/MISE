
import { redisClient } from '../config/redis.js';
import {
    THEMEALDB_API_KEY,
    THEMEALDB_BASE_URL,
    THEMEALDB_CACHE_TTL_SECONDS,
    THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS,
    THEMEALDB_TIMEOUT_MS
} from '../config/recipe.config.js';
import AppError from '../utils/AppError.js';
import {
    normalizeInstructionText
} from '../utils/recipeInstructions.utils.js';

import recipeInstructionService from './recipeInstruction.service.js';

const cleanText = (value) => {
    const text = String(value ?? '').trim();

    return text.length > 0 ? text : null;
};

const safeHttpsUrl = (value) => {
    const text = cleanText(value);

    if (!text) {
        return null;
    }

    try {
        const url = new URL(text);

        return url.protocol === 'https:'
            ? url.toString()
            : null;
    } catch {
        return null;
    }
};

const readCache = async (key) => {
    if (!redisClient?.isReady) {
        return null;
    }

    try {
        const cached = await redisClient.get(key);

        return cached ? JSON.parse(cached) : null;
    } catch {
        return null;
    }
};

const writeCache = async (key, value, ttl) => {
    if (!redisClient?.isReady) {
        return;
    }

    try {
        await redisClient.set(
            key,
            JSON.stringify(value),
            { EX: ttl }
        );
    } catch {
        return;
    }
};

const request = async (endpoint, parameters = {}) => {
    if (!THEMEALDB_API_KEY) {
        throw new AppError(
            'TheMealDB API key is not configured',
            500,
            'RECIPE_PROVIDER_NOT_CONFIGURED'
        );
    }

    const query = new URLSearchParams();

    for (const [key, value] of Object.entries(parameters)) {
        query.set(key, String(value));
    }

    const cacheKey = [
        'mise:themealdb:v1',
        endpoint,
        query.toString()
    ].join(':');

    const cached = await readCache(cacheKey);

    if (cached !== null) {
        return cached;
    }

    const url = new URL(
        `${encodeURIComponent(THEMEALDB_API_KEY)}/${endpoint}`,
        `${THEMEALDB_BASE_URL}/`
    );

    for (const [key, value] of query.entries()) {
        url.searchParams.set(key, value);
    }

    let response;

    try {
        response = await fetch(url, {
            method: 'GET',
            headers: {
                Accept: 'application/json',
                'User-Agent': 'MISE-Backend/1.0'
            },
            signal: AbortSignal.timeout(THEMEALDB_TIMEOUT_MS)
        });
    } catch (error) {
        const timedOut = error.name === 'TimeoutError';

        throw new AppError(
            timedOut
                ? 'TheMealDB request timed out'
                : 'TheMealDB is currently unavailable',
            timedOut ? 504 : 503,
            timedOut
                ? 'RECIPE_PROVIDER_TIMEOUT'
                : 'RECIPE_PROVIDER_UNAVAILABLE'
        );
    }

    if (response.status === 429) {
        throw new AppError(
            'TheMealDB request limit was reached',
            503,
            'RECIPE_PROVIDER_RATE_LIMITED',
            {
                retryAfter: response.headers.get('retry-after')
            }
        );
    }

    if (response.status >= 500) {
        throw new AppError(
            'TheMealDB is temporarily unavailable',
            503,
            'RECIPE_PROVIDER_UNAVAILABLE'
        );
    }

    if (!response.ok) {
        throw new AppError(
            'TheMealDB returned an unexpected response',
            502,
            'RECIPE_PROVIDER_FAILED'
        );
    }

    let payload;

    try {
        payload = await response.json();
    } catch {
        throw new AppError(
            'Invalid response received from TheMealDB',
            502,
            'INVALID_RECIPE_PROVIDER_RESPONSE'
        );
    }

    if (!payload || typeof payload !== 'object') {
        throw new AppError(
            'Invalid response received from TheMealDB',
            502,
            'INVALID_RECIPE_PROVIDER_RESPONSE'
        );
    }

    const noMeals =
        payload.meals === null ||
        (
            Array.isArray(payload.meals) &&
            payload.meals.length === 0
        );

    await writeCache(
        cacheKey,
        payload,
        noMeals
            ? THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS
            : THEMEALDB_CACHE_TTL_SECONDS
    );

    return payload;
};


const normalizeMeal = async (meal) => {
    if (!meal) {
        return null;
    }

    const ingredients = [];

    for (let index = 1; index <= 20; index += 1) {
        const name = cleanText(
            meal[`strIngredient${index}`]
        );

        if (!name) {
            continue;
        }

        ingredients.push({
            name,
            measure: cleanText(
                meal[`strMeasure${index}`]
            )
        });
    }

    const tags = cleanText(meal.strTags);

    const instructions = normalizeInstructionText(
        meal.strInstructions
    );

    const steps = await recipeInstructionService.processRecipeInstructions({
        recipeId: cleanText(meal.idMeal),
        recipeName: cleanText(meal.strMeal),
        instructions,
        ingredients
    });

    return {
        id: cleanText(meal.idMeal),
        name: cleanText(meal.strMeal),
        imageUrl: safeHttpsUrl(meal.strMealThumb),
        category: cleanText(meal.strCategory),
        area: cleanText(meal.strArea),
        instructions,
        steps,
        totalSteps: steps.length,
        ingredients,
        tags: tags
            ? tags.split(',').map((tag) => tag.trim()).filter(Boolean)
            : [],
        sourceUrl: safeHttpsUrl(meal.strSource),
        youtubeUrl: safeHttpsUrl(meal.strYoutube)
    };
};


const normalizeMealSummary = (meal) => {
    if (!meal) {
        return null;
    }

    return {
        id: cleanText(meal.idMeal),
        name: cleanText(meal.strMeal),
        imageUrl: safeHttpsUrl(meal.strMealThumb)
    };
};

const searchMealsByName = async (searchTerm) => {
    const query = String(searchTerm ?? '').trim();

    if (!query || query.length > 100) {
        throw new AppError(
            'Recipe search must contain between 1 and 100 characters',
            400,
            'INVALID_RECIPE_SEARCH'
        );
    }

    const payload = await request('search.php', {
        s: query
    });

    return (payload.meals ?? [])
    .map(normalizeMealSummary)
    .filter(Boolean);
};

const getMealById = async (mealId) => {
    const id = String(mealId ?? '').trim();

    if (!/^\d{1,32}$/.test(id)) {
        throw new AppError(
            'Recipe ID is invalid',
            400,
            'INVALID_RECIPE_ID'
        );
    }

    const payload = await request('lookup.php', {
        i: id
    });

    const meal = payload.meals?.[0];

    if (!meal) {
        throw new AppError(
            'Recipe was not found',
            404,
            'RECIPE_NOT_FOUND'
        );
    }

    return normalizeMeal(meal);
};

const filterMealsByIngredient = async (ingredientName) => {
    const ingredient = String(ingredientName ?? '')
        .trim()
        .toLowerCase()
        .replace(/\s+/g, '_');

    if (!ingredient || ingredient.length > 100) {
        throw new AppError(
            'Ingredient name is invalid',
            400,
            'INVALID_RECIPE_INGREDIENT'
        );
    }

    const payload = await request('filter.php', {
        i: ingredient
    });

    return (payload.meals ?? [])
        .map(normalizeMealSummary)
        .filter(Boolean);
};

const getCategories = async () => {
    const payload = await request('categories.php');

    return (payload.categories ?? [])
        .map((category) => ({
            id: cleanText(category.idCategory),
            name: cleanText(category.strCategory),
            imageUrl: safeHttpsUrl(category.strCategoryThumb),
            description: cleanText(category.strCategoryDescription)
        }))
        .filter((category) => category.name);
};

const getAreas = async () => {
    const payload = await request('list.php', {
        a: 'list'
    });

    return (payload.meals ?? [])
        .map((area) => cleanText(area.strArea))
        .filter(Boolean);
};

const getIngredients = async () => {
    const payload = await request('list.php', {
        i: 'list'
    });

    return (payload.meals ?? [])
        .map((ingredient) => cleanText(ingredient.strIngredient))
        .filter(Boolean);
};


const normalizeMealForMatching = (meal) => {
    if (!meal) {
        return null;
    }

    const summary = normalizeMealSummary(meal);

    if (!summary?.id || !summary?.name) {
        return null;
    }

    const ingredients = [];

    for (let index = 1; index <= 20; index += 1) {
        const name = cleanText(
            meal[`strIngredient${index}`]
        );

        if (!name) {
            continue;
        }

        ingredients.push({
            name,
            measure: cleanText(
                meal[`strMeasure${index}`]
            )
        });
    }

    return {
        ...summary,
        category: cleanText(meal.strCategory),
        area: cleanText(meal.strArea),
        instructions: normalizeInstructionText(
            meal.strInstructions
        ),
        ingredients
    };
};


const normalizeMatchingPayload = (payload) => {
    if (payload?.meals === null) {
        return [];
    }

    if (!Array.isArray(payload?.meals)) {
        throw new AppError(
            'Invalid recipe provider response',
            502,
            'INVALID_RECIPE_PROVIDER_RESPONSE'
        );
    }

    return payload.meals
        .map(normalizeMealForMatching)
        .filter(Boolean);
};

const searchMealsForMatching = async (searchTerm) => {
    const query = String(searchTerm ?? '').trim();

    if (!query || query.length > 100) {
        throw new AppError(
            'Recipe search must contain between 1 and 100 characters',
            400,
            'INVALID_RECIPE_SEARCH'
        );
    }

    const payload = await request('search.php', {
        s: query
    });

    return normalizeMatchingPayload(payload);
};

const getMealForMatchingById = async (mealId) => {
    const id = String(mealId ?? '').trim();

    if (!/^\d{1,32}$/.test(id)) {
        throw new AppError(
            'Recipe ID is invalid',
            400,
            'INVALID_RECIPE_ID'
        );
    }

    const payload = await request('lookup.php', {
        i: id
    });

    return normalizeMatchingPayload(payload)[0] ?? null;
};

const listMealsForMatchingByLetter = async (letter) => {
    const value = String(letter ?? '')
        .trim()
        .toLowerCase();

    if (!/^[a-z]$/.test(value)) {
        throw new AppError(
            'Invalid recipe search letter',
            400,
            'INVALID_RECIPE_SEARCH'
        );
    }

    const payload = await request('search.php', {
        f: value
    });

    return normalizeMatchingPayload(payload);
};

export default {
    searchMealsByName,
    getMealById,
    filterMealsByIngredient,
    getCategories,
    getAreas,
    getIngredients,
    searchMealsForMatching,
    getMealForMatchingById,
    listMealsForMatchingByLetter
};

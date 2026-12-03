
import recipeMetadataRepository
    from '../repositories/recipeMetadata.repository.js';

import AppError from '../utils/AppError.js';

const QUICK_MEAL_MAX_MINUTES = 30;

const VALID_FILTERS = [
    'ALL',
    'IN_MY_PANTRY',
    'QUICK_MEALS'
];

const MATCH_WEIGHTS = {
    AVAILABLE: 1,
    PARTIALLY_AVAILABLE: 0.5,
    MISSING: 0,
    QUANTITY_UNVERIFIED: 0,
    UNMATCHED_INGREDIENT: 0
};

const getRecipeIngredientStats = (recipe) => {
    const ingredients = Array.isArray(recipe.ingredients)
        ? recipe.ingredients
        : [];

    const stats = {
        total: ingredients.length,
        presentCount: 0,
        availableCount: 0,
        partiallyAvailableCount: 0,
        missingCount: 0,
        quantityUnverifiedCount: 0,
        unmatchedCount: 0,
        expiringSoonCount: 0
    };

    let coverageWeight = 0;

    for (const ingredient of ingredients) {
        const match = ingredient.pantry;

        const status = match?.status ??
            'UNMATCHED_INGREDIENT';
        if (
            match?.stockPresence === 'PRESENT'
        ) {
            stats.presentCount += 1;
        }
        switch (status) {
            case 'AVAILABLE':
                stats.availableCount += 1;
                break;

            case 'PARTIALLY_AVAILABLE':
                stats.partiallyAvailableCount += 1;
                break;

            case 'MISSING':
                stats.missingCount += 1;
                break;

            case 'QUANTITY_UNVERIFIED':
                stats.quantityUnverifiedCount += 1;
                break;

            default:
                stats.unmatchedCount += 1;
                break;
        }

        coverageWeight += MATCH_WEIGHTS[status] ?? 0;

        const expiringQuantity = Number(
            match?.expiry?.expiringSoonQuantity ?? 0
        );

        if (
            match?.expiry?.expiringSoon === true &&
            expiringQuantity > 0 &&
            [
                'AVAILABLE',
                'PARTIALLY_AVAILABLE'
            ].includes(status)
        ) {
            stats.expiringSoonCount += 1;
        }
    }

    const coveragePercent = stats.total > 0
        ? Math.round(
            (coverageWeight / stats.total) * 100
        )
        : 0;

    return {
        ...stats,
        coveragePercent,
        needsShoppingCount:
            stats.missingCount +
            stats.partiallyAvailableCount,
        allAvailable:
            stats.total > 0 &&
            stats.availableCount === stats.total
    };
};

const calculateRecommendationScore = (stats) => {
    if (stats.total === 0) {
        return 0;
    }

    const coverageScore =
        (stats.coveragePercent / 100) * 80;

    const expiryBonus = Math.min(
        20,
        (stats.expiringSoonCount / stats.total) * 20
    );

    return Math.min(
        100,
        Math.round(coverageScore + expiryBonus)
    );
};

const getRecipeMetadata = (metadata) => {
    const verified = Boolean(metadata?.verifiedAt);

    const source = String(
        metadata?.metadataSource ?? ''
    );

    const estimateMatch = source.match(
        /^GROQ_ESTIMATE_(LOW|MEDIUM|HIGH)$/u
    );

    const estimated = Boolean(estimateMatch);

    const confidence = estimateMatch?.[1] ?? null;

    const usable = verified || estimated;

    const duration = Number(
        metadata?.durationMinutes
    );

    const validDuration =
        Number.isSafeInteger(duration) &&
        duration > 0;

    return {
        verified,
        estimated,
        confidence,

        durationMinutes:
            usable && validDuration
                ? duration
                : null,

        difficulty:
            usable
                ? metadata?.difficulty ?? null
                : null,

        metadataSource: source || null,

        verifiedAt:
            verified
                ? metadata.verifiedAt
                : null,

        status: verified
            ? 'VERIFIED'
            : estimated
                ? 'ESTIMATED'
                : 'UNAVAILABLE'
    };
};

const buildRecommendationReasons = (
    stats,
    metadata
) => {
    const reasons = [];

    if (stats.total === 0) {
        reasons.push(
            'Ingredient availability could not be assessed.'
        );

        return reasons;
    }

    if (stats.allAvailable) {
        reasons.push(
            'You have all the ingredients in your Pantry.'
        );
    } else {
        if (stats.presentCount > 0) {
            reasons.push(
                `You already have stock for ${stats.presentCount} of ${stats.total} ingredients.`
            );
        } else {
            reasons.push(
                'No matching ingredients are currently available in your Pantry.'
            );
        }

        if (stats.needsShoppingCount > 0) {
            reasons.push(
                `${stats.needsShoppingCount} ingredients need to be added or topped up.`
            );
        }

        if (stats.unmatchedCount > 0) {
            reasons.push(
                `${stats.unmatchedCount} ingredient requirements need further review.`
            );
        }

        if (stats.quantityUnverifiedCount > 0) {
            reasons.push(
                `Stock quantities for ${stats.quantityUnverifiedCount} ingredients could not be verified.`
            );
        }
    }

    if (stats.expiringSoonCount > 0) {
        reasons.push(
            `Uses ${stats.expiringSoonCount} ingredient(s) that are expiring soon.`
        );
    }

    if (metadata.durationMinutes !== null) {
        reasons.push(
            metadata.estimated
                ? `Estimated total time: about ${metadata.durationMinutes} minutes.`
                : `Verified total time: ${metadata.durationMinutes} minutes.`
        );
    }

    return reasons;
};

const buildRecipeRecommendation = (
    recipe,
    metadataRecord
) => {
    const stats = getRecipeIngredientStats(recipe);

    const metadata = getRecipeMetadata(
        metadataRecord
    );

    const eligibleEstimate =
        !metadata.estimated ||
        metadata.confidence === 'MEDIUM' ||
        metadata.confidence === 'HIGH';

    const isQuickMeal =
        metadata.durationMinutes !== null &&
        metadata.durationMinutes <= QUICK_MEAL_MAX_MINUTES &&
        eligibleEstimate;

    const score = calculateRecommendationScore(stats);

    const reasons = buildRecommendationReasons(
        stats,
        metadata
    );

    return {
        recipe: {
            id: recipe.id,
            name: recipe.name,
            imageUrl: recipe.imageUrl,
            category: recipe.category,
            area: recipe.area,

            durationMinutes: metadata.durationMinutes,
            difficulty: metadata.difficulty,

            metadata: {
                status: metadata.status,
                verified: metadata.verified,
                estimated: metadata.estimated,
                confidence: metadata.confidence,
                source: metadata.metadataSource,
                verifiedAt: metadata.verifiedAt
            },

            isQuickMeal,

            ingredientAvailability: {
                total: stats.total,
                present: stats.presentCount,
                available: stats.availableCount,
                partiallyAvailable: stats.partiallyAvailableCount,
                missing: stats.missingCount,
                quantityUnverified: stats.quantityUnverifiedCount,
                unmatched: stats.unmatchedCount,
                expiringSoon: stats.expiringSoonCount,
                coveragePercent: stats.coveragePercent,
                needsShoppingCount:stats.needsShoppingCount
            },
            recommendation: {
                reasons,
                whySuggested:
                    reasons.slice(0, 2).join(' ')
            }
        },

        score
    };
};

const rankRecipes = async ({
    recipes,
    filter = 'ALL'
}) => {
    if (!Array.isArray(recipes)) {
        throw new AppError(
            'Recipes must be provided as an array',
            400,
            'INVALID_RECIPE_LIST'
        );
    }

    const normalizedFilter = String(filter)
        .trim()
        .toUpperCase();

    if (!VALID_FILTERS.includes(normalizedFilter)) {
        throw new AppError(
            'Invalid recipe filter',
            400,
            'INVALID_RECIPE_FILTER'
        );
    }

    if (recipes.length === 0) {
        return [];
    }

    const recipeIds = recipes
        .map((recipe) => recipe.id)
        .filter(Boolean);

    const metadataRecords =
        await recipeMetadataRepository.findByRecipeIds(
            recipeIds
        );

    const metadataMap = new Map(
        metadataRecords.map((record) => [
            String(record.recipeId),
            record
        ])
    );

    const rankedRecipes = recipes.map((recipe) => {
        const metadata = metadataMap.get(
            String(recipe.id)
        );

        return buildRecipeRecommendation(
            recipe,
            metadata
        );
    });

    let filteredRecipes = rankedRecipes;

    if (normalizedFilter === 'IN_MY_PANTRY') {
        filteredRecipes = rankedRecipes.filter(
            ({ recipe }) =>
                recipe.ingredientAvailability.total > 0 &&
                recipe.ingredientAvailability.available ===
                    recipe.ingredientAvailability.total
        );
    }

    if (normalizedFilter === 'QUICK_MEALS') {
        filteredRecipes = rankedRecipes.filter(
            ({ recipe }) => recipe.isQuickMeal
        );
    }

    filteredRecipes.sort((a, b) => {
        if (b.score !== a.score) {
            return b.score - a.score;
        }

        const durationA =
            a.recipe.durationMinutes ?? Infinity;

        const durationB =
            b.recipe.durationMinutes ?? Infinity;

        if (durationA !== durationB) {
            return durationA - durationB;
        }

        return String(a.recipe.name ?? '').localeCompare(
            String(b.recipe.name ?? '')
        );
    });

    return filteredRecipes.map(({ recipe }) => recipe);
};

export default {
    rankRecipes
};

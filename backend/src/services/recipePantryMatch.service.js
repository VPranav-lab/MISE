
import ingredientRepository from '../repositories/ingredient.repository.js';
import pantryItemRepository from '../repositories/pantryItem.repository.js';
import workspaceAccessService from './workspaceAccess.service.js';
import {
    allocateSharedRecipeStock
} from '../utils/recipeStockAllocation.utils.js';
import {
    parseRecipeIngredientMeasure
} from '../utils/recipeIngredientMeasure.utils.js';
import {
    normalizeRecipeIngredientName as normalizeName,
    getEquivalentIngredientNames,
    extendIngredientLookup,
    getUncataloguedIngredientKey
} from '../utils/recipeIngredientIdentity.utils.js';
import {
    toScaledQuantity
} from '../utils/quantity.utils.js';

import {
    getExpiryStatus
} from '../utils/expiryDate.utils.js';


const QUANTITY_SCALE = 1000n;

const formatScaledQuantity = (scaled) => {
    const whole = scaled / QUANTITY_SCALE;

    const fraction = String(
        scaled % QUANTITY_SCALE
    ).padStart(3, '0');

    return `${whole}.${fraction}`;
};


const buildIngredientLookup = (ingredients) => {
    const lookup = new Map();

    for (const ingredient of ingredients) {
        const key = normalizeName(
            ingredient.canonicalName
        );

        if (key) {
            lookup.set(key, {
                ingredient,
                matchMethod: 'CANONICAL_NAME'
            });
        }
    }

    for (const ingredient of ingredients) {
        for (const alias of ingredient.aliases ?? []) {
            const key = normalizeName(
                alias.aliasName
            );

            if (key && !lookup.has(key)) {
                lookup.set(key, {
                    ingredient,
                    matchMethod: 'ALIAS'
                });
            }
        }
    }

    return extendIngredientLookup(lookup);
};


const getItemStockSummary = (
    item,
    timezone,
    now
) => {
    let totalStock = 0n;
    let usableStock = 0n;
    let expiringSoonStock = 0n;
    let expiredStock = 0n;

    let earliestExpiryDate = null;

    for (const batch of item.batches ?? []) {
        const quantity = toScaledQuantity(
            batch.quantity
        );

        if (quantity <= 0n) {
            continue;
        }

        totalStock += quantity;

        const expiryStatus = getExpiryStatus(
            batch.expiryDate,
            timezone,
            now
        );

        if (expiryStatus === 'EXPIRED') {
            expiredStock += quantity;
            continue;
        }

        usableStock += quantity;

        if (
            expiryStatus === 'EXPIRES_TODAY' ||
            expiryStatus === 'EXPIRING_SOON'
        ) {
            expiringSoonStock += quantity;
        }

        if (
            batch.expiryDate &&
            (
                earliestExpiryDate === null ||
                batch.expiryDate < earliestExpiryDate
            )
        ) {
            earliestExpiryDate = batch.expiryDate;
        }
    }

    return {
        totalStock,
        usableStock,
        expiringSoonStock,
        expiredStock,
        earliestExpiryDate
    };
};

const getComparableStock = (
    item,
    stock,
    targetUnit
) => {
    if (item.unit === targetUnit) {
        return stock;
    }

    if (
        item.unit === 'PACKS' &&
        item.packageUnit === targetUnit &&
        item.packageQuantity != null
    ) {
        try {
            const packageQuantity = toScaledQuantity(
                item.packageQuantity
            );

            return (
                stock * packageQuantity
            ) / QUANTITY_SCALE;
        } catch {
            return null;
        }
    }

    return null;
};

const buildPantryIndexes = (
    pantryItems,
    ingredientLookup
) => {
    const byIngredientId = new Map();
    const byExactName = new Map();

    for (const item of pantryItems) {
        let ingredientId = item.ingredientId == null
            ? null
            : String(item.ingredientId);

        if (ingredientId === null) {
            const mapped = ingredientLookup.get(
                normalizeName(item.name)
            );

            if (mapped) {
                ingredientId = String(
                    mapped.ingredient.id
                );
            }
        }

        if (ingredientId !== null) {
            if (!byIngredientId.has(ingredientId)) {
                byIngredientId.set(ingredientId, []);
            }

            byIngredientId.get(ingredientId).push(item);
        } else {
            const key = getUncataloguedIngredientKey(
                item.name,
                ingredientLookup
            );

            if (!byExactName.has(key)) {
                byExactName.set(key, []);
            }

            byExactName.get(key).push(item);
        }
    }

    return {
        byIngredientId,
        byExactName
    };
};

const matchOneRecipeIngredient = (
    recipeIngredient,
    ingredientLookup,
    pantryIndexes,
    timezone,
    now
) => {
    const name = String(
        recipeIngredient?.name ?? ''
    ).trim();

    const measure = recipeIngredient?.measure ?? null;

    const normalizedName = normalizeName(name);

    const ingredientMatch = ingredientLookup.get(
        normalizedName
    );

    let pantryCandidates = [];

    let matchMethod =
        ingredientMatch?.matchMethod ?? null;

    if (ingredientMatch) {
        const ingredientId = String(
            ingredientMatch.ingredient.id
        );

        pantryCandidates =
            pantryIndexes.byIngredientId.get(
                ingredientId
            ) ?? [];
    } else {
        const pantryKey = getUncataloguedIngredientKey(
            normalizedName,
            ingredientLookup
        );

        pantryCandidates =
            pantryIndexes.byExactName.get(
                pantryKey
            ) ?? [];

        if (pantryCandidates.length > 0) {
            const hasExactMatch = pantryCandidates.some(
                (item) =>
                    normalizeName(item.name) === normalizedName
            );

            matchMethod = hasExactMatch
                ? 'EXACT_PANTRY_NAME'
                : 'CONTROLLED_SYNONYM';
        }
    }

    const required = parseRecipeIngredientMeasure({
        name,
        canonicalName:
            ingredientMatch?.ingredient?.canonicalName ?? null,
        measure
    });

    const requiredScaled = required.comparable
        ? toScaledQuantity(required.quantity)
        : null;

    let availableScaled = 0n;
    let expiringSoonScaled = 0n;

    let hasUnquantifiableStock = false;
    let hasExpiringSoonStock = false;
    let hasExpiredStock = false;

    let totalUsableStock = 0n;
    let totalExpiredStock = 0n;

    let earliestExpiryDate = null;

    const matchedPantryItems = pantryCandidates.map(
        (item) => {
            const stock = getItemStockSummary(
                item,
                timezone,
                now
            );

            totalUsableStock += stock.usableStock;
            totalExpiredStock += stock.expiredStock;

            if (stock.expiredStock > 0n) {
                hasExpiredStock = true;
            }

            if (stock.expiringSoonStock > 0n) {
                hasExpiringSoonStock = true;
            }

            if (
                stock.earliestExpiryDate &&
                (
                    earliestExpiryDate === null ||
                    stock.earliestExpiryDate < earliestExpiryDate
                )
            ) {
                earliestExpiryDate =
                    stock.earliestExpiryDate;
            }

            const comparableStock = required.comparable
                ? getComparableStock(
                    item,
                    stock.usableStock,
                    required.unit
                )
                : null;

            const comparableExpiringStock =
                required.comparable
                    ? getComparableStock(
                        item,
                        stock.expiringSoonStock,
                        required.unit
                    )
                    : null;

            if (stock.usableStock > 0n) {
                if (comparableStock === null) {
                    hasUnquantifiableStock = true;
                } else {
                    availableScaled += comparableStock;
                }
            }

            if (comparableExpiringStock !== null) {
                expiringSoonScaled +=
                    comparableExpiringStock;
            }

            return {
                id: String(item.id),
                name: item.name,
                unit: item.unit,

                totalQuantity: formatScaledQuantity(
                    stock.totalStock
                ),

                usableQuantity: formatScaledQuantity(
                    stock.usableStock
                ),

                expiredQuantity: formatScaledQuantity(
                    stock.expiredStock
                ),

                comparable:
                    comparableStock !== null,

                quantityInRecipeUnit:
                    comparableStock === null
                        ? null
                        : formatScaledQuantity(
                            comparableStock
                        ),

                expiringSoonQuantityInRecipeUnit:
                    comparableExpiringStock === null
                        ? null
                        : formatScaledQuantity(
                            comparableExpiringStock
                        ),

                expiry: {
                    expiringSoon:
                        stock.expiringSoonStock > 0n,

                    earliestExpiryDate:
                        stock.earliestExpiryDate,

                    expiringSoonQuantity:
                        formatScaledQuantity(
                            stock.expiringSoonStock
                        )
                }
            };
        }
    );

    const hasMatchingIngredient =
        Boolean(ingredientMatch) ||
        pantryCandidates.length > 0;

    const expiredOnly =
        totalUsableStock === 0n &&
        totalExpiredStock > 0n;

    let status;
    let missingScaled = null;

    if (!hasMatchingIngredient) {
        status = 'UNMATCHED_INGREDIENT';
    } else if (!required.comparable) {
        status = totalUsableStock > 0n
            ? 'QUANTITY_UNVERIFIED'
            : 'MISSING';
    } else if (availableScaled >= requiredScaled) {
        status = 'AVAILABLE';
    } else if (hasUnquantifiableStock) {
        status = 'QUANTITY_UNVERIFIED';
    } else if (availableScaled > 0n) {
        status = 'PARTIALLY_AVAILABLE';
        missingScaled =
            requiredScaled - availableScaled;
    } else {
        status = 'MISSING';
        missingScaled = requiredScaled;
    }

    
    return {
        name,
        measure,

        identityKey: ingredientMatch
            ? `id:${String(ingredientMatch.ingredient.id)}`
            : getUncataloguedIngredientKey(
                normalizedName,
                ingredientLookup
            ),

        stockPresence: totalUsableStock > 0n
            ? 'PRESENT'
            : hasMatchingIngredient
                ? 'NO_USABLE_MATCH'
                : 'UNMATCHED',

        ingredient: ingredientMatch
            ? {
                id: String(ingredientMatch.ingredient.id),
                canonicalName:
                    ingredientMatch.ingredient.canonicalName
            }
            : null,

        matchMethod,
        status,

        required: {
            comparable: required.comparable,
            quantity: required.quantity,
            unit: required.unit,
            conversion: required.conversion ?? null,
            sizeDescriptor: required.sizeDescriptor ?? null,
            reason: required.reason
        },

        available: required.comparable
            ? {
                quantity: formatScaledQuantity(
                    availableScaled
                ),
                unit: required.unit
            }
            : null,

        missing: missingScaled === null
            ? null
            : {
                quantity: formatScaledQuantity(
                    missingScaled
                ),
                unit: required.unit
            },

        expiry: {
            expiringSoon: hasExpiringSoonStock,

            expiringSoonQuantity: required.comparable
                ? formatScaledQuantity(expiringSoonScaled)
                : null,

            expiredStockPresent: hasExpiredStock,
            expiredOnly,
            earliestExpiryDate
        },

        pantryItems: matchedPantryItems
    };
};


const buildDiscoverySeeds = ({
    pantryItems,
    ingredients,
    ingredientLookup,
    timezone,
    now
}) => {
    const ingredientsById = new Map(
        ingredients.map((ingredient) => [
            String(ingredient.id),
            ingredient
        ])
    );

    const candidates = [];

    for (const item of pantryItems) {
        const stock = getItemStockSummary(
            item,
            timezone,
            now
        );

        if (stock.usableStock <= 0n) {
            continue;
        }

        const mappedIngredient =
            item.ingredientId != null
                ? ingredientsById.get(
                    String(item.ingredientId)
                )
                : ingredientLookup.get(
                    normalizeName(item.name)
                )?.ingredient;

        const names = [
            mappedIngredient?.canonicalName,
            ...(mappedIngredient?.aliases ?? [])
                .map((alias) => alias.aliasName),
            item.name
        ];

        
const expectedIngredientId =
    mappedIngredient?.id != null
        ? String(mappedIngredient.id)
        : null;

const normalizedNames = [
    ...new Set(
        names
            .map(normalizeName)
            .filter(Boolean)
            .flatMap((name) =>
                getEquivalentIngredientNames(name)
                    .filter((candidate) => {
                        const candidateId =
                            ingredientLookup.get(candidate)
                                ?.ingredient?.id;

                        if (expectedIngredientId !== null) {
                            return (
                                candidateId != null &&
                                String(candidateId) ===
                                    expectedIngredientId
                            );
                        }

                        return (
                            candidateId == null &&
                            getUncataloguedIngredientKey(
                                candidate,
                                ingredientLookup
                            ) ===
                            getUncataloguedIngredientKey(
                                name,
                                ingredientLookup
                            )
                        );
                    })
            )
    )
];


        if (normalizedNames.length === 0) {
            continue;
        }

        candidates.push({
            names: normalizedNames,

            expiringSoon:
                stock.expiringSoonStock > 0n,

            earliestExpiryDate:
                stock.earliestExpiryDate
        });
    }

    candidates.sort((a, b) => {
        if (a.expiringSoon !== b.expiringSoon) {
            return Number(b.expiringSoon) -
                Number(a.expiringSoon);
        }

        const dateA =
            a.earliestExpiryDate ?? '9999-12-31';

        const dateB =
            b.earliestExpiryDate ?? '9999-12-31';

        return dateA.localeCompare(dateB);
    });

    return candidates;
};


const buildPantryContext = async ({
    workspace,
    transaction
}) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    const now = new Date();
    const timezone = workspace.timezone || 'UTC';

    const ingredients =
        await ingredientRepository.findAllWithAliases(
            transaction
        );

    const pantryItems =
        await pantryItemRepository.findAllByWorkspaceId(
            workspace.id,
            transaction
        );

    const ingredientLookup =
        buildIngredientLookup(ingredients);

    const pantryIndexes = buildPantryIndexes(
        pantryItems,
        ingredientLookup
    );

    const discoverySeeds = buildDiscoverySeeds({
        pantryItems,
        ingredients,
        ingredientLookup,
        timezone,
        now
    });

    return {
        ingredientLookup,
        pantryIndexes,
        discoverySeeds,
        timezone,
        now
    };
};

const loadPantryContext = async ({
    userId,
    workspaceId
}) => {
    return workspaceAccessService.withWorkspaceAccess(
        userId,
        String(workspaceId ?? ''),
        buildPantryContext
    );
};



const matchRecipeIngredientsInContext = ({
    context,
    recipeIngredients
}) => {
    if (!Array.isArray(recipeIngredients)) {
        return [];
    }

    const matches = recipeIngredients.map(
        (recipeIngredient) =>
            matchOneRecipeIngredient(
                recipeIngredient,
                context.ingredientLookup,
                context.pantryIndexes,
                context.timezone,
                context.now
            )
    );

    return allocateSharedRecipeStock(matches);
};


const matchRecipeIngredients = async ({
    userId,
    workspaceId,
    recipeIngredients
}) => {
    const context = await loadPantryContext({
        userId,
        workspaceId
    });

    return matchRecipeIngredientsInContext({
        context,
        recipeIngredients
    });
};

export default {
    buildPantryContext,
    loadPantryContext,
    matchRecipeIngredientsInContext,
    matchRecipeIngredients
};

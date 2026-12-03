
import AppError from '../utils/AppError.js';

import mealDbService from './mealDb.service.js';

import recipePantryMatchService    from './recipePantryMatch.service.js';
import workspaceAccessService    from './workspaceAccess.service.js';
import recipeShoppingRepository    from '../repositories/recipeShopping.repository.js';
import {    buildRecipeShoppingPlan} from '../utils/recipeShoppingPlan.utils.js';
import {    normalizeRecipeIngredientName,
    getUncataloguedIngredientKey
} from '../utils/recipeIngredientIdentity.utils.js';
import {
    toScaledQuantity,
    fromScaledQuantity,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';
const getIdentityKey = (
    item,
    ingredientLookup
) => {
    if (item.ingredientId != null) {
        return `id:${String(item.ingredientId)}`;
    }
    const name = normalizeRecipeIngredientName(
        item.name
    );
    const match = ingredientLookup.get(name);
    if (match?.ingredient?.id != null) {
        return `id:${String(match.ingredient.id)}`;
    }
    return getUncataloguedIngredientKey(
        name,
        ingredientLookup
    );
};

const serializeShoppingItem = (item) => ({
    id: String(item.id),
    workspaceId: String(item.workspaceId),
    ingredientId: item.ingredientId == null
        ? null
        : String(item.ingredientId),
    name: item.name,
    quantity: fromScaledQuantity(
        toScaledQuantity(item.quantity)
    ),
    unit: item.unit,
    activeList: item.activeList,
    status: item.status,
    source: item.source,
    sourceRecipeId: item.sourceRecipeId,
    addedBy: item.addedBy == null
        ? null
        : String(item.addedBy)
});

const buildPendingIndex = (
    items,
    ingredientLookup
) => {
    const index = new Map();
    for (const item of items) {
        const key = getIdentityKey(
            item,
            ingredientLookup
        );
        if (!index.has(key)) {
            index.set(key, []);
        }
        index.get(key).push(item);
    }
    return index;
};

const processCandidate = async ({
    candidate,
    pendingIndex,
    ingredientLookup,
    workspace,
    recipeId,
    transaction
}) => {
    const name = String(
        candidate.name ?? ''
    ).trim();
    const unit = candidate.missing?.unit;
    const quantity = candidate.missing?.quantity;
    if (
        !name ||
        name.length > 150 ||
        !isQuantityCompatibleWithUnit(
            quantity,
            unit
        ) ||
        toScaledQuantity(quantity) <= 0n
    ) {
        return {
            action: 'REVIEW_REQUIRED',

            candidate,

            reason: 'INVALID_SHOPPING_REQUIREMENT'
        };
    }
    const key = getIdentityKey(
        candidate,
        ingredientLookup
    );
    const existing = pendingIndex.get(key) ?? [];
    const compatible = existing.filter(
        (item) => item.unit === unit
    );
    const incompatible = existing.filter(
        (item) => item.unit !== unit
    );
    const requiredScaled = toScaledQuantity(
        quantity
    );
    const pendingScaled = compatible.reduce(
        (total, item) =>
            total + toScaledQuantity(item.quantity),
        0n
    );
    if (pendingScaled >= requiredScaled) {
        return {
            action: 'ALREADY_COVERED',

            candidate,

            shoppingItems: compatible.map(
                serializeShoppingItem
            )
        };
    }
    const remainingScaled =
        requiredScaled - pendingScaled;

    const remainingQuantity =
        fromScaledQuantity(remainingScaled);

    if (incompatible.length > 0) {
        return {
            action: 'REVIEW_REQUIRED',

            candidate,

            reason: 'EXISTING_UNIT_CONFLICT',

            remainingQuantity,

            shoppingItems: existing.map(
                serializeShoppingItem
            )
        };
    }
    if (compatible.length === 0) {
        const item =
            await recipeShoppingRepository.create(
                workspace.id,
                {
                    recipeId,
                    ingredientId:
                        candidate.ingredientId,
                    name,
                    quantity: remainingQuantity,
                    unit,
                    userId: workspace.userId
                },
                transaction
            );
        pendingIndex.set(key, [item]);
        return {
            action: 'CREATED',
            candidate,
            shoppingItem:
                serializeShoppingItem(item)
        };
    }

    const editable = compatible.find(
        (item) =>
            item.activeList === 'QUICK' &&
            item.status === 'TO_BUY' &&
            item.assignedTo == null
    );

    if (!editable) {
        return {
            action: 'REVIEW_REQUIRED',
            candidate,
            reason:
                'EXISTING_SHOPPING_ITEM_NOT_EDITABLE',
            remainingQuantity,
            shoppingItems: compatible.map(
                serializeShoppingItem
            )
        };
    }

    const newQuantity = fromScaledQuantity(
        toScaledQuantity(editable.quantity) +
        remainingScaled
    );

    const updated =
        await recipeShoppingRepository
            .updateUnclaimedQuantity(
                workspace.id,
                editable.id,
                newQuantity,
                transaction
            );

    if (!updated) {
        throw new AppError(
            'Shopping item changed. Refresh and try again',
            409,
            'SHOPPING_ITEM_CHANGED'
        );
    }
    editable.quantity = newQuantity;
    return {
        action: 'UPDATED',

        candidate,

        addedQuantity: remainingQuantity,

        shoppingItem:
            serializeShoppingItem(editable)
    };
};

const addMissingIngredientsToShopping = async ({
    userId,
    workspaceId,
    recipeId
}) => {
    const recipe =
        await mealDbService.getMealForMatchingById(
            recipeId
        );

    if (!recipe) {
        throw new AppError(
            'Recipe was not found',
            404,
            'RECIPE_NOT_FOUND'
        );
    }

    return workspaceAccessService.withWorkspaceAccess(
        userId,

        String(workspaceId ?? ''),

        async ({ workspace, transaction }) => {
            const context =
                await recipePantryMatchService
                    .buildPantryContext({
                        workspace,
                        transaction
                    });

            const matches =
                recipePantryMatchService
                    .matchRecipeIngredientsInContext({
                        context,

                        recipeIngredients:
                            recipe.ingredients
                    });

            const {
                shoppingCandidates,
                shoppingReviewCandidates
            } = buildRecipeShoppingPlan(matches);

            const pendingItems =
                await recipeShoppingRepository
                    .findPendingByRecipeForUpdate(
                        workspace.id,
                        recipe.id,
                        transaction
                    );

            const pendingIndex = buildPendingIndex(
                pendingItems,
                context.ingredientLookup
            );

            const createdItems = [];
            const updatedItems = [];
            const alreadyCovered = [];

            const reviewCandidates = [
                ...shoppingReviewCandidates
            ];

            for (const candidate of shoppingCandidates) {
                const result = await processCandidate({
                    candidate,
                    pendingIndex,
                    ingredientLookup:
                        context.ingredientLookup,
                    workspace,
                    recipeId: recipe.id,
                    transaction
                });

                switch (result.action) {
                    case 'CREATED':
                        createdItems.push(
                            result.shoppingItem
                        );
                        break;
                    case 'UPDATED':
                        updatedItems.push({
                            ...result.shoppingItem,

                            addedQuantity:
                                result.addedQuantity
                        });
                        break;
                    case 'ALREADY_COVERED':
                        alreadyCovered.push({
                            candidate:
                                result.candidate,

                            shoppingItems:
                                result.shoppingItems
                        });
                        break;
                    case 'REVIEW_REQUIRED':
                        reviewCandidates.push({
                            ...result.candidate,

                            status: 'REVIEW_REQUIRED',

                            reasons: [
                                result.reason
                            ],

                            remainingQuantity:
                                result.remainingQuantity ??
                                null,

                            shoppingItems:
                                result.shoppingItems ?? []
                        });
                        break;
                }
            }

            return {
                recipeId: String(recipe.id),

                recipeName: recipe.name,

                summary: {
                    candidateCount:
                        shoppingCandidates.length,

                    createdCount:
                        createdItems.length,

                    updatedCount:
                        updatedItems.length,

                    alreadyCoveredCount:
                        alreadyCovered.length,

                    reviewCount:
                        reviewCandidates.length
                },

                createdItems,

                updatedItems,

                alreadyCovered,

                reviewCandidates
            };
        }
    );
};

export default {
    addMissingIngredientsToShopping
};

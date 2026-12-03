
import {
    toScaledQuantity,
    fromScaledQuantity,
    isQuantityCompatibleWithUnit
} from './quantity.utils.js';

const buildRecipeShoppingPlan = (matches) => {
    const groups = new Map();

    const shoppingCandidates = [];
    const shoppingReviewCandidates = [];

    matches.forEach((match, index) => {
        const key =
            match.identityKey ?? `line:${index}`;

        if (!groups.has(key)) {
            groups.set(key, []);
        }

        groups.get(key).push({
            match,
            index
        });
    });

    for (const entries of groups.values()) {
        const pending = entries.filter(
            ({ match }) =>
                match.status !== 'AVAILABLE'
        );

        if (pending.length === 0) {
            continue;
        }

        const first = entries[0].match;

        const base = {
            name:
                first.ingredient?.canonicalName ??
                first.name,

            ingredientId:
                first.ingredient?.id ?? null,

            recipeIngredientIndexes:
                entries.map(({ index }) => index),

            measures:
                entries.map(
                    ({ match }) => match.measure ?? null
                )
        };

        const reasons = new Set();
        const units = new Set();

        let total = 0n;

        for (const { match } of pending) {
            if (
                match.status ===
                'UNMATCHED_INGREDIENT'
            ) {
                reasons.add(
                    'INGREDIENT_NOT_IDENTIFIED'
                );

                continue;
            }

            if (
                match.status ===
                'QUANTITY_UNVERIFIED'
            ) {
                reasons.add(
                    'STOCK_QUANTITY_UNVERIFIED'
                );

                continue;
            }

            if (
                ![
                    'MISSING',
                    'PARTIALLY_AVAILABLE'
                ].includes(match.status) ||

                !match.missing ||

                !isQuantityCompatibleWithUnit(
                    match.missing.quantity,
                    match.missing.unit
                )
            ) {
                reasons.add(
                    'MISSING_QUANTITY_UNVERIFIED'
                );

                continue;
            }

            const quantity = toScaledQuantity(
                match.missing.quantity
            );

            if (quantity <= 0n) {
                reasons.add(
                    'MISSING_QUANTITY_UNVERIFIED'
                );

                continue;
            }

            units.add(match.missing.unit);

            total += quantity;
        }

        if (units.size > 1) {
            reasons.add(
                'INCOMPATIBLE_SHORTAGE_UNITS'
            );
        }

        let quantity = null;

        if (
            reasons.size === 0 &&
            units.size === 1
        ) {
            try {
                quantity = fromScaledQuantity(total);
            } catch {
                reasons.add(
                    'SHORTAGE_OUT_OF_RANGE'
                );
            }
        }

        if (
            reasons.size > 0 ||
            quantity === null
        ) {
            shoppingReviewCandidates.push({
                ...base,

                status: 'REVIEW_REQUIRED',

                missing: null,

                reasons: reasons.size > 0
                    ? [...reasons]
                    : [
                        'MISSING_QUANTITY_UNVERIFIED'
                    ],

                requirements: entries.map(
                    ({ match, index }) => ({
                        recipeIngredientIndex: index,

                        name: match.name,

                        measure: match.measure,

                        status: match.status,

                        missing:
                            match.missing ?? null
                    })
                )
            });

            continue;
        }

        shoppingCandidates.push({
            ...base,

            measure: entries.length === 1
                ? first.measure
                : null,

            status: entries.some(
                ({ match }) =>
                    [
                        'AVAILABLE',
                        'PARTIALLY_AVAILABLE'
                    ].includes(match.status)
            )
                ? 'PARTIALLY_AVAILABLE'
                : 'MISSING',

            missing: {
                quantity,
                unit: [...units][0]
            }
        });
    }

    return {
        shoppingCandidates,
        shoppingReviewCandidates
    };
};

export {
    buildRecipeShoppingPlan
};

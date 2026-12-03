
import {
    parseRecipeMeasure
} from './recipeMeasure.utils.js';

import {
    toScaledQuantity
} from './quantity.utils.js';

const COUNTABLE_INGREDIENTS = new Set([
    'egg',
    'eggs',
    'chicken egg',
    'chicken eggs',
    'onion',
    'onions',
    'red onion',
    'red onions',
    'white onion',
    'white onions',
    'brown onion',
    'brown onions',
    'shallot',
    'shallots',
    'tomato',
    'tomatoes',
    'potato',
    'potatoes',
    'sweet potato',
    'sweet potatoes',
    'carrot',
    'carrots',
    'lemon',
    'lemons',
    'lime',
    'limes',
    'apple',
    'apples',
    'banana',
    'bananas',
    'orange',
    'oranges',
    'avocado',
    'avocados',
    'cucumber',
    'cucumbers',
    'aubergine',
    'aubergines',
    'eggplant',
    'eggplants',
    'courgette',
    'courgettes',
    'zucchini',
    'bell pepper',
    'bell peppers',
    'red pepper',
    'red peppers',
    'green pepper',
    'green peppers',
    'yellow pepper',
    'yellow peppers'
]);

const normalizeName = (value) => {
    return String(value ?? '')
        .normalize('NFKC')
        .trim()
        .replace(/\s+/gu, ' ')
        .toLowerCase();
};

const notComparable = (rawMeasure, reason) => ({
    rawMeasure,
    comparable: false,
    quantity: null,
    unit: null,
    sourceUnit: null,
    reason
});

const parseImplicitCount = (measure) => {
    const normalized = String(measure ?? '')
        .normalize('NFKC')
        .trim()
        .replace(/\s+/gu, ' ')
        .toLowerCase();

    const match = normalized.match(
        /^([1-9]\d{0,8})(?:\s+(small|medium|large|extra large|whole))?$/u
    );

    if (!match) {
        return null;
    }

    return {
        quantity: `${match[1]}.000`,
        sizeDescriptor: match[2] ?? null
    };
};

const parseRecipeIngredientMeasure = ({
    name,
    canonicalName = null,
    measure
}) => {
    const rawMeasure = String(measure ?? '').trim();

    if (rawMeasure.length > 150) {
        return notComparable(
            rawMeasure,
            'MEASURE_TOO_LONG'
        );
    }

    let explicit;

    try {
        explicit = parseRecipeMeasure(rawMeasure);

        if (explicit.comparable) {
            toScaledQuantity(explicit.quantity);

            return {
                ...explicit,
                sizeDescriptor: null
            };
        }
    } catch (error) {
        if (
            error instanceof TypeError ||
            error instanceof RangeError
        ) {
            return notComparable(
                rawMeasure,
                'INVALID_OR_OUT_OF_RANGE_MEASURE'
            );
        }

        throw error;
    }

    const names = [
        normalizeName(name),
        normalizeName(canonicalName)
    ];

    const isCountable = names.some(
        (value) => COUNTABLE_INGREDIENTS.has(value)
    );

    if (!isCountable) {
        return explicit;
    }

    const implicit = parseImplicitCount(rawMeasure);

    if (!implicit) {
        return explicit;
    }

    try {
        toScaledQuantity(implicit.quantity);
    } catch {
        return notComparable(
            rawMeasure,
            'INVALID_OR_OUT_OF_RANGE_MEASURE'
        );
    }

    return {
        rawMeasure,
        comparable: true,
        quantity: implicit.quantity,
        unit: 'PIECES',
        sourceUnit: null,
        conversion: 'INFERRED_COUNT',
        sizeDescriptor: implicit.sizeDescriptor,
        reason: null
    };
};

export {
    parseRecipeIngredientMeasure
};


const FRACTIONS = {
    '¼': [1n, 4n],
    '½': [1n, 2n],
    '¾': [3n, 4n],
    '⅓': [1n, 3n],
    '⅔': [2n, 3n],
    '⅛': [1n, 8n],
    '⅜': [3n, 8n],
    '⅝': [5n, 8n],
    '⅞': [7n, 8n]
};

const UNIT_DEFINITIONS = {
    kg: { unit: 'KG', numerator: 1n, denominator: 1n },
    kgs: { unit: 'KG', numerator: 1n, denominator: 1n },
    kilogram: { unit: 'KG', numerator: 1n, denominator: 1n },
    kilograms: { unit: 'KG', numerator: 1n, denominator: 1n },
    kilogramme: { unit: 'KG', numerator: 1n, denominator: 1n },
    kilogrammes: { unit: 'KG', numerator: 1n, denominator: 1n },

    g: { unit: 'KG', numerator: 1n, denominator: 1000n },
    gram: { unit: 'KG', numerator: 1n, denominator: 1000n },
    grams: { unit: 'KG', numerator: 1n, denominator: 1000n },
    gramme: { unit: 'KG', numerator: 1n, denominator: 1000n },
    grammes: { unit: 'KG', numerator: 1n, denominator: 1000n },

    mg: { unit: 'KG', numerator: 1n, denominator: 1000000n },
    milligram: { unit: 'KG', numerator: 1n, denominator: 1000000n },
    milligrams: { unit: 'KG', numerator: 1n, denominator: 1000000n },

    l: { unit: 'LITERS', numerator: 1n, denominator: 1n },
    liter: { unit: 'LITERS', numerator: 1n, denominator: 1n },
    liters: { unit: 'LITERS', numerator: 1n, denominator: 1n },
    litre: { unit: 'LITERS', numerator: 1n, denominator: 1n },
    litres: { unit: 'LITERS', numerator: 1n, denominator: 1n },

    ml: { unit: 'LITERS', numerator: 1n, denominator: 1000n },
    milliliter: { unit: 'LITERS', numerator: 1n, denominator: 1000n },
    milliliters: { unit: 'LITERS', numerator: 1n, denominator: 1000n },
    millilitre: { unit: 'LITERS', numerator: 1n, denominator: 1000n },
    millilitres: { unit: 'LITERS', numerator: 1n, denominator: 1000n },
    cc: { unit: 'LITERS', numerator: 1n, denominator: 1000n },

    dl: { unit: 'LITERS', numerator: 1n, denominator: 10n },
    cl: { unit: 'LITERS', numerator: 1n, denominator: 100n },

    piece: { unit: 'PIECES', numerator: 1n, denominator: 1n },
    pieces: { unit: 'PIECES', numerator: 1n, denominator: 1n },
    pc: { unit: 'PIECES', numerator: 1n, denominator: 1n },
    pcs: { unit: 'PIECES', numerator: 1n, denominator: 1n },
    whole: { unit: 'PIECES', numerator: 1n, denominator: 1n },
    wholes: { unit: 'PIECES', numerator: 1n, denominator: 1n },

    pack: { unit: 'PACKS', numerator: 1n, denominator: 1n },
    packs: { unit: 'PACKS', numerator: 1n, denominator: 1n },
    packet: { unit: 'PACKS', numerator: 1n, denominator: 1n },
    packets: { unit: 'PACKS', numerator: 1n, denominator: 1n },
    package: { unit: 'PACKS', numerator: 1n, denominator: 1n },
    packages: { unit: 'PACKS', numerator: 1n, denominator: 1n }
};

const gcd = (a, b) => {
    while (b !== 0n) {
        const remainder = a % b;
        a = b;
        b = remainder;
    }

    return a;
};

const reduceFraction = (numerator, denominator) => {
    if (denominator === 0n) {
        return null;
    }

    if (denominator < 0n) {
        numerator = -numerator;
        denominator = -denominator;
    }

    const divisor = gcd(
        numerator < 0n ? -numerator : numerator,
        denominator
    );

    return {
        numerator: numerator / divisor,
        denominator: denominator / divisor
    };
};

const addFractions = (first, second) => {
    return reduceFraction(
        first.numerator * second.denominator +
        second.numerator * first.denominator,
        first.denominator * second.denominator
    );
};

const parseDecimal = (value) => {
    const normalized = value.replace(',', '.');

    if (!/^(?:\d+(?:\.\d+)?|\.\d+)$/u.test(normalized)) {
        return null;
    }

    const [whole = '0', decimal = ''] =
        normalized.split('.');

    const denominator = 10n ** BigInt(decimal.length);

    return reduceFraction(
        BigInt(whole || '0') * denominator +
        BigInt(decimal || '0'),
        denominator
    );
};

const parseNumericQuantity = (value) => {
    const normalized = String(value).trim();

    const mixed = normalized.match(
        /^(\d+)\s+(\d+)\/(\d+)$/u
    );

    if (mixed) {
        const denominator = BigInt(mixed[3]);

        if (denominator === 0n) {
            return null;
        }

        return reduceFraction(
            BigInt(mixed[1]) * denominator +
            BigInt(mixed[2]),
            denominator
        );
    }

    const fraction = normalized.match(
        /^(\d+)\/(\d+)$/u
    );

    if (fraction) {
        const denominator = BigInt(fraction[2]);

        if (denominator === 0n) {
            return null;
        }

        return reduceFraction(
            BigInt(fraction[1]),
            denominator
        );
    }

    const unicodeFraction = normalized.match(
        /^(\d+(?:[.,]\d+)?)?\s*([¼½¾⅓⅔⅛⅜⅝⅞])$/u
    );

    if (unicodeFraction) {
        const whole = unicodeFraction[1]
            ? parseDecimal(unicodeFraction[1])
            : { numerator: 0n, denominator: 1n };

        const fractionPart = FRACTIONS[
            unicodeFraction[2]
        ];

        return addFractions(
            whole,
            {
                numerator: fractionPart[0],
                denominator: fractionPart[1]
            }
        );
    }

    return parseDecimal(normalized);
};

const formatScaledQuantity = (scaled) => {
    const whole = scaled / 1000n;

    const fraction = String(
        scaled % 1000n
    ).padStart(3, '0');

    return `${whole}.${fraction}`;
};

const notComparable = (rawMeasure, reason) => ({
    rawMeasure,
    comparable: false,
    quantity: null,
    unit: null,
    sourceUnit: null,
    reason
});

const parseRecipeMeasure = (measure) => {
    const rawMeasure = String(measure ?? '').trim();

    if (!rawMeasure) {
        return notComparable(
            rawMeasure,
            'NO_MEASURE'
        );
    }

    const match = rawMeasure.match(
        /^(.+?)\s*([a-zA-Z]+)\.?$/u
    );

    if (!match) {
        return notComparable(
            rawMeasure,
            'UNSUPPORTED_OR_AMBIGUOUS_MEASURE'
        );
    }

    const numericQuantity = parseNumericQuantity(
        match[1].trim()
    );

    if (
        !numericQuantity ||
        numericQuantity.numerator <= 0n
    ) {
        return notComparable(
            rawMeasure,
            'INVALID_OR_AMBIGUOUS_QUANTITY'
        );
    }

    const sourceUnit = match[2].toLowerCase();

    const definition = UNIT_DEFINITIONS[sourceUnit];

    if (!definition) {
        return notComparable(
            rawMeasure,
            'UNSUPPORTED_MEASURE_UNIT'
        );
    }

    if (
        ['PIECES', 'PACKS'].includes(definition.unit) &&
        numericQuantity.denominator !== 1n
    ) {
        return notComparable(
            rawMeasure,
            'NON_INTEGER_COUNT'
        );
    }

    const scaledNumerator =
        numericQuantity.numerator *
        definition.numerator *
        1000n;

    const scaledDenominator =
        numericQuantity.denominator *
        definition.denominator;

    if (scaledNumerator < scaledDenominator) {
        return notComparable(
            rawMeasure,
            'MEASUREMENT_BELOW_PANTRY_PRECISION'
        );
    }


    const scaledQuantity =
        (scaledNumerator + scaledDenominator - 1n) /
        scaledDenominator;

    return {
        rawMeasure,
        comparable: true,
        quantity: formatScaledQuantity(scaledQuantity),
        unit: definition.unit,
        sourceUnit,
        conversion:
            definition.numerator === definition.denominator
                ? 'DIRECT'
                : 'METRIC',
        reason: null
    };
};

export {
    parseRecipeMeasure
};

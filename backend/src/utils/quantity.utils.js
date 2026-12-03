
import {
    PANTRY_UNITS,
    DEFAULT_MINIMUM_STOCK,
    DEFAULT_QUANTITY_STEPS,
    WHOLE_NUMBER_UNITS,
    QUANTITY_SCALE,
    MAX_QUANTITY_SCALED
} from '../config/pantry.config.js';

const assertQuantityRange = (value) => {
    if (
        typeof value !== 'bigint' ||
        value < 0n ||
        value > MAX_QUANTITY_SCALED
    ) {
        throw new RangeError('Quantity is outside the allowed range');
    }

    return value;
};

export const toScaledQuantity = (value) => {
    if (
        typeof value !== 'string' &&
        typeof value !== 'number'
    ) {
        throw new TypeError('Invalid quantity');
    }

    if (
        typeof value === 'number' &&
        !Number.isFinite(value)
    ) {
        throw new TypeError('Invalid quantity');
    }

    const normalized = String(value).trim();

    if (!/^(0|[1-9]\d{0,8})(\.\d{1,3})?$/.test(normalized)) {
        throw new TypeError('Invalid quantity format');
    }

    const [whole, fraction = ''] = normalized.split('.');

    const scaled =
        BigInt(whole) * QUANTITY_SCALE +
        BigInt(fraction.padEnd(3, '0'));

    return assertQuantityRange(scaled);
};

export const fromScaledQuantity = (value) => {
    assertQuantityRange(value);

    const whole = value / QUANTITY_SCALE;

    const fraction = String(
        value % QUANTITY_SCALE
    ).padStart(3, '0');

    return `${whole}.${fraction}`;
};

export const normalizeQuantity = (value) => {
    return fromScaledQuantity(
        toScaledQuantity(value)
    );
};

export const isValidQuantity = (value) => {
    try {
        toScaledQuantity(value);
        return true;
    } catch {
        return false;
    }
};

export const isQuantityCompatibleWithUnit = (
    quantity,
    unit
) => {
    if (!PANTRY_UNITS.includes(unit)) {
        return false;
    }

    try {
        const scaled = toScaledQuantity(quantity);

        if (WHOLE_NUMBER_UNITS.includes(unit)) {
            return scaled % QUANTITY_SCALE === 0n;
        }

        return true;
    } catch {
        return false;
    }
};

export const addQuantities = (first, second) => {
    const total =
        toScaledQuantity(first) +
        toScaledQuantity(second);

    return fromScaledQuantity(total);
};

export const subtractQuantities = (first, second) => {
    const result =
        toScaledQuantity(first) -
        toScaledQuantity(second);

    return fromScaledQuantity(result);
};

export const compareQuantities = (first, second) => {
    const a = toScaledQuantity(first);
    const b = toScaledQuantity(second);

    if (a < b) return -1;
    if (a > b) return 1;

    return 0;
};

export const sumQuantities = (quantities) => {
    const total = quantities.reduce(
        (sum, quantity) =>
            sum + toScaledQuantity(quantity),
        0n
    );

    return fromScaledQuantity(total);
};

export const getDefaultMinimumStock = (unit) => {
    if (!PANTRY_UNITS.includes(unit)) {
        throw new TypeError('Invalid pantry unit');
    }

    return DEFAULT_MINIMUM_STOCK[unit];
};

export const getDefaultQuantityStep = (unit) => {
    if (!PANTRY_UNITS.includes(unit)) {
        throw new TypeError('Invalid pantry unit');
    }

    return DEFAULT_QUANTITY_STEPS[unit];
};

export const resolveMinimumStock = (
    minimumStock,
    unit
) => {
    if (!PANTRY_UNITS.includes(unit)) {
        throw new TypeError('Invalid pantry unit');
    }

    const resolved =
        minimumStock === undefined ||
        minimumStock === null
            ? getDefaultMinimumStock(unit)
            : normalizeQuantity(minimumStock);

    if (!isQuantityCompatibleWithUnit(resolved, unit)) {
        throw new TypeError(
            'Minimum stock is incompatible with the measurement unit'
        );
    }

    return resolved;
};

export const isOutOfStock = (totalQuantity) => {
    return toScaledQuantity(totalQuantity) === 0n;
};

export const isLowStock = (
    totalQuantity,
    minimumStock
) => {
    const total = toScaledQuantity(totalQuantity);
    const minimum = toScaledQuantity(minimumStock);

    return minimum > 0n && total <= minimum;
};

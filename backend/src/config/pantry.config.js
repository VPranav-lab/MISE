
export const PANTRY_UNITS = Object.freeze([
    'PIECES',
    'KG',
    'LITERS',
    'PACKS'
]);

export const PACKAGE_UNITS = Object.freeze([
    'PIECES',
    'KG',
    'LITERS'
]);

export const STORAGE_LOCATIONS = Object.freeze([
    'FRIDGE',
    'CUPBOARD',
    'FREEZER'
]);

export const DEFAULT_MINIMUM_STOCK = Object.freeze({
    PIECES: '1.000',
    KG: '0.250',
    LITERS: '0.250',
    PACKS: '1.000'
});

export const DEFAULT_QUANTITY_STEPS = Object.freeze({
    PIECES: '1.000',
    KG: '0.100',
    LITERS: '0.100',
    PACKS: '1.000'
});

export const WHOLE_NUMBER_UNITS = Object.freeze([
    'PIECES',
    'PACKS'
]);

export const EXPIRING_SOON_DAYS = 3;

export const QUANTITY_SCALE = 1000n;

export const MAX_QUANTITY_SCALED = 999999999999n;

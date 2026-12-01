
import { redisClient } from '../config/redis.js';
import AppError from '../utils/AppError.js';

const CACHE_TTL = Number(
    process.env.OPEN_FOOD_FACTS_CACHE_TTL_SECONDS || 86400
);

const NOT_FOUND_CACHE_TTL = 300;

const FIELDS = [
    'code',
    'product_name',
    'generic_name',
    'brands',
    'quantity',
    'product_quantity',
    'product_quantity_unit',
    'selected_images',
    'product_type'
].join(',');

const parseDecimal = (value) => {
    const number = Number(
        String(value ?? '').trim().replace(',', '.')
    );

    return Number.isFinite(number) ? number : null;
};

const normalizePackageUnit = (value) => {
    const unit = String(value ?? '')
        .trim()
        .toLowerCase()
        .replace(/\s+/g, '');

    const units = {
        kg: { unit: 'KG', factor: 1 },
        kgs: { unit: 'KG', factor: 1 },
        kilogram: { unit: 'KG', factor: 1 },
        kilograms: { unit: 'KG', factor: 1 },
        g: { unit: 'KG', factor: 0.001 },
        gr: { unit: 'KG', factor: 0.001 },
        gram: { unit: 'KG', factor: 0.001 },
        grams: { unit: 'KG', factor: 0.001 },
        mg: { unit: 'KG', factor: 0.000001 },
        l: { unit: 'LITERS', factor: 1 },
        lt: { unit: 'LITERS', factor: 1 },
        liter: { unit: 'LITERS', factor: 1 },
        liters: { unit: 'LITERS', factor: 1 },
        litre: { unit: 'LITERS', factor: 1 },
        litres: { unit: 'LITERS', factor: 1 },
        ml: { unit: 'LITERS', factor: 0.001 },
        cl: { unit: 'LITERS', factor: 0.01 },
        pc: { unit: 'PIECES', factor: 1 },
        pcs: { unit: 'PIECES', factor: 1 },
        piece: { unit: 'PIECES', factor: 1 },
        pieces: { unit: 'PIECES', factor: 1 },
        unit: { unit: 'PIECES', factor: 1 },
        units: { unit: 'PIECES', factor: 1 },
        pack: { unit: 'PACKS', factor: 1 },
        packs: { unit: 'PACKS', factor: 1 },
        packet: { unit: 'PACKS', factor: 1 },
        packets: { unit: 'PACKS', factor: 1 },
        package: { unit: 'PACKS', factor: 1 },
        packages: { unit: 'PACKS', factor: 1 }
    };

    return units[unit] ?? null;
};

const getPackageSize = (product) => {
    const packageSize =
        String(product.quantity ?? '').trim() ||
        (
            product.product_quantity &&
            product.product_quantity_unit
                ? `${product.product_quantity} ${product.product_quantity_unit}`
                : null
        );

    let amount = parseDecimal(product.product_quantity);

    let unit = normalizePackageUnit(
        product.product_quantity_unit
    );

    if (amount === null || amount <= 0 || !unit) {
        const match = packageSize?.match(
            /^(?:(\d+(?:[.,]\d+)?)\s*[x×]\s*)?(\d+(?:[.,]\d+)?)\s*(kg|kgs|g|gr|mg|l|lt|liters?|litres?|ml|cl|pcs?|pieces?|units?|packs?|packets?)$/i
        );

        if (!match) {
            return {
                packageSize,
                suggestedQuantity: null,
                suggestedUnit: null
            };
        }

        const count = match[1]
            ? parseDecimal(match[1])
            : 1;

        const individualAmount =
            parseDecimal(match[2]);

        amount = count * individualAmount;
        unit = normalizePackageUnit(match[3]);
    }

    if (
        !unit ||
        !Number.isFinite(amount) ||
        amount <= 0
    ) {
        return {
            packageSize,
            suggestedQuantity: null,
            suggestedUnit: null
        };
    }

    const normalizedQuantity =
        amount * unit.factor;

    if (
        !Number.isFinite(normalizedQuantity) ||
        normalizedQuantity <= 0
    ) {
        return {
            packageSize,
            suggestedQuantity: null,
            suggestedUnit: null
        };
    }

    if (
        ['PIECES', 'PACKS'].includes(unit.unit) &&
        !Number.isInteger(normalizedQuantity)
    ) {
        return {
            packageSize,
            suggestedQuantity: null,
            suggestedUnit: null
        };
    }

    return {
        packageSize,
        suggestedQuantity:
            normalizedQuantity.toFixed(3),
        suggestedUnit: unit.unit
    };
};

const getImageUrl = (product) => {
    const images =
        product.selected_images?.front?.display ?? {};

    const candidates = [
        images.en,
        images.el,
        ...Object.values(images)
    ];

    for (const candidate of candidates) {
        if (typeof candidate !== 'string') {
            continue;
        }

        try {
            const url = new URL(candidate);

            if (url.protocol === 'https:') {
                return url.toString();
            }
        } catch {
            continue;
        }
    }

    return null;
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

const createNotFoundError = () => {
    return new AppError(
        'Product was not found in Open Food Facts',
        404,
        'PRODUCT_NOT_FOUND'
    );
};

const normalizeProduct = (barcode, product) => {
    const name =
        String(product.product_name ?? '').trim() ||
        String(product.generic_name ?? '').trim();

    if (!name) {
        throw new AppError(
            'Product information does not contain a usable name',
            422,
            'PRODUCT_DATA_INCOMPLETE'
        );
    }

    const packageDetails = getPackageSize(product);

    return {
        barcode,
        name,
        brand: String(product.brands ?? '').trim() || null,
        imageUrl: getImageUrl(product),
        packageSize: packageDetails.packageSize,
        suggestedQuantity:
            packageDetails.suggestedQuantity,
        suggestedUnit: packageDetails.suggestedUnit,
        source: 'OPEN_FOOD_FACTS',
        sourceUrl:
            `https://world.openfoodfacts.org/product/${encodeURIComponent(barcode)}`,
        attribution: 'Product data provided by Open Food Facts'
    };
};

const getByBarcode = async (barcode) => {
    const cacheKey =
        `mise:open-food-facts:v3:${barcode}`;

    const cached = await readCache(cacheKey);

    if (cached?.found === false) {
        throw createNotFoundError();
    }

    if (cached?.found === true) {
        return cached.data;
    }

    const baseUrl = (
        process.env.OPEN_FOOD_FACTS_BASE_URL ||
        'https://world.openfoodfacts.org'
    ).replace(/\/+$/, '');

    const userAgent =
        process.env.OPEN_FOOD_FACTS_USER_AGENT?.trim();

    if (!userAgent) {
        throw new AppError(
            'Open Food Facts User-Agent is not configured',
            500,
            'PRODUCT_LOOKUP_NOT_CONFIGURED'
        );
    }

    const url = new URL(
        `${baseUrl}/api/v3/product/${encodeURIComponent(barcode)}`
    );

    url.searchParams.set('product_type', 'food');
    url.searchParams.set('lc', 'en');
    url.searchParams.set('fields', FIELDS);

    let response;

    try {
        response = await fetch(url, {
            method: 'GET',
            headers: {
                Accept: 'application/json',
                'User-Agent': userAgent
            },
            signal: AbortSignal.timeout(8000)
        });
    } catch (error) {
        throw new AppError(
            'Open Food Facts is currently unavailable',
            error.name === 'TimeoutError' ? 504 : 503,
            error.name === 'TimeoutError'
                ? 'PRODUCT_LOOKUP_TIMEOUT'
                : 'PRODUCT_LOOKUP_UNAVAILABLE'
        );
    }

    if (response.status === 404) {
        await writeCache(
            cacheKey,
            { found: false },
            NOT_FOUND_CACHE_TTL
        );

        throw createNotFoundError();
    }

    if (response.status === 429) {
        throw new AppError(
            'Open Food Facts request limit reached',
            503,
            'PRODUCT_LOOKUP_RATE_LIMITED',
            {
                retryAfter: response.headers.get('retry-after')
            }
        );
    }

    if (response.status >= 500) {
        throw new AppError(
            'Open Food Facts is temporarily unavailable',
            503,
            'PRODUCT_LOOKUP_UNAVAILABLE'
        );
    }

    if (!response.ok) {
        throw new AppError(
            'Open Food Facts returned an unexpected response',
            502,
            'PRODUCT_LOOKUP_FAILED'
        );
    }

    let payload;

    try {
        payload = await response.json();
    } catch {
        throw new AppError(
            'Invalid response received from Open Food Facts',
            502,
            'INVALID_PRODUCT_PROVIDER_RESPONSE'
        );
    }

    if (
        !payload.product ||
        payload.status === 'failure'
    ) {
        await writeCache(
            cacheKey,
            { found: false },
            NOT_FOUND_CACHE_TTL
        );

        throw createNotFoundError();
    }

    const product = normalizeProduct(
        barcode,
        payload.product
    );

    await writeCache(
        cacheKey,
        {
            found: true,
            data: product
        },
        CACHE_TTL
    );

    return product;
};

export default {
    getByBarcode
};

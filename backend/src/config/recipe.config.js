
const positiveInteger = (value, fallback) => {
    const parsed = Number(value);

    return Number.isSafeInteger(parsed) && parsed > 0
        ? parsed
        : fallback;
};

const THEMEALDB_API_KEY = String(
    process.env.THEMEALDB_API_KEY ?? ''
).trim();

const THEMEALDB_BASE_URL = (
    process.env.THEMEALDB_BASE_URL ||
    'https://www.themealdb.com/api/json/v1'
).replace(/\/+$/, '');

const THEMEALDB_CACHE_TTL_SECONDS = positiveInteger(
    process.env.THEMEALDB_CACHE_TTL_SECONDS,
    86400
);

const THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS = positiveInteger(
    process.env.THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS,
    300
);

const THEMEALDB_TIMEOUT_MS = positiveInteger(
    process.env.THEMEALDB_TIMEOUT_MS,
    8000
);

export {
    THEMEALDB_API_KEY,
    THEMEALDB_BASE_URL,
    THEMEALDB_CACHE_TTL_SECONDS,
    THEMEALDB_NOT_FOUND_CACHE_TTL_SECONDS,
    THEMEALDB_TIMEOUT_MS
};

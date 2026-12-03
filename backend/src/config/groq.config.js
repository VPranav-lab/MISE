
const positiveInteger = (value, fallback) => {
    const parsed = Number(value);

    return Number.isSafeInteger(parsed) && parsed > 0
        ? parsed
        : fallback;
};

const GROQ_API_KEY = String(
    process.env.GROQ_API_KEY ?? ''
).trim();

const GROQ_BASE_URL = (
    process.env.GROQ_BASE_URL ||
    'https://api.groq.com/openai/v1'
).replace(/\/+$/, '');

const GROQ_MODEL = String(
    process.env.GROQ_MODEL || 'openai/gpt-oss-120b'
).trim();

const GROQ_TIMEOUT_MS = positiveInteger(
    process.env.GROQ_TIMEOUT_MS,
    20000
);

const GROQ_MAX_COMPLETION_TOKENS = positiveInteger(
    process.env.GROQ_MAX_COMPLETION_TOKENS,
    3000
);

const RECIPE_INSTRUCTION_CACHE_TTL_SECONDS = positiveInteger(
    process.env.RECIPE_INSTRUCTION_CACHE_TTL_SECONDS,
    2592000
);

export {
    GROQ_API_KEY,
    GROQ_BASE_URL,
    GROQ_MODEL,
    GROQ_TIMEOUT_MS,
    GROQ_MAX_COMPLETION_TOKENS,
    RECIPE_INSTRUCTION_CACHE_TTL_SECONDS
};

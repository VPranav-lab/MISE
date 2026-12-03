
import {
    GROQ_API_KEY,
    GROQ_BASE_URL,
    GROQ_MODEL,
    GROQ_TIMEOUT_MS,
    GROQ_MAX_COMPLETION_TOKENS
} from '../config/groq.config.js';
import AppError from '../utils/AppError.js';

const createStructuredCompletion = async ({
    messages,
    responseFormat,
    maxCompletionTokens = GROQ_MAX_COMPLETION_TOKENS
}) => {
    if (!GROQ_API_KEY) {
        throw new AppError(
            'Groq API key is not configured',
            503,
            'GROQ_NOT_CONFIGURED'
        );
    }

    if (
        !Array.isArray(messages) ||
        messages.length === 0 ||
        !responseFormat ||
        typeof responseFormat !== 'object'
    ) {
        throw new AppError(
            'Groq request configuration is invalid',
            500,
            'GROQ_INVALID_REQUEST_CONFIGURATION'
        );
    }

    let endpoint;

    try {
        endpoint = new URL(
            'chat/completions',
            `${GROQ_BASE_URL}/`
        );
    } catch {
        throw new AppError(
            'Groq API base URL is invalid',
            500,
            'GROQ_INVALID_BASE_URL'
        );
    }

    if (endpoint.protocol !== 'https:') {
        throw new AppError(
            'Groq API base URL must use HTTPS',
            500,
            'GROQ_INVALID_BASE_URL'
        );
    }

    let response;

    try {
        response = await fetch(endpoint, {
            method: 'POST',
            headers: {
                Authorization: `Bearer ${GROQ_API_KEY}`,
                'Content-Type': 'application/json',
                Accept: 'application/json'
            },
            body: JSON.stringify({
                model: GROQ_MODEL,
                messages,
                temperature: 0.2,
                reasoning_effort: 'low',
                max_completion_tokens: maxCompletionTokens,
                response_format: responseFormat,
                stream: false
            }),
            signal: AbortSignal.timeout(GROQ_TIMEOUT_MS)
        });
    } catch (error) {
        const timedOut =
            error?.name === 'TimeoutError' ||
            error?.name === 'AbortError';

        throw new AppError(
            timedOut
                ? 'Groq request timed out'
                : 'Groq is currently unavailable',
            timedOut ? 504 : 503,
            timedOut
                ? 'GROQ_TIMEOUT'
                : 'GROQ_UNAVAILABLE'
        );
    }

    if (response.status === 429) {
        throw new AppError(
            'Groq usage limit was reached',
            503,
            'GROQ_RATE_LIMITED',
            {
                retryAfter: response.headers.get('retry-after')
            }
        );
    }

    if (response.status === 401 || response.status === 403) {
        throw new AppError(
            'Groq rejected the configured API credentials',
            503,
            'GROQ_AUTHENTICATION_FAILED'
        );
    }

    if (response.status >= 500) {
        throw new AppError(
            'Groq is temporarily unavailable',
            503,
            'GROQ_UNAVAILABLE'
        );
    }

    if (!response.ok) {
        throw new AppError(
            'Groq rejected the semantic processing request',
            502,
            'GROQ_REQUEST_REJECTED'
        );
    }

    let payload;

    try {
        payload = await response.json();
    } catch {
        throw new AppError(
            'Groq returned an invalid response',
            502,
            'GROQ_INVALID_RESPONSE'
        );
    }

    const choice = payload?.choices?.[0];

    if (!choice || choice.finish_reason === 'length') {
        throw new AppError(
            'Groq returned an incomplete semantic processing response',
            502,
            'GROQ_INCOMPLETE_RESPONSE'
        );
    }

    if (choice.message?.refusal) {
        throw new AppError(
            'Groq could not process the recipe instructions',
            502,
            'GROQ_REFUSED_REQUEST'
        );
    }

    const content = choice.message?.content;

    if (typeof content !== 'string' || !content.trim()) {
        throw new AppError(
            'Groq returned an empty semantic processing response',
            502,
            'GROQ_EMPTY_RESPONSE'
        );
    }

    try {
        return JSON.parse(content);
    } catch {
        throw new AppError(
            'Groq returned invalid structured data',
            502,
            'GROQ_INVALID_JSON'
        );
    }
};

export {
    createStructuredCompletion
};

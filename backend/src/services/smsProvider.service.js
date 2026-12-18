
import {
    randomBytes,
    pbkdf2,
    createCipheriv
} from 'node:crypto';

import { promisify } from 'node:util';

import smsRateLimitService
    from './smsRateLimit.service.js';

import smsConfig, {
    SMS_PROVIDERS
} from '../config/sms.config.js';

import {
    normalizePhoneNumber
} from '../utils/phoneNumber.utils.js';

import AppError from '../utils/AppError.js';

const deriveKey = promisify(pbkdf2);

const encryptValue = async (value) => {
    const salt = randomBytes(16);

    const iterations =
        smsConfig.smsgate.encryptionIterations;

    const secretKey = await deriveKey(
        smsConfig.smsgate.encryptionPassphrase,
        salt,
        iterations,
        32,
        'sha1'
    );

    const cipher = createCipheriv(
        'aes-256-cbc',
        secretKey,
        salt
    );

    const encrypted = Buffer.concat([
        cipher.update(value, 'utf8'),
        cipher.final()
    ]);

    return (
        '$aes-256-cbc/pbkdf2-sha1' +
        `$i=${iterations}` +
        `$${salt.toString('base64')}` +
        `$${encrypted.toString('base64')}`
    );
};

const generateMessageId = () => {
    return randomBytes(10).toString('hex');
};

const validateMessageId = (messageId) => {
    if (
        typeof messageId !== 'string' ||
        !/^[a-zA-Z0-9_-]{1,36}$/.test(messageId)
    ) {
        throw new Error(
            'Invalid SMS message ID'
        );
    }
};

const requestGateway = async (
    path,
    {
        method = 'GET',
        body
    } = {}
) => {
    const credentials = Buffer.from(
        `${smsConfig.smsgate.username}:` +
        smsConfig.smsgate.password,
        'utf8'
    ).toString('base64');

    let response;

    try {
        response = await fetch(
            `${smsConfig.smsgate.baseUrl}${path}`,
            {
                method,

                headers: {
                    Authorization: `Basic ${credentials}`,
                    'Content-Type': 'application/json',
                    Accept: 'application/json'
                },

                ...(body !== undefined
                    ? {
                        body: JSON.stringify(body)
                    }
                    : {}),

                redirect: 'error',

                signal: AbortSignal.timeout(
                    smsConfig.smsgate.timeoutMs
                )
            }
        );
    } catch {
        throw new AppError(
            'SMS gateway request could not be confirmed',
            503,
            'SMS_GATEWAY_UNAVAILABLE'
        );
    }

    if (!response.ok) {
        if (response.status === 404) {
            throw new AppError(
                'SMS gateway resource not found',
                404,
                'SMS_GATEWAY_NOT_FOUND'
            );
        }

        if (response.status === 409) {
            throw new AppError(
                'SMS gateway request conflict',
                409,
                'SMS_GATEWAY_CONFLICT'
            );
        }

        throw new AppError(
            'SMS gateway rejected the request',
            503,
            'SMS_GATEWAY_REQUEST_FAILED',
            {
                providerStatus: response.status
            }
        );
    }

    try {
        return await response.json();
    } catch {
        throw new AppError(
            'Invalid response from SMS gateway',
            503,
            'SMS_GATEWAY_INVALID_RESPONSE'
        );
    }
};

const sendSms = async ({
    phoneNumber,
    message,
    messageId = generateMessageId(),
    ttlSeconds = 3600,
    validUntil = null,
    submissionType = 'NOTIFICATION'
}) => {
    const normalizedPhoneNumber =
        normalizePhoneNumber(phoneNumber);

    validateMessageId(messageId);

    if (
        typeof message !== 'string' ||
        !message.trim()
    ) {
        throw new Error(
            'SMS message is required'
        );
    }

    if (
        !Number.isInteger(ttlSeconds) ||
        ttlSeconds < 1 ||
        ttlSeconds > 86400
    ) {
        throw new Error(
            'Invalid SMS message lifetime'
        );
    }

    if (
        validUntil !== null &&
        (
            !(validUntil instanceof Date) ||
            !Number.isFinite(
                validUntil.getTime()
            ) ||
            validUntil.getTime() <= Date.now()
        )
    ) {
        throw new Error(
            'Invalid SMS expiration time'
        );
    }

    if (
        smsConfig.provider === SMS_PROVIDERS.MOCK
    ) {
        console.log(
            `[SMS MOCK] Simulated submission: ${messageId}`
        );

        return {
            provider: SMS_PROVIDERS.MOCK,
            providerMessageId: messageId,
            state: 'Pending',
            simulated: true
        };
    }

    const [
        encryptedMessage,
        encryptedPhoneNumber
    ] = await Promise.all([
        encryptValue(message),
        encryptValue(normalizedPhoneNumber)
    ]);

    await smsRateLimitService
        .acquireSubmissionPermit(
            submissionType
        );
    if (
        validUntil !== null &&
        validUntil.getTime() <= Date.now()
    ) {
        throw new AppError(
            'SMS message has expired',
            400,
            'SMS_MESSAGE_EXPIRED'
        );
    }
    const result = await requestGateway(
        '/messages',
        {
            method: 'POST',

            body: {
                id: messageId,

                deviceId:
                    smsConfig.smsgate.deviceId,

                textMessage: {
                    text: encryptedMessage
                },

                phoneNumbers: [
                    encryptedPhoneNumber
                ],

                isEncrypted: true,

                withDeliveryReport: true,

                ...(validUntil !== null
                    ? {
                        validUntil:
                            validUntil.toISOString()
                    }
                    : {
                        ttl: ttlSeconds
                    })
            }
        }
    );

    if (
        !result?.id ||
        result.id !== messageId
    ) {
        throw new AppError(
            'Unexpected SMS gateway message ID',
            503,
            'SMS_GATEWAY_INVALID_RESPONSE'
        );
    }

    return {
        provider: SMS_PROVIDERS.SMSGATE,
        providerMessageId: result.id,
        state: result.state || 'Pending',
        simulated: false
    };
};

const getMessageStatus = async (messageId) => {
    validateMessageId(messageId);

    if (
        smsConfig.provider === SMS_PROVIDERS.MOCK
    ) {
        return {
            provider: SMS_PROVIDERS.MOCK,
            providerMessageId: messageId,
            state: 'Sent',
            simulated: true
        };
    }

    const result = await requestGateway(
        `/messages/${encodeURIComponent(messageId)}`
    );

    if (
        result?.id !== messageId ||
        !result.state
    ) {
        throw new AppError(
            'Invalid SMS gateway status response',
            503,
            'SMS_GATEWAY_INVALID_RESPONSE'
        );
    }

    return {
        provider: SMS_PROVIDERS.SMSGATE,
        providerMessageId: result.id,
        state: result.state,
        simulated: false
    };
};

const cancelMessage = async (messageId) => {
    validateMessageId(messageId);

    if (
        smsConfig.provider === SMS_PROVIDERS.MOCK
    ) {
        return {
            provider: SMS_PROVIDERS.MOCK,
            providerMessageId: messageId,
            state: 'Cancelled',
            simulated: true
        };
    }

    const result = await requestGateway(
        `/messages/${encodeURIComponent(messageId)}`,
        {
            method: 'DELETE'
        }
    );

    if (
        result?.id !== messageId ||
        typeof result.state !== 'string' ||
        !result.state.trim()
    ) {
        throw new AppError(
            'Invalid SMS gateway cancellation response',
            503,
            'SMS_GATEWAY_INVALID_RESPONSE'
        );
    }

    return {
        provider: SMS_PROVIDERS.SMSGATE,
        providerMessageId: messageId,
        state: result.state,
        simulated: false
    };
};

export default {
    sendSms,
    getMessageStatus,
    cancelMessage
};

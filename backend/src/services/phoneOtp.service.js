
import {
    randomInt,
    createHmac
} from 'node:crypto';

import { redisClient } from '../config/redis.js';

import otpConfig from '../config/otp.config.js';

import smsConfig, {
    SMS_PROVIDERS
} from '../config/sms.config.js';

import {
    normalizePhoneNumber
} from '../utils/phoneNumber.utils.js';

import smsProviderService
    from './smsProvider.service.js';

import AppError from '../utils/AppError.js';

const issueScript = `
    if redis.call('EXISTS', KEYS[2]) == 1 then
        return -1
    end

    local userRequests = tonumber(
        redis.call('GET', KEYS[3]) or '0'
    )

    local phoneRequests = tonumber(
        redis.call('GET', KEYS[4]) or '0'
    )

    local maxRequests = tonumber(ARGV[4])

    if userRequests >= maxRequests then
        return -2
    end

    if phoneRequests >= maxRequests then
        return -2
    end

    redis.call('HSET', KEYS[1],
        'digest', ARGV[1],
        'attempts', 0
    )

    redis.call(
        'EXPIRE',
        KEYS[1],
        tonumber(ARGV[2])
    )

    redis.call(
        'SET',
        KEYS[2],
        '1',
        'EX',
        tonumber(ARGV[3])
    )

    local userCount = redis.call(
        'INCR', KEYS[3]
    )

    if userCount == 1 then
        redis.call(
            'EXPIRE',
            KEYS[3],
            3600
        )
    end

    local phoneCount = redis.call(
        'INCR', KEYS[4]
    )

    if phoneCount == 1 then
        redis.call(
            'EXPIRE',
            KEYS[4],
            3600
        )
    end

    return 1
`;

const verifyScript = `
    if redis.call('EXISTS', KEYS[1]) == 0 then
        return -1
    end

    local attempts = tonumber(
        redis.call(
            'HGET', KEYS[1], 'attempts'
        ) or '0'
    )

    local maxAttempts = tonumber(ARGV[2])

    if attempts >= maxAttempts then
        return -2
    end

    local digest = redis.call(
        'HGET', KEYS[1], 'digest'
    )

    if digest == ARGV[1] then
        redis.call('DEL', KEYS[1])
        return 1
    end

    attempts = redis.call(
        'HINCRBY', KEYS[1], 'attempts', 1
    )

    if attempts >= maxAttempts then
        return -2
    end

    return 0
`;

const createDigest = (value) => {
    return createHmac(
        'sha256',
        otpConfig.secret
    )
        .update(value)
        .digest('hex');
};

const requireLiveProvider = () => {
    if (
        smsConfig.provider !==
        SMS_PROVIDERS.SMSGATE
    ) {
        throw new AppError(
            'Live phone verification is unavailable',
            503,
            'PHONE_VERIFICATION_UNAVAILABLE'
        );
    }
};

const normalizeUserId = (userId) => {
    if (
        typeof userId !== 'string' &&
        typeof userId !== 'bigint' &&
        !Number.isSafeInteger(userId)
    ) {
        throw new Error(
            'Invalid OTP user identifier'
        );
    }

    const id = String(userId);

    if (!/^[1-9]\d*$/.test(id)) {
        throw new Error(
            'Invalid OTP user identifier'
        );
    }

    return id;
};

const getUserPrefix = (userId) => {
    const identity = createDigest(
        JSON.stringify([
            'PHONE_OTP_USER',
            normalizeUserId(userId)
        ])
    );

    return `mise:otp:{phone-otp}:user:${identity}`;
};

const getChallenge = ({
    userId,
    sessionId,
    phoneNumber,
    challengeId
}) => {
    const id = normalizeUserId(userId);

    const normalizedSessionId =
        normalizeUserId(sessionId);

    if (
        typeof challengeId !== 'string' ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
            .test(challengeId)
    ) {
        throw new Error(
            'Invalid phone OTP challenge identifier'
        );
    }

    const normalizedPhone =
        normalizePhoneNumber(phoneNumber);

    const prefix = getUserPrefix(id);

    const phoneIdentity = createDigest(
        JSON.stringify([
            'PHONE_OTP_RECIPIENT',
            normalizedPhone
        ])
    );

    return {
        userId: id,

        sessionId: normalizedSessionId,

        challengeId,

        phoneNumber: normalizedPhone,

        challengeKey:
            `${prefix}:challenge`,

        cooldownKey:
            `${prefix}:cooldown`,

        requestsKey:
            `${prefix}:requests`,

        phoneRequestsKey:
            `mise:otp:{phone-otp}:recipient:${phoneIdentity}:requests`
    };
};

const hashCode = (
    challenge,
    code
) => {
    return createDigest(
        JSON.stringify([
            'PHONE_VERIFICATION',
            'SMSGATE',
            'CHALLENGE_BOUND_V2',
            challenge.userId,
            challenge.sessionId,
            challenge.phoneNumber,
            challenge.challengeId,
            code
        ])
    );
};

const generateCode = () => {
    return randomInt(0, 1000000)
        .toString()
        .padStart(6, '0');
};

const executeScript = async (
    script,
    keys,
    args = []
) => {
    try {
        if (!redisClient.isReady) {
            throw new Error(
                'Redis is not ready'
            );
        }

        return await redisClient.eval(
            script,
            {
                keys,

                arguments: args.map(String)
            }
        );
    } catch {
        throw new AppError(
            'Phone verification service unavailable',
            503,
            'PHONE_OTP_SERVICE_UNAVAILABLE'
        );
    }
};

const issueOtp = async ({
    userId,
    sessionId,
    phoneNumber,
    challengeId
}) => {
    requireLiveProvider();

    const challenge = getChallenge({
        userId,
        sessionId,
        phoneNumber,
        challengeId
    });

    const code = generateCode();

    const digest = hashCode(
        challenge,
        code
    );

    const issuedAt = Date.now();

    const result = await executeScript(
        issueScript,

        [
            challenge.challengeKey,
            challenge.cooldownKey,
            challenge.requestsKey,
            challenge.phoneRequestsKey
        ],

        [
            digest,
            otpConfig.ttlSeconds,
            otpConfig.cooldownSeconds,
            otpConfig.maxRequestsPerHour
        ]
    );

    if (result === -1) {
        throw new AppError(
            'Please wait before requesting another code',
            429,
            'PHONE_OTP_COOLDOWN'
        );
    }

    if (result === -2) {
        throw new AppError(
            'Too many verification code requests',
            429,
            'PHONE_OTP_REQUEST_LIMIT'
        );
    }

    if (result !== 1) {
        throw new Error(
            'Unexpected phone OTP issuance result'
        );
    }

    return {
        phoneNumber:
            challenge.phoneNumber,

        code,

        expiresAt:
            issuedAt +
            otpConfig.ttlSeconds * 1000,

        resendAt:
            issuedAt +
            otpConfig.cooldownSeconds * 1000
    };
};

const deliverOtp = async ({
    phoneNumber,
    code,
    expiresAt,
    resendAt
}) => {
    requireLiveProvider();

    const ttlSeconds = Math.floor(
        (expiresAt - Date.now()) / 1000
    );

    if (ttlSeconds < 1) {
        throw new AppError(
            'Verification code expired',
            400,
            'PHONE_OTP_EXPIRED'
        );
    }

    const expiresInMinutes =
        Math.ceil(ttlSeconds / 60);

    const message =
        `MISE verification code: ${code}. ` +
        `Valid for up to ${expiresInMinutes} minutes. ` +
        'Do not share this code with anyone.';

    const result =
        await smsProviderService.sendSms({
            phoneNumber,

            message,

            ttlSeconds,

            validUntil: new Date(expiresAt),

            submissionType: 'OTP'
        });

    if (
        result.simulated ||

        ['failed', 'cancelled', 'canceled']
            .includes(
                String(result.state).toLowerCase()
            )
    ) {
        throw new AppError(
            'Unable to send verification SMS',
            503,
            'PHONE_OTP_DELIVERY_FAILED'
        );
    }

    return {
        expiresInSeconds: Math.max(
            0,

            Math.floor(
                (expiresAt - Date.now()) / 1000
            )
        ),

        resendAfterSeconds: Math.max(
            0,

            Math.ceil(
                (resendAt - Date.now()) / 1000
            )
        )
    };
};

const verifyOtp = async ({
    userId,
    sessionId,
    phoneNumber,
    challengeId,
    code
}) => {
    requireLiveProvider();

    if (
        typeof code !== 'string' ||
        !/^\d{6}$/.test(code)
    ) {
        throw new AppError(
            'Invalid verification code',
            400,
            'INVALID_PHONE_OTP'
        );
    }

    const challenge = getChallenge({
        userId,
        sessionId,
        phoneNumber,
        challengeId
    });

    const digest = hashCode(
        challenge,
        code
    );

    const result = await executeScript(
        verifyScript,

        [
            challenge.challengeKey
        ],

        [
            digest,
            otpConfig.maxAttempts
        ]
    );

    if (result === -1) {
        throw new AppError(
            'Verification code expired or already used',
            400,
            'PHONE_OTP_EXPIRED'
        );
    }

    if (result === -2) {
        throw new AppError(
            'Maximum verification attempts reached',
            429,
            'PHONE_OTP_ATTEMPTS_EXCEEDED'
        );
    }

    if (result === 0) {
        throw new AppError(
            'Invalid verification code',
            400,
            'INVALID_PHONE_OTP'
        );
    }

    if (result !== 1) {
        throw new Error(
            'Unexpected phone OTP verification result'
        );
    }

    return true;
};

const cancelOtp = async (userId) => {
    const challengeKey =
        `${getUserPrefix(userId)}:challenge`;

    await executeScript(
        `return redis.call('DEL', KEYS[1])`,

        [
            challengeKey
        ]
    );
};

export default {
    issueOtp,
    deliverOtp,
    verifyOtp,
    cancelOtp
};

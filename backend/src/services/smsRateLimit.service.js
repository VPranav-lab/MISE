
import {
    createHash,
    randomUUID
} from 'node:crypto';

import { redisClient } from '../config/redis.js';

import smsConfig from '../config/sms.config.js';

import notificationConfig
    from '../config/notification.config.js';

import AppError from '../utils/AppError.js';

const rateLimitScript = `
    local time = redis.call('TIME')

    local now =
        tonumber(time[1]) * 1000 +
        math.floor(tonumber(time[2]) / 1000)

    local minuteLimit = tonumber(ARGV[1])
    local hourLimit = tonumber(ARGV[2])

    redis.call(
        'ZREMRANGEBYSCORE',
        KEYS[1],
        '-inf',
        now - 3600000
    )

    local hourCount = redis.call(
        'ZCARD',
        KEYS[1]
    )

    local minuteCount = redis.call(
        'ZCOUNT',
        KEYS[1],
        '(' .. tostring(now - 60000),
        '+inf'
    )

    if hourCount >= hourLimit then
        return 0
    end

    if minuteCount >= minuteLimit then
        return 0
    end

    redis.call(
        'ZADD',
        KEYS[1],
        now,
        ARGV[3]
    )

    redis.call(
        'PEXPIRE',
        KEYS[1],
        3600000
    )

    return 1
`;

const getGatewayKey = () => {
    const deviceHash = createHash('sha256')
        .update(smsConfig.smsgate.deviceId)
        .digest('hex');

    return `mise:sms:outbound:${deviceHash}`;
};

const acquireSubmissionPermit = async (
    submissionType = 'NOTIFICATION'
) => {
    if (
        !['OTP', 'NOTIFICATION']
            .includes(submissionType)
    ) {
        throw new Error(
            'Invalid SMS submission type'
        );
    }

    const isOtp = submissionType === 'OTP';

    const minuteLimit =
        notificationConfig.gatewayMaxPerMinute -
        (
            isOtp
                ? 0
                : notificationConfig
                    .gatewayOtpReservePerMinute
        );

    const hourLimit =
        notificationConfig.gatewayMaxPerHour -
        (
            isOtp
                ? 0
                : notificationConfig
                    .gatewayOtpReservePerHour
        );

    let result;

    try {
        if (!redisClient.isReady) {
            throw new Error(
                'Redis is not ready'
            );
        }

        result = await redisClient.eval(
            rateLimitScript,
            {
                keys: [
                    getGatewayKey()
                ],

                arguments: [
                    String(minuteLimit),
                    String(hourLimit),
                    randomUUID()
                ]
            }
        );
    } catch {
        throw new AppError(
            'SMS sending temporarily unavailable',
            503,
            'SMS_GATEWAY_LIMIT_UNAVAILABLE'
        );
    }

    if (result === 0) {
        throw new AppError(
            'SMS sending limit reached. Please try again later.',
            429,
            'SMS_GATEWAY_RATE_LIMIT'
        );
    }

    if (result !== 1) {
        throw new AppError(
            'SMS sending temporarily unavailable',
            503,
            'SMS_GATEWAY_LIMIT_UNAVAILABLE'
        );
    }
};

export default {
    acquireSubmissionPermit
};

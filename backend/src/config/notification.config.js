
import 'dotenv/config';

const getInteger = (name, fallback, min, max) => {
    const value = Number(
        process.env[name] ?? fallback
    );

    if (
        !Number.isInteger(value) ||
        value < min ||
        value > max
    ) {
        throw new Error(
            `Invalid environment variable: ${name}`
        );
    }

    return value;
};

const enabledValue =
    process.env.NOTIFICATION_JOB_ENABLED ?? 'false';

if (!['true', 'false'].includes(enabledValue)) {
    throw new Error(
        'Invalid NOTIFICATION_JOB_ENABLED'
    );
}

const gatewayMaxPerMinute = getInteger(
    'SMS_GATEWAY_MAX_PER_MINUTE',
    5,
    1,
    30
);

const gatewayMaxPerHour = getInteger(
    'SMS_GATEWAY_MAX_PER_HOUR',
    30,
    1,
    300
);

const gatewayOtpReservePerMinute = getInteger(
    'SMS_GATEWAY_OTP_RESERVE_PER_MINUTE',
    1,
    0,
    gatewayMaxPerMinute - 1
);

const gatewayOtpReservePerHour = getInteger(
    'SMS_GATEWAY_OTP_RESERVE_PER_HOUR',
    5,
    0,
    gatewayMaxPerHour - 1
);

const notificationConfig = Object.freeze({
    enabled: enabledValue === 'true',

    scanIntervalMs: getInteger(
        'NOTIFICATION_SCAN_INTERVAL_MS',
        60000,
        10000,
        3600000
    ),

    deliveryIntervalMs: getInteger(
        'NOTIFICATION_DELIVERY_INTERVAL_MS',
        15000,
        5000,
        300000
    ),

    workspaceBatchSize: getInteger(
        'NOTIFICATION_WORKSPACE_BATCH_SIZE',
        25,
        1,
        100
    ),

    deliveryBatchSize: getInteger(
        'NOTIFICATION_DELIVERY_BATCH_SIZE',
        10,
        1,
        100
    ),

    gatewayMaxPerMinute,
    gatewayMaxPerHour,
    gatewayOtpReservePerMinute,
    gatewayOtpReservePerHour
});

export default notificationConfig;

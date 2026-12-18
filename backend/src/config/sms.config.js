import 'dotenv/config';

export const SMS_PROVIDERS = Object.freeze({
    MOCK: 'mock',
    SMSGATE: 'smsgate'
});

const provider =
    process.env.SMS_PROVIDER || SMS_PROVIDERS.MOCK;

if (!Object.values(SMS_PROVIDERS).includes(provider)) {
    throw new Error('Invalid SMS_PROVIDER');
}

if (
    provider === SMS_PROVIDERS.MOCK &&
    !['development', 'test'].includes(process.env.NODE_ENV)
) {
    throw new Error(
        'Mock SMS provider is restricted to development and testing'
    );
}

const getInteger = (name, fallback, min, max) => {
    const value = Number(process.env[name] || fallback);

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

if (provider === SMS_PROVIDERS.SMSGATE) {
    const requiredVariables = [
        'SMSGATE_USERNAME',
        'SMSGATE_PASSWORD',
        'SMSGATE_DEVICE_ID',
        'SMSGATE_ENCRYPTION_PASSPHRASE'
    ];

    for (const variable of requiredVariables) {
        if (!process.env[variable]) {
            throw new Error(
                `Missing environment variable: ${variable}`
            );
        }
    }

    if (
        !/^[a-fA-F0-9]{64}$/.test(
            process.env.SMSGATE_ENCRYPTION_PASSPHRASE
        )
    ) {
        throw new Error(
            'Invalid SMSGate encryption passphrase'
        );
    }
}

const smsConfig = Object.freeze({
    provider,

    smsgate: Object.freeze({
        baseUrl:
            'https://api.sms-gate.app/3rdparty/v1',

        username:
            process.env.SMSGATE_USERNAME || '',

        password:
            process.env.SMSGATE_PASSWORD || '',

        deviceId:
            process.env.SMSGATE_DEVICE_ID || '',

        encryptionPassphrase:
            process.env.SMSGATE_ENCRYPTION_PASSPHRASE || '',

        timeoutMs: getInteger(
            'SMSGATE_TIMEOUT_MS',
            15000,
            1000,
            60000
        ),

        encryptionIterations: getInteger(
            'SMSGATE_ENCRYPTION_ITERATIONS',
            1400000,
            75000,
            2000000
        )
    })
});

export default smsConfig;
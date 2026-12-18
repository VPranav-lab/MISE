import AppError from './AppError.js';

const E164_PATTERN = /^\+[1-9]\d{1,14}$/;

export const isValidPhoneNumber = (phoneNumber) => {
    return (
        typeof phoneNumber === 'string' &&
        E164_PATTERN.test(phoneNumber)
    );
};

export const normalizePhoneNumber = (phoneNumber) => {
    if (typeof phoneNumber !== 'string') {
        throw new AppError(
            'Phone number is required',
            400,
            'INVALID_PHONE_NUMBER'
        );
    }

    const normalized = phoneNumber.trim();

    if (!isValidPhoneNumber(normalized)) {
        throw new AppError(
            'Phone number must use international E.164 format',
            400,
            'INVALID_PHONE_NUMBER'
        );
    }

    return normalized;
};

export const maskPhoneNumber = (phoneNumber) => {
    if (!isValidPhoneNumber(phoneNumber)) {
        return null;
    }

    const visibleDigits = Math.min(
        4,
        phoneNumber.length - 2
    );

    return (
        '+' +
        '*'.repeat(
            phoneNumber.length - 1 - visibleDigits
        ) +
        phoneNumber.slice(-visibleDigits)
    );
};
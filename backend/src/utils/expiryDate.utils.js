
import {
    EXPIRING_SOON_DAYS
} from '../config/pantry.config.js';

const MILLISECONDS_PER_DAY = 86400000;

export const isValidDateOnly = (value) => {
    if (
        typeof value !== 'string' ||
        !/^\d{4}-\d{2}-\d{2}$/.test(value)
    ) {
        return false;
    }

    const [year, month, day] = value
        .split('-')
        .map(Number);

    if (
        year < 1000 ||
        year > 9999 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31
    ) {
        return false;
    }

    const date = new Date(
        Date.UTC(year, month - 1, day)
    );

    return (
        date.getUTCFullYear() === year &&
        date.getUTCMonth() === month - 1 &&
        date.getUTCDate() === day
    );
};

export const getWorkspaceToday = (
    timezone,
    now = new Date()
) => {
    const formatter = new Intl.DateTimeFormat(
        'en-CA',
        {
            timeZone: timezone,
            calendar: 'gregory',
            numberingSystem: 'latn',
            year: 'numeric',
            month: '2-digit',
            day: '2-digit'
        }
    );

    const parts = formatter.formatToParts(now);

    const values = Object.fromEntries(
        parts.map(({ type, value }) => [
            type,
            value
        ])
    );

    return `${values.year}-${values.month}-${values.day}`;
};

const toCalendarDay = (value) => {
    if (!isValidDateOnly(value)) {
        throw new TypeError('Invalid calendar date');
    }

    const [year, month, day] = value
        .split('-')
        .map(Number);

    return Date.UTC(year, month - 1, day) /
        MILLISECONDS_PER_DAY;
};

export const daysUntilExpiry = (
    expiryDate,
    timezone,
    now = new Date()
) => {
    if (expiryDate === null || expiryDate === undefined) {
        return null;
    }

    const today = getWorkspaceToday(
        timezone,
        now
    );

    return toCalendarDay(expiryDate) -
        toCalendarDay(today);
};

export const getExpiryStatus = (
    expiryDate,
    timezone,
    now = new Date()
) => {
    const days = daysUntilExpiry(
        expiryDate,
        timezone,
        now
    );

    if (days === null) {
        return 'NO_EXPIRY_DATE';
    }

    if (days < 0) {
        return 'EXPIRED';
    }

    if (days === 0) {
        return 'EXPIRES_TODAY';
    }

    if (days <= EXPIRING_SOON_DAYS) {
        return 'EXPIRING_SOON';
    }

    return 'FRESH';
};

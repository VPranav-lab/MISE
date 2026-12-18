import pantryConsumptionHistoryRepository
    from '../repositories/pantryConsumptionHistory.repository.js';

import {
    normalizeQuantity,
    toScaledQuantity,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';

import {
    getWorkspaceToday,
    isValidDateOnly
} from '../utils/expiryDate.utils.js';

import {
    startOfLocalDate
} from '../utils/monthlyPlanCalendar.utils.js';

const CONSUMPTION_TYPES = Object.freeze({
    PARTIAL: 'PARTIAL',
    COMPLETE: 'COMPLETE'
});

const recordConsumption = async (
    {
        workspaceId,
        userId,
        itemId,
        quantity,
        consumptionType
    },
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    if (
        workspaceId == null ||
        userId == null ||
        itemId == null
    ) {
        throw new Error(
            'Workspace, user and pantry item are required'
        );
    }

    if (
        !Object.values(CONSUMPTION_TYPES).includes(
            consumptionType
        )
    ) {
        throw new Error('Invalid consumption type');
    }

    const productSnapshot =
        await pantryConsumptionHistoryRepository
            .findProductSnapshot(
                workspaceId,
                itemId,
                transaction
            );

    if (!productSnapshot) {
        throw new Error(
            'Unable to retrieve pantry product snapshot'
        );
    }

    if (
        !productSnapshot.itemName ||
        !productSnapshot.productKey
    ) {
        throw new Error(
            'Invalid pantry product snapshot'
        );
    }

    if (
        !isQuantityCompatibleWithUnit(
            quantity,
            productSnapshot.unit
        )
    ) {
        throw new Error(
            'Consumption quantity is incompatible with the measurement unit'
        );
    }

    const normalizedQuantity =
        normalizeQuantity(quantity);

    if (
        toScaledQuantity(normalizedQuantity) <= 0n
    ) {
        throw new Error(
            'Consumption quantity must be greater than zero'
        );
    }

    return pantryConsumptionHistoryRepository.create(
        workspaceId,
        {
            pantryItemId: productSnapshot.pantryItemId,
            userId,
            itemName: productSnapshot.itemName,
            productKey: productSnapshot.productKey,
            quantity: normalizedQuantity,
            unit: productSnapshot.unit,
            consumptionType,
            consumedAt: new Date()
        },
        transaction
    );
};

const shiftCalendarDate = (date, offset) => {
    if (!isValidDateOnly(date)) {
        throw new Error('Invalid calendar date');
    }

    const value = new Date(
        `${date}T00:00:00.000Z`
    );

    value.setUTCDate(
        value.getUTCDate() + offset
    );

    return value.toISOString().slice(0, 10);
};

const getLocalDateBoundary = (
    date,
    timezone
) => {
    const [year, month, day] =
        date.split('-').map(Number);

    return startOfLocalDate(
        year,
        month,
        day,
        timezone
    );
};

const getDailySummary = async (
    {
        workspaceId,
        timezone,
        reportingDate,
        now = new Date()
    },
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    if (workspaceId == null || !timezone) {
        throw new Error(
            'Workspace and timezone are required'
        );
    }

    const today = getWorkspaceToday(
        timezone,
        now
    );

    const date = reportingDate ??
        shiftCalendarDate(today, -1);

    if (!isValidDateOnly(date)) {
        throw new Error(
            'Invalid consumption reporting date'
        );
    }

    if (date >= today) {
        throw new Error(
            'Consumption reporting date must be a completed calendar day'
        );
    }

    const nextDate =
        shiftCalendarDate(date, 1);

    const startAt =
        getLocalDateBoundary(
            date,
            timezone
        );

    const endAt =
        getLocalDateBoundary(
            nextDate,
            timezone
        );

    const items =
        await pantryConsumptionHistoryRepository
            .aggregateByWorkspaceAndPeriod(
                workspaceId,
                startAt,
                endAt,
                transaction
            );

    return {
        workspaceId: String(workspaceId),
        timezone,
        reportingDate: date,
        startAt: startAt.toISOString(),
        endAt: endAt.toISOString(),
        totalProductCount: items.length,
        items
    };
};

export default {
    recordConsumption,
    getDailySummary
};
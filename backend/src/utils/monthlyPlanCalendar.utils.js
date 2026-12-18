import {
    getWorkspaceToday
} from './expiryDate.utils.js';

import {
    MONTHLY_PLAN_DEADLINE_DAY,
    MONTHLY_PLAN_HISTORY_MONTHS,
    MONTHLY_PLAN_FUTURE_MONTHS,
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

const DAY_MS = 86400000;

const toMonthIndex = ({ year, month }) => {
    return year * 12 + month - 1;
};

const fromMonthIndex = (index) => ({
    year: Math.floor(index / 12),
    month: index % 12 + 1
});

const assertPeriod = ({ year, month }) => {
    if (
        !Number.isInteger(year) ||
        year < 1000 ||
        year > 9999 ||
        !Number.isInteger(month) ||
        month < 1 ||
        month > 12
    ) {
        throw new RangeError(
            'Invalid monthly plan period'
        );
    }
};

export const getCurrentMonthlyPeriod = (
    timezone,
    now = new Date()
) => {
    const [year, month] =
        getWorkspaceToday(timezone, now)
            .split('-')
            .map(Number);

    return {
        year,
        month
    };
};

export const getMonthlyPlanWindow = (
    timezone,
    now = new Date()
) => {
    const current = toMonthIndex(
        getCurrentMonthlyPeriod(timezone, now)
    );

    return Array.from(
        {
            length:
                MONTHLY_PLAN_HISTORY_MONTHS +
                1 +
                MONTHLY_PLAN_FUTURE_MONTHS
        },
        (_, index) => {
            const offset =
                index - MONTHLY_PLAN_HISTORY_MONTHS;

            return {
                ...fromMonthIndex(current + offset),
                relation:
                    offset < 0
                        ? 'HISTORY'
                        : offset === 0
                            ? 'CURRENT'
                            : 'FUTURE'
            };
        }
    );
};

export const isMonthlyPeriodInWindow = (
    period,
    timezone,
    now = new Date()
) => {
    assertPeriod(period);

    const difference =
        toMonthIndex(period) -
        toMonthIndex(
            getCurrentMonthlyPeriod(timezone, now)
        );

    return (
        difference >= -MONTHLY_PLAN_HISTORY_MONTHS &&
        difference <= MONTHLY_PLAN_FUTURE_MONTHS
    );
};

export const startOfLocalDate = (
    year,
    month,
    day,
    timezone
) => {
    const target =
        `${year}-${String(month).padStart(2, '0')}` +
        `-${String(day).padStart(2, '0')}`;

    const utc = Date.UTC(
        year,
        month - 1,
        day
    );

    let lower = utc - 2 * DAY_MS;
    let upper = utc + 2 * DAY_MS;

    while (upper - lower > 1) {
        const middle = Math.floor(
            (lower + upper) / 2
        );

        if (
            getWorkspaceToday(
                timezone,
                new Date(middle)
            ) < target
        ) {
            lower = middle;
        } else {
            upper = middle;
        }
    }

    return new Date(upper);
};

export const getMonthlyPlanDeadline = (
    period,
    timezone
) => {
    assertPeriod(period);

    return startOfLocalDate(
        period.year,
        period.month,
        MONTHLY_PLAN_DEADLINE_DAY + 1,
        timezone
    );
};

export const getPreviousMonthlyPeriod = (
    period
) => {
    assertPeriod(period);

    return fromMonthIndex(
        toMonthIndex(period) - 1
    );
};

export const getNextMonthlyPeriod = (
    period
) => {
    assertPeriod(period);

    return fromMonthIndex(
        toMonthIndex(period) + 1
    );
};

export const getMonthlyPlanActivationAt = (
    period,
    timezone,
    previousDeadlineAt = null
) => {
    const previous =
        getPreviousMonthlyPeriod(period);

    if (previousDeadlineAt != null) {
        return new Date(previousDeadlineAt);
    }

    return startOfLocalDate(
        previous.year,
        previous.month,
        MONTHLY_PLAN_DEADLINE_DAY + 1,
        timezone
    );
};

export const getEffectiveMonthlyPlanStatus = (
    plan,
    now = new Date(),
    previousDeadlineAt = null
) => {
    if (
        plan.status === MONTHLY_PLAN_STATUSES.CLOSED
    ) {
        return MONTHLY_PLAN_STATUSES.CLOSED;
    }

    const period = {
        year: Number(plan.planYear),
        month: Number(plan.planMonth)
    };

    assertPeriod(period);

    if (
        now.getTime() >=
        new Date(plan.deadlineAt).getTime()
    ) {
        return MONTHLY_PLAN_STATUSES.CLOSED;
    }

    const activationAt =
        getMonthlyPlanActivationAt(
            period,
            plan.planTimezone,
            previousDeadlineAt
        );

    return now.getTime() < activationAt.getTime()
        ? MONTHLY_PLAN_STATUSES.PLANNING
        : MONTHLY_PLAN_STATUSES.ACTIVE;
};
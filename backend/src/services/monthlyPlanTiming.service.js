import monthlyPlanRepository
    from '../repositories/monthlyPlan.repository.js';

import {
    getPreviousMonthlyPeriod,
    getEffectiveMonthlyPlanStatus
} from '../utils/monthlyPlanCalendar.utils.js';

import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

const resolveEffectiveStatus = async (
    workspaceId,
    plan,
    now,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    if (
        plan.status === MONTHLY_PLAN_STATUSES.CLOSED ||
        now.getTime() >=
        new Date(plan.deadlineAt).getTime()
    ) {
        return MONTHLY_PLAN_STATUSES.CLOSED;
    }

    const previousPeriod =
        getPreviousMonthlyPeriod({
            year: Number(plan.planYear),
            month: Number(plan.planMonth)
        });

    const previousPlan =
        await monthlyPlanRepository.findByPeriodForUpdate(
            workspaceId,
            previousPeriod.year,
            previousPeriod.month,
            transaction
        );

    return getEffectiveMonthlyPlanStatus(
        plan,
        now,
        previousPlan?.deadlineAt ?? null
    );
};

export default {
    resolveEffectiveStatus
};
import monthlyPlanRepository
    from '../repositories/monthlyPlan.repository.js';

import monthlyPlanItemRepository
    from '../repositories/monthlyPlanItem.repository.js';

import shoppingItemRepository
    from '../repositories/shoppingItem.repository.js';

import monthlyPlanTimingService
    from './monthlyPlanTiming.service.js';

import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES,
    PENDING_SHOPPING_STATUSES
} from '../config/shopping.config.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const assertAffectedRow = (
    affectedRows,
    message
) => {
    if (affectedRows !== 1) {
        throw new Error(message);
    }
};

const assertMonthlyItemState = (
    monthlyItem,
    shoppingItem
) => {
    if (!shoppingItem) {
        throw new Error(
            'Monthly requirement has no linked shopping task'
        );
    }

    if (monthlyItem.statusAtClosure != null) {
        throw new Error(
            'Monthly requirement already contains a closure snapshot'
        );
    }

    if (
        shoppingItem.activeList !==
            SHOPPING_LISTS.MONTHLY ||
        shoppingItem.source !==
            SHOPPING_SOURCES.MANUAL ||
        shoppingItem.rolledOverAt != null
    ) {
        throw new Error(
            'Monthly shopping task is in an invalid rollover state'
        );
    }

    if (
        !PENDING_SHOPPING_STATUSES.includes(
            shoppingItem.status
        ) &&
        shoppingItem.status !==
            SHOPPING_STATUSES.RESTOCKED
    ) {
        throw new Error(
            'Monthly shopping task has an invalid lifecycle status'
        );
    }
};

const closePlan = async (
    workspaceId,
    plan,
    now,
    transaction
) => {
    requireTransaction(transaction);

    if (
        plan.status === MONTHLY_PLAN_STATUSES.CLOSED ||
        now.getTime() <
            new Date(plan.deadlineAt).getTime()
    ) {
        throw new Error(
            'Monthly plan is not eligible for closure'
        );
    }

    const monthlyItems =
        await monthlyPlanItemRepository.findAllForUpdate(
            workspaceId,
            plan.id,
            transaction
        );

    const summary = {
        planId: String(plan.id),
        year: Number(plan.planYear),
        month: Number(plan.planMonth),
        deadlineAt: plan.deadlineAt,
        closedAt: now,
        totalItems: monthlyItems.length,
        rolledOverCount: 0,
        restockedCount: 0,
        toBuyRolledOverCount: 0,
        claimedRolledOverCount: 0,
        purchasedRolledOverCount: 0
    };

    for (const monthlyItem of monthlyItems) {
        const shoppingItem =
            await monthlyPlanItemRepository
                .findShoppingItemForUpdate(
                    workspaceId,
                    monthlyItem.id,
                    transaction
                );

        assertMonthlyItemState(
            monthlyItem,
            shoppingItem
        );

        const [snapshotCount] =
            await monthlyPlanItemRepository
                .saveClosureSnapshot(
                    workspaceId,
                    plan.id,
                    monthlyItem.id,
                    shoppingItem,
                    transaction
                );

        assertAffectedRow(
            snapshotCount,
            'Monthly closure snapshot could not be saved'
        );

        if (
            shoppingItem.status ===
            SHOPPING_STATUSES.RESTOCKED
        ) {
            summary.restockedCount++;
            continue;
        }

        const [rolloverCount] =
            await shoppingItemRepository
                .rollOverMonthlyItem(
                    workspaceId,
                    shoppingItem.id,
                    monthlyItem.id,
                    shoppingItem.status,
                    now,
                    transaction
                );

        assertAffectedRow(
            rolloverCount,
            'Monthly shopping task could not be rolled over'
        );

        summary.rolledOverCount++;

        switch (shoppingItem.status) {
            case SHOPPING_STATUSES.TO_BUY:
                summary.toBuyRolledOverCount++;
                break;

            case SHOPPING_STATUSES.CLAIMED:
                summary.claimedRolledOverCount++;
                break;

            case SHOPPING_STATUSES
                .PURCHASED_AWAITING_PANTRY:
                summary.purchasedRolledOverCount++;
                break;
        }
    }

    const [closedCount] =
        await monthlyPlanRepository.markClosed(
            workspaceId,
            plan.id,
            now,
            transaction
        );

    assertAffectedRow(
        closedCount,
        'Monthly plan could not be marked as closed'
    );

    return summary;
};

const activateEligiblePlans = async (
    workspaceId,
    now,
    transaction
) => {
    requireTransaction(transaction);

    const planningRecords =
        await monthlyPlanRepository.findPlanningForUpdate(
            workspaceId,
            now,
            transaction
        );

    const activatedPlans = [];

    for (const plan of planningRecords) {
        const status =
            await monthlyPlanTimingService
                .resolveEffectiveStatus(
                    workspaceId,
                    plan,
                    now,
                    transaction
                );

        if (
            status !== MONTHLY_PLAN_STATUSES.ACTIVE
        ) {
            continue;
        }

        const [activatedCount] =
            await monthlyPlanRepository.markActive(
                workspaceId,
                plan.id,
                now,
                transaction
            );

        assertAffectedRow(
            activatedCount,
            'Monthly plan could not be activated'
        );

        activatedPlans.push({
            planId: String(plan.id),
            year: Number(plan.planYear),
            month: Number(plan.planMonth),
            status: MONTHLY_PLAN_STATUSES.ACTIVE
        });
    }

    return activatedPlans;
};

const processWorkspacePlansInTransaction = async (
    workspaceId,
    transaction,
    now = new Date()
) => {
    requireTransaction(transaction);

    const expiredPlans =
        await monthlyPlanRepository.findExpiredForUpdate(
            workspaceId,
            now,
            transaction
        );

    const closedPlans = [];

    for (const plan of expiredPlans) {
        const result = await closePlan(
            workspaceId,
            plan,
            now,
            transaction
        );

        closedPlans.push(result);
    }

    const activatedPlans =
        await activateEligiblePlans(
            workspaceId,
            now,
            transaction
        );

    return {
        workspaceId: String(workspaceId),
        processedAt: now,
        closedPlanCount: closedPlans.length,
        activatedPlanCount: activatedPlans.length,
        rolledOverItemCount: closedPlans.reduce(
            (total, plan) =>
                total + plan.rolledOverCount,
            0
        ),
        closedPlans,
        activatedPlans
    };
};

export default {
    processWorkspacePlansInTransaction
};
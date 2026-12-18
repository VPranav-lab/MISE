import { Transaction } from 'sequelize';

import { sequelize } from '../config/database.js';

import workspaceRepository
    from '../repositories/workspace.repository.js';

import monthlyPlanRepository
    from '../repositories/monthlyPlan.repository.js';

import monthlyPlanItemRepository
    from '../repositories/monthlyPlanItem.repository.js';

import pantryConsumptionService
    from './pantryConsumption.service.js';

import notificationRecipientService
    from './notificationRecipient.service.js';

import notificationEventService, {
    NOTIFICATION_EVENT_TYPES
} from './notificationEvent.service.js';

import {
    getWorkspaceToday
} from '../utils/expiryDate.utils.js';

import {
    startOfLocalDate
} from '../utils/monthlyPlanCalendar.utils.js';

import {
    formatDailyConsumptionMessage,
    formatMonthlyShoppingMessage
} from '../utils/smsMessage.utils.js';

const DAY_MS = 24 * 60 * 60 * 1000;

const CATCH_UP_WINDOW_MS =
    6 * 60 * 60 * 1000;

const EVENT_LIFETIME_MS =
    24 * 60 * 60 * 1000;

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error(
            'Transaction is required'
        );
    }
};

const shiftCalendarDate = (
    date,
    days
) => {
    const [year, month, day] =
        date.split('-').map(Number);

    const shifted = new Date(
        Date.UTC(year, month - 1, day) +
        days * DAY_MS
    );

    return shifted.toISOString().slice(0, 10);
};

const getReportingBoundary = (
    timezone,
    now
) => {
    const today = getWorkspaceToday(
        timezone,
        now
    );

    const [year, month, day] =
        today.split('-').map(Number);

    const dueAt = startOfLocalDate(
        year,
        month,
        day,
        timezone
    );

    const elapsed =
        now.getTime() - dueAt.getTime();

    return {
        today,
        year,
        month,
        day,
        dueAt,

        withinCatchUpWindow:
            elapsed >= 0 &&
            elapsed < CATCH_UP_WINDOW_MS
    };
};

const normalizeConsumptionItems = (
    items
) => {
    if (!Array.isArray(items)) {
        throw new Error(
            'Invalid consumption summary items'
        );
    }

    return items.map((item) => {
        const itemName =
            item.itemName ?? item.name;

        const quantity =
            item.totalQuantity ?? item.quantity;

        if (
            typeof itemName !== 'string' ||
            !itemName.trim() ||
            quantity == null ||
            !item.unit
        ) {
            throw new Error(
                'Invalid consumption summary item'
            );
        }

        return {
            itemName,
            quantity: String(quantity),
            unit: item.unit
        };
    });
};

const queueDailyConsumption = async (
    workspace,
    context,
    boundary,
    transaction,
    now
) => {
    requireTransaction(transaction);

    const reportingDate = shiftCalendarDate(
        boundary.today,
        -1
    );

    const eventType =
        NOTIFICATION_EVENT_TYPES.DAILY_CONSUMPTION;

    const identity =
        `daily:${reportingDate}`;

    const existing =
        await notificationEventService
            .findExistingEvent(
                workspace.id,
                eventType,
                identity,
                transaction
            );

    if (existing) {
        return {
            created: false,
            reason: 'ALREADY_PROCESSED',
            reportingDate
        };
    }

    const summary =
        await pantryConsumptionService
            .getDailySummary(
                {
                    workspaceId: workspace.id,
                    timezone: workspace.timezone,
                    reportingDate,
                    now
                },
                transaction
            );

    const items = normalizeConsumptionItems(
        summary.items
    );

    const hasConsumption =
        items.length > 0;

    const message = hasConsumption
        ? formatDailyConsumptionMessage(
            context,
            {
                reportingDate,
                items
            }
        )
        : `No consumption recorded for ${reportingDate}.`;

    const event =
        await notificationEventService.queueEvent(
            {
                ...context,

                recipients: hasConsumption
                    ? context.recipients
                    : []
            },

            {
                eventType,
                identity,

                alertId: null,

                reportingDate,

                message,

                expiresAt: new Date(
                    boundary.dueAt.getTime() +
                    EVENT_LIFETIME_MS
                )
            },

            transaction,
            now
        );

    return {
        ...event,
        reportingDate,
        totalProductCount: items.length,
        empty: !hasConsumption
    };
};

const getMonthlySummaryItems = async (
    workspaceId,
    year,
    month,
    transaction
) => {
    requireTransaction(transaction);

    const plan =
        await monthlyPlanRepository
            .findByPeriodForUpdate(
                workspaceId,
                year,
                month,
                transaction
            );

    if (!plan) {
        return [];
    }

    const records =
        await monthlyPlanItemRepository
            .findAllWithDetails(
                workspaceId,
                plan.id,
                transaction
            );

    return records.map((item) => {
        const shoppingItem =
            item.shoppingItem;

        if (
            !shoppingItem ||
            String(shoppingItem.workspaceId) !==
                String(workspaceId)
        ) {
            throw new Error(
                'Invalid linked monthly shopping item'
            );
        }

        const status =
            plan.status === 'CLOSED'
                ? item.statusAtClosure
                : shoppingItem.status;

        if (
            ![
                'TO_BUY',
                'CLAIMED',
                'PURCHASED_AWAITING_PANTRY',
                'RESTOCKED'
            ].includes(status)
        ) {
            throw new Error(
                'Invalid monthly shopping status'
            );
        }

        if (
            !['ESSENTIAL', 'OPTIONAL']
                .includes(item.priority)
        ) {
            throw new Error(
                'Invalid monthly shopping priority'
            );
        }

        return {
            name: item.name,

            quantity: String(
                item.quantity
            ),

            unit: item.unit,
            priority: item.priority,
            status
        };
    });
};

const queueMonthlyShopping = async (
    workspace,
    context,
    boundary,
    transaction,
    now
) => {
    requireTransaction(transaction);

    if (boundary.day !== 1) {
        return {
            created: false,
            reason: 'NOT_MONTHLY_BOUNDARY'
        };
    }

    const {
        year,
        month
    } = boundary;

    const monthKey =
        `${year}-${String(month).padStart(2, '0')}`;

    const reportingDate =
        `${monthKey}-01`;

    const eventType =
        NOTIFICATION_EVENT_TYPES.MONTHLY_SHOPPING;

    const identity =
        `monthly:${monthKey}`;

    const existing =
        await notificationEventService
            .findExistingEvent(
                workspace.id,
                eventType,
                identity,
                transaction
            );

    if (existing) {
        return {
            created: false,
            reason: 'ALREADY_PROCESSED',
            reportingDate
        };
    }

    const items =
        await getMonthlySummaryItems(
            workspace.id,
            year,
            month,
            transaction
        );

    const hasPlannedItems =
        items.length > 0;

    const message = hasPlannedItems
        ? formatMonthlyShoppingMessage(
            context,
            {
                year,
                month,
                items
            }
        )
        : `No Monthly Shopping items planned for ${monthKey}.`;

    const event =
        await notificationEventService.queueEvent(
            {
                ...context,

                recipients: hasPlannedItems
                    ? context.recipients
                    : []
            },

            {
                eventType,
                identity,

                alertId: null,

                reportingDate,

                message,

                expiresAt: new Date(
                    boundary.dueAt.getTime() +
                    EVENT_LIFETIME_MS
                )
            },

            transaction,
            now
        );

    return {
        ...event,
        reportingDate,
        totalPlannedItems: items.length,
        empty: !hasPlannedItems
    };
};

const processWorkspaceSummary = async (
    workspaceId,
    category
) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS
                    .READ_COMMITTED
        },

        async (transaction) => {
            const workspace =
                await workspaceRepository
                    .findByIdForUpdate(
                        workspaceId,
                        transaction
                    );

            if (!workspace) {
                return {
                    created: false,
                    reason: 'WORKSPACE_NOT_FOUND'
                };
            }

            const now = new Date();

            const boundary = getReportingBoundary(
                workspace.timezone,
                now
            );

            if (!boundary.withinCatchUpWindow) {
                return {
                    created: false,
                    reason: 'OUTSIDE_CATCH_UP_WINDOW'
                };
            }

            if (
                workspace.createdAt &&
                new Date(workspace.createdAt) >=
                    boundary.dueAt
            ) {
                return {
                    created: false,
                    reason: 'WORKSPACE_CREATED_AFTER_BOUNDARY'
                };
            }

            if (
                category === 'MONTHLY' &&
                boundary.day !== 1
            ) {
                return {
                    created: false,
                    reason: 'NOT_MONTHLY_BOUNDARY'
                };
            }

            const context =
                await notificationRecipientService
                    .resolveRecipients(
                        workspace.id,
                        transaction,
                        boundary.dueAt
                    );

            if (category === 'DAILY') {
                return queueDailyConsumption(
                    workspace,
                    context,
                    boundary,
                    transaction,
                    now
                );
            }

            if (category === 'MONTHLY') {
                return queueMonthlyShopping(
                    workspace,
                    context,
                    boundary,
                    transaction,
                    now
                );
            }

            throw new Error(
                'Invalid summary category'
            );
        }
    );
};

const processWorkspaceSummaries = async (
    workspaceId
) => {
    const results = {
        workspaceId: String(workspaceId),
        daily: null,
        monthly: null
    };

    for (const category of ['DAILY', 'MONTHLY']) {
        const key = category.toLowerCase();

        try {
            results[key] =
                await processWorkspaceSummary(
                    workspaceId,
                    category
                );
        } catch {
            results[key] = {
                created: false,
                reason: 'SUMMARY_PROCESSING_FAILED'
            };

            console.error(
                '[NOTIFICATIONS] ' +
                `Workspace ${workspaceId} ` +
                `${category} summary failed`
            );
        }
    }

    return results;
};

export default {
    processWorkspaceSummaries
};
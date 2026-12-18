import { createHash } from 'node:crypto';

import notificationEventRepository
    from '../repositories/notificationEvent.repository.js';

import notificationRecipientService
    from './notificationRecipient.service.js';

import {
    formatAlertMessage
} from '../utils/smsMessage.utils.js';

export const NOTIFICATION_EVENT_TYPES =
    Object.freeze({
        LOW_STOCK: 'LOW_STOCK',

        EXPIRING_SOON: 'EXPIRING_SOON',

        DAILY_CONSUMPTION:
            'DAILY_CONSUMPTION',

        MONTHLY_SHOPPING:
            'MONTHLY_SHOPPING'
    });

const ALERT_EVENT_TYPES = new Set([
    NOTIFICATION_EVENT_TYPES.LOW_STOCK,
    NOTIFICATION_EVENT_TYPES.EXPIRING_SOON
]);

const ALERT_EVENT_LIFETIME_MS =
    24 * 60 * 60 * 1000;

const createDedupeKey = (
    eventType,
    identity
) => {
    return createHash('sha256')
        .update(
            JSON.stringify([
                'MISE_NOTIFICATION_V1',
                eventType,
                identity
            ])
        )
        .digest('hex');
};

const queueEvent = async (
    context,
    {
        eventType,
        identity,
        alertId = null,
        message,
        reportingDate = null,
        expiresAt
    },
    transaction,
    now = new Date()
) => {
    if (!transaction) {
        throw new Error(
            'Transaction is required'
        );
    }

    if (
        !Object.values(
            NOTIFICATION_EVENT_TYPES
        ).includes(eventType)
    ) {
        throw new Error(
            'Invalid notification event type'
        );
    }

    if (
        !context?.workspaceId ||
        !Array.isArray(context.recipients)
    ) {
        throw new Error(
            'Invalid notification recipient context'
        );
    }

    if (
        typeof identity !== 'string' ||
        !identity.trim()
    ) {
        throw new Error(
            'Notification identity is required'
        );
    }

    if (
        typeof message !== 'string' ||
        !message.trim()
    ) {
        throw new Error(
            'Notification message is required'
        );
    }

    if (
        !(expiresAt instanceof Date) ||
        !Number.isFinite(expiresAt.getTime()) ||
        expiresAt <= now
    ) {
        throw new Error(
            'Invalid notification expiration time'
        );
    }

    if (ALERT_EVENT_TYPES.has(eventType)) {
        if (
            alertId == null ||
            reportingDate !== null
        ) {
            throw new Error(
                'Invalid alert notification context'
            );
        }
    } else {
        if (
            alertId !== null ||
            typeof reportingDate !== 'string' ||
            !/^\d{4}-\d{2}-\d{2}$/.test(
                reportingDate
            )
        ) {
            throw new Error(
                'Invalid scheduled notification context'
            );
        }
    }

    const workspaceId =
        context.workspaceId;

    const dedupeKey = createDedupeKey(
        eventType,
        identity
    );

    const existing =
        await notificationEventRepository
            .findByDedupeKey(
                workspaceId,
                dedupeKey,
                transaction
            );

    if (existing) {
        return {
            eventId: String(existing.id),
            created: false,
            recipientCount: 0
        };
    }

    const event =
        await notificationEventRepository.create(
            workspaceId,
            {
                alertId,
                eventType,
                dedupeKey,
                message,
                reportingDate,
                expiresAt
            },
            transaction
        );

    const recipientCount =
        await notificationEventRepository
            .createRecipientDeliveries(
                event.id,
                context.recipients,
                event.message,
                transaction,
                now
            );

    return {
        eventId: String(event.id),
        created: true,
        recipientCount
    };
};

const queueAlertEvents = async (
    workspace,
    createdAlerts,
    transaction,
    now = new Date()
) => {
    if (!transaction) {
        throw new Error(
            'Transaction is required'
        );
    }

    const eligibleAlerts =
        createdAlerts.filter((alert) =>
            ALERT_EVENT_TYPES.has(
                alert.alertType
            )
        );

    if (eligibleAlerts.length === 0) {
        return [];
    }

    const context =
        await notificationRecipientService
            .resolveRecipients(
                workspace.id,
                transaction
            );

    const results = [];

    for (const alert of eligibleAlerts) {
        if (
            String(alert.workspaceId) !==
            context.workspaceId
        ) {
            throw new Error(
                'Alert workspace mismatch'
            );
        }

        const result = await queueEvent(
            context,

            {
                eventType: alert.alertType,

                identity:
                    `alert:${String(alert.id)}`,

                alertId: alert.id,

                message: formatAlertMessage(
                    context,
                    alert
                ),

                reportingDate: null,

                expiresAt: new Date(
                    now.getTime() +
                    ALERT_EVENT_LIFETIME_MS
                )
            },

            transaction,
            now
        );

        results.push(result);
    }

    return results;
};

const findExistingEvent = async (
    workspaceId,
    eventType,
    identity,
    transaction
) => {
    if (!transaction) {
        throw new Error(
            'Transaction is required'
        );
    }

    const dedupeKey = createDedupeKey(
        eventType,
        identity
    );

    return notificationEventRepository
        .findByDedupeKey(
            workspaceId,
            dedupeKey,
            transaction
        );
};

export default {
    queueEvent,
    queueAlertEvents,
    findExistingEvent
};
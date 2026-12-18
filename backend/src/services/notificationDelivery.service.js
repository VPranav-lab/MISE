import { Transaction } from 'sequelize';

import { sequelize } from '../config/database.js';

import { Alert } from '../models/index.js';

import smsConfig, {
    SMS_PROVIDERS
} from '../config/sms.config.js';

import workspaceRepository
    from '../repositories/workspace.repository.js';

import pantryItemRepository
    from '../repositories/pantryItem.repository.js';

import notificationDeliveryRepository
    from '../repositories/notificationDelivery.repository.js';

import notificationRecipientService
    from './notificationRecipient.service.js';

import smsProviderService
    from './smsProvider.service.js';

import {
    serializePantryItem
} from '../utils/pantryItem.serializer.js';
import {
    splitSmsMessage,
    MAX_SMS_MESSAGE_LENGTH
} from '../utils/smsMultipart.utils.js';
import {
    formatAlertMessage,
    formatLowStockAlertText,
    formatExpiryAlertText
} from '../utils/smsMessage.utils.js';

const POLL_INTERVAL_MS = 60 * 1000;

const RETRY_INTERVAL_MS = 5 * 60 * 1000;

const STATUS_MONITORING_MS =
    24 * 60 * 60 * 1000;

const ALERT_EVENT_TYPES = new Set([
    'LOW_STOCK',
    'EXPIRING_SOON'
]);

const nextCheck = (
    delay = POLL_INTERVAL_MS
) => {
    return new Date(Date.now() + delay);
};

const skipped = (reason) => ({
    eligible: false,
    reason
});


const validateAlert = async (
    workspace,
    event,
    context,
    transaction,
    now
) => {
    if (!ALERT_EVENT_TYPES.has(event.eventType)) {
        return {
            eligible: true,
            message: event.message
        };
    }

    if (!event.alertId) {
        return skipped('ALERT_REMOVED');
    }

    const alert = await Alert.findOne({
        where: {
            id: event.alertId,

            workspaceId: workspace.id,

            alertType: event.eventType,

            status: 'ACTIVE'
        },

        transaction
    });

    if (!alert?.pantryItemId) {
        return skipped(
            'ALERT_NO_LONGER_ACTIVE'
        );
    }

    const record =
        await pantryItemRepository
            .findByIdWithBatches(
                workspace.id,
                alert.pantryItemId,
                transaction
            );

    if (!record) {
        return skipped(
            'PANTRY_ITEM_REMOVED'
        );
    }

    const item = serializePantryItem(
        record,
        workspace.timezone,
        now
    );

    let currentMessage;
    let deliveryMessage;

    if (event.eventType === 'LOW_STOCK') {
        if (!item.lowStock) {
            return skipped(
                'LOW_STOCK_CONDITION_RESOLVED'
            );
        }

        currentMessage = formatAlertMessage(
            context,
            {
                alertType: 'LOW_STOCK',

                title: 'Low stock',

                message: formatLowStockAlertText(
                    item.name
                )
            }
        );

        deliveryMessage = currentMessage;

    } else {
        const batch = item.batches.find(
            (entry) =>
                String(entry.id) ===
                String(alert.pantryBatchId)
        );

        if (
            !batch ||
            ![
                'EXPIRING_SOON',
                'EXPIRES_TODAY'
            ].includes(batch.expiryStatus)
        ) {
            return skipped(
                'EXPIRY_CONDITION_RESOLVED'
            );
        }

        // Stable message for snapshot validation.
        currentMessage = formatAlertMessage(
            context,
            {
                alertType: 'EXPIRING_SOON',

                title: 'Expiring soon',

                message: formatExpiryAlertText(
                    item.name,
                    batch.expiryDate
                )
            }
        );

        // Relative expiry wording for actual SMS.
        deliveryMessage = formatAlertMessage(
            context,
            {
                alertType: 'EXPIRING_SOON',

                title: 'Expiring soon',

                message: formatExpiryAlertText(
                    item.name,
                    batch.expiryDate,
                    batch.daysUntilExpiry
                )
            }
        );
    }

    // Do not submit a stale alert snapshot.
    if (currentMessage !== event.message) {
        return skipped(
            'ALERT_CONTENT_CHANGED'
        );
    }

    return {
        eligible: true,

        message: deliveryMessage
    };
};


const prepareDelivery = async (delivery) => {
    return sequelize.transaction(
        {
            isolationLevel:
                Transaction.ISOLATION_LEVELS
                    .READ_COMMITTED
        },

        async (transaction) => {
            const event =
                await notificationDeliveryRepository
                    .findEvent(
                        delivery.eventId,
                        transaction
                    );

            if (!event) {
                return skipped('EVENT_REMOVED');
            }

            const workspace =
                await workspaceRepository
                    .findByIdForUpdate(
                        event.workspaceId,
                        transaction
                    );

            if (!workspace) {
                return skipped(
                    'WORKSPACE_REMOVED'
                );
            }

            const now = new Date();

            const expiresAt = new Date(
                event.expiresAt
            );

            if (expiresAt <= now) {
                return skipped('EVENT_EXPIRED');
            }

            const context =
                await notificationRecipientService
                    .resolveRecipients(
                        workspace.id,
                        transaction
                    );

            const recipient =
                context.recipients.find(
                    (entry) =>
                        entry.userId ===
                            String(delivery.userId) &&

                        entry.recipientContextKey ===
                            delivery.recipientContextKey
                );

            if (!recipient) {
                return skipped(
                    'RECIPIENT_CONTEXT_CHANGED'
                );
            }

            const validation =
                await validateAlert(
                    workspace,
                    event,
                    context,
                    transaction,
                    now
                );

            if (!validation.eligible) {
                return validation;
            }

            const parts = splitSmsMessage(
                validation.message,
                event.id
            );

            const partNumber =
                Number(delivery.partNumber);

            const partCount =
                Number(delivery.partCount);

            if (
                partCount !== parts.length ||
                !Number.isInteger(partNumber) ||
                partNumber < 1 ||
                partNumber > parts.length
            ) {
                return skipped(
                    'MESSAGE_PART_CONTEXT_MISMATCH'
                );
            }

            return {
                eligible: true,

                phoneNumber:
                    recipient.phoneNumber,

                message:
                    parts[partNumber - 1],

                expiresAt
            };
        }
    );
};

const getMonitoringDeadline = (event) => {
    return (
        new Date(event.expiresAt).getTime() +
        STATUS_MONITORING_MS
    );
};

const finish = (
    delivery,
    status,
    updates = {}
) => {
    return notificationDeliveryRepository
        .finishProcessing(
            delivery,
            {
                status,
                nextAttemptAt: null,
                lastError: null,
                ...updates
            }
        );
};

const recordGatewayState = async (
    delivery,
    result,
    event
) => {
    const state = String(
        result.state ?? ''
    ).toLowerCase();

    const now = new Date();

    const monitoringExpired =
        now.getTime() >=
        getMonitoringDeadline(event);

    switch (state) {
        case 'pending':
        case 'processed':
        case 'cancelling':
            return finish(
                delivery,

                monitoringExpired
                    ? 'UNKNOWN'
                    : 'QUEUED',

                {
                    nextAttemptAt:
                        monitoringExpired
                            ? null
                            : nextCheck(),

                    lastError:
                        monitoringExpired
                            ? 'DELIVERY_OUTCOME_UNCONFIRMED'
                            : null
                }
            );

        case 'sent':
            return finish(
                delivery,
                'SENT',
                {
                    sentAt:
                        delivery.sentAt ?? now,

                    nextAttemptAt:
                        monitoringExpired
                            ? null
                            : nextCheck(
                                RETRY_INTERVAL_MS
                            )
                }
            );

        case 'delivered':
            return finish(
                delivery,
                'DELIVERED',
                {
                    sentAt:
                        delivery.sentAt ?? now,

                    deliveredAt:
                        delivery.deliveredAt ?? now
                }
            );

        case 'failed':
            return finish(
                delivery,
                'FAILED',
                {
                    lastError:
                        'GATEWAY_REPORTED_FAILURE'
                }
            );

        case 'cancelled':
        case 'canceled':
            return finish(
                delivery,
                'SKIPPED',
                {
                    lastError:
                        'GATEWAY_MESSAGE_CANCELLED'
                }
            );

        default:
            return finish(
                delivery,
                delivery.sentAt
                    ? 'SENT'
                    : 'UNKNOWN',
                {
                    nextAttemptAt:
                        monitoringExpired
                            ? null
                            : nextCheck(
                                RETRY_INTERVAL_MS
                            ),

                    lastError:
                        'UNRECOGNIZED_GATEWAY_STATE'
                }
            );
    }
};

const recordUncertainOutcome = (
    delivery,
    event
) => {
    const monitoringExpired =
        Date.now() >=
        getMonitoringDeadline(event);

    return finish(
        delivery,

        delivery.status === 'SENT' ||
        delivery.sentAt
            ? 'SENT'
            : 'UNKNOWN',

        {
            nextAttemptAt:
                monitoringExpired
                    ? null
                    : nextCheck(
                        RETRY_INTERVAL_MS
                    ),

            lastError:
                'GATEWAY_OUTCOME_UNCONFIRMED'
        }
    );
};

const submitDelivery = async (
    delivery,
    event
) => {
    if (delivery.providerMessageId) {
        return recordUncertainOutcome(
            delivery,
            event
        );
    }

    let prepared;

    try {
        prepared = await prepareDelivery(
            delivery
        );
    } catch {
        return finish(
            delivery,
            'PENDING',
            {
                nextAttemptAt: nextCheck(
                    RETRY_INTERVAL_MS
                ),

                lastError:
                    'DELIVERY_PREPARATION_FAILED'
            }
        );
    }

    if (!prepared.eligible) {
        return finish(
            delivery,
            'SKIPPED',
            {
                lastError: prepared.reason
            }
        );
    }

    if (
        typeof prepared.message !== 'string' ||
        !prepared.message.trim() ||
        prepared.message.length >
            MAX_SMS_MESSAGE_LENGTH
    ) {
        return finish(
            delivery,
            'FAILED',
            {
                lastError:
                    'INVALID_OR_OVERSIZED_MESSAGE'
            }
        );
    }

    if (
        prepared.expiresAt.getTime() <= Date.now()
    ) {
        return finish(
            delivery,
            'SKIPPED',
            {
                lastError: 'EVENT_EXPIRED'
            }
        );
    }

    const providerMessageId =
        await notificationDeliveryRepository
            .beginSubmission(delivery);

    if (!providerMessageId) {
        return false;
    }

    let result;

    try {
        result = await smsProviderService.sendSms({
            phoneNumber:
                prepared.phoneNumber,

            message:
                prepared.message,

            messageId:
                providerMessageId,

            validUntil:
                prepared.expiresAt
        });
    } catch (error) {
        if (
            error.code === 'SMS_MESSAGE_EXPIRED'
        ) {
            return finish(
                delivery,
                'SKIPPED',
                {
                    lastError: 'EVENT_EXPIRED'
                }
            );
        }
        if (
            [
                'SMS_GATEWAY_RATE_LIMIT',
                'SMS_GATEWAY_LIMIT_UNAVAILABLE'
            ].includes(error.code)
        ) {
            return finish(
                delivery,
                'PENDING',
                {
                    providerMessageId: null,

                    attemptCount: Number(
                        delivery.attemptCount
                    ),

                    lastAttemptAt:
                        delivery.lastAttemptAt ?? null,

                    nextAttemptAt: nextCheck(
                        RETRY_INTERVAL_MS
                    ),

                    lastError: error.code
                }
            );
        }

        return recordUncertainOutcome(
            delivery,
            event
        );
    }

    if (result.simulated) {
        return recordUncertainOutcome(
            delivery,
            event
        );
    }

    return recordGatewayState(
        delivery,
        result,
        event
    );
};

const reconcileSubmittedDelivery = async (
    delivery,
    event
) => {
    if (!delivery.providerMessageId) {
        return finish(
            delivery,
            'UNKNOWN',
            {
                lastError:
                    'MISSING_PROVIDER_MESSAGE_ID'
            }
        );
    }

    let result;

    try {
        result =
            await smsProviderService
                .getMessageStatus(
                    delivery.providerMessageId
                );
    } catch {
        return recordUncertainOutcome(
            delivery,
            event
        );
    }

    const state = String(
        result.state ?? ''
    ).toLowerCase();

    if (state === 'pending') {
        let prepared;

        try {
            prepared = await prepareDelivery(
                delivery
            );
        } catch {
            return recordGatewayState(
                delivery,
                result,
                event
            );
        }

        if (!prepared.eligible) {
            try {
                const cancellation =
                    await smsProviderService
                        .cancelMessage(
                            delivery.providerMessageId
                        );

                return recordGatewayState(
                    delivery,
                    cancellation,
                    event
                );
            } catch {
                // Cancellation can conflict with
                // the device beginning transmission.
                return recordUncertainOutcome(
                    delivery,
                    event
                );
            }
        }
    }

    return recordGatewayState(
        delivery,
        result,
        event
    );
};

const processDelivery = async (
    deliveryId
) => {
    // Do not mix simulated delivery statuses
    // with real SMSGate history.
    if (
        smsConfig.provider !==
            SMS_PROVIDERS.SMSGATE
    ) {
        return false;
    }

    const delivery =
        await notificationDeliveryRepository
            .claimDelivery(deliveryId);

    if (!delivery) {
        return false;
    }

    const event =
        await notificationDeliveryRepository
            .findEvent(delivery.eventId);

    if (!event) {
        return finish(
            delivery,

            delivery.providerMessageId
                ? 'UNKNOWN'
                : 'SKIPPED',

            {
                lastError: 'EVENT_REMOVED'
            }
        );
    }

    if (
        delivery.status === 'PENDING' &&
        !delivery.providerMessageId
    ) {
        if (
            new Date(event.expiresAt) <= new Date()
        ) {
            return finish(
                delivery,
                'SKIPPED',
                {
                    lastError: 'EVENT_EXPIRED'
                }
            );
        }

        return submitDelivery(
            delivery,
            event
        );
    }

    return reconcileSubmittedDelivery(
        delivery,
        event
    );
};

const processDueDeliveries = async (
    limit = 10
) => {
    if (
        smsConfig.provider !==
            SMS_PROVIDERS.SMSGATE
    ) {
        return {
            processed: 0,
            errors: 0,
            reason: 'LIVE_PROVIDER_DISABLED'
        };
    }

    if (
        !Number.isInteger(limit) ||
        limit < 1 ||
        limit > 100
    ) {
        throw new Error(
            'Invalid delivery batch limit'
        );
    }

    const deliveries =
        await notificationDeliveryRepository
            .findDueDeliveries(limit);

    let processed = 0;
    let errors = 0;


    for (const delivery of deliveries) {
        try {
            const result = await processDelivery(
                delivery.id
            );

            if (result) {
                processed += 1;
            }
        } catch {
            errors += 1;

            console.error(
                '[NOTIFICATIONS] Delivery processing failed'
            );
        }
    }

    return {
        processed,
        errors
    };
};

export default {
    processDelivery,
    processDueDeliveries
};
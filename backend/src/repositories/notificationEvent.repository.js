
import {
    NotificationEvent,
    NotificationHistory
} from '../models/index.js';

import {
    splitSmsMessage
} from '../utils/smsMultipart.utils.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error(
            'Transaction is required'
        );
    }
};

const findByDedupeKey = (
    workspaceId,
    dedupeKey,
    transaction
) => {
    requireTransaction(transaction);

    return NotificationEvent.findOne({
        where: {
            workspaceId,
            dedupeKey
        },
        transaction
    });
};

const create = (
    workspaceId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return NotificationEvent.create(
        {
            ...data,
            workspaceId
        },
        { transaction }
    );
};

const createRecipientDeliveries = async (
    eventId,
    recipients,
    message,
    transaction,
    now = new Date()
) => {
    requireTransaction(transaction);

    if (recipients.length === 0) {
        return 0;
    }

    const parts = splitSmsMessage(
        message,
        eventId
    );

    const deliveries = recipients.flatMap(
        (recipient) =>
            parts.map((part, index) => ({
                eventId,

                userId: recipient.userId,

                recipientContextKey:
                    recipient.recipientContextKey,

                channel: 'SMS',

                partNumber: index + 1,

                partCount: parts.length,

                status: 'PENDING',

                attemptCount: 0,

                providerMessageId: null,

                lastError: null,

                lastAttemptAt: null,

                nextAttemptAt: now,

                sentAt: null,

                deliveredAt: null
            }))
    );

    await NotificationHistory.bulkCreate(
        deliveries,
        {
            transaction,
            validate: true
        }
    );

    return recipients.length;
};

export default {
    findByDedupeKey,
    create,
    createRecipientDeliveries
};

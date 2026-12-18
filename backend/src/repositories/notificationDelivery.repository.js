import { randomUUID, randomBytes } from 'node:crypto';
import { Op } from 'sequelize';

import {
    NotificationHistory,
    NotificationEvent
} from '../models/index.js';

const PROCESSABLE_STATUSES = [
    'PENDING',
    'SENDING',
    'QUEUED',
    'SENT',
    'UNKNOWN'
];

const LEASE_DURATION_MS = 2 * 60 * 1000;

const findDueDeliveries = (
    limit = 10,
    now = new Date()
) => {
    return NotificationHistory.findAll({
        attributes: ['id'],

        where: {
            channel: 'SMS',

            status: {
                [Op.in]: PROCESSABLE_STATUSES
            },

            nextAttemptAt: {
                [Op.lte]: now
            }
        },

        order: [
            ['nextAttemptAt', 'ASC'],
            ['id', 'ASC']
        ],

        limit
    });
};

const claimDelivery = async (
    deliveryId,
    now = new Date()
) => {
    const processingToken = randomUUID();

    const [affectedRows] =
        await NotificationHistory.update(
            {
                processingToken,

                nextAttemptAt: new Date(
                    now.getTime() +
                    LEASE_DURATION_MS
                )
            },

            {
                where: {
                    id: deliveryId,

                    channel: 'SMS',

                    status: {
                        [Op.in]:
                            PROCESSABLE_STATUSES
                    },

                    nextAttemptAt: {
                        [Op.lte]: now
                    }
                }
            }
        );

    if (affectedRows !== 1) {
        return null;
    }

    return NotificationHistory.findOne({
        where: {
            id: deliveryId,
            processingToken
        }
    });
};

const findEvent = (
    eventId,
    transaction
) => {
    return NotificationEvent.findByPk(
        eventId,
        { transaction }
    );
};

const beginSubmission = async (
    delivery,
    now = new Date()
) => {
    const providerMessageId =
        randomBytes(10).toString('hex');

    const [affectedRows] =
        await NotificationHistory.update(
            {
                status: 'SENDING',

                providerMessageId,

                attemptCount:
                    Number(delivery.attemptCount) + 1,

                lastAttemptAt: now,

                lastError: null,

                nextAttemptAt: new Date(
                    now.getTime() +
                    LEASE_DURATION_MS
                )
            },

            {
                where: {
                    id: delivery.id,

                    processingToken:
                        delivery.processingToken,

                    status: 'PENDING',

                    providerMessageId: null,

                    nextAttemptAt: {
                        [Op.gt]: now
                    }
                }
            }
        );

    return affectedRows === 1
        ? providerMessageId
        : null;
};

const finishProcessing = async (
    delivery,
    updates
) => {
    const [affectedRows] =
        await NotificationHistory.update(
            {
                ...updates,
                processingToken: null
            },

            {
                where: {
                    id: delivery.id,

                    processingToken:
                        delivery.processingToken
                }
            }
        );

    return affectedRows === 1;
};

export default {
    findDueDeliveries,
    claimDelivery,
    findEvent,
    beginSubmission,
    finishProcessing
};
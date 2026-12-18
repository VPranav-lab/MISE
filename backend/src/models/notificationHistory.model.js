import { DataTypes } from 'sequelize';
import { sequelize } from '../config/database.js';

const NotificationHistory = sequelize.define(
    'NotificationHistory',
    {
        id: {
            type: DataTypes.BIGINT.UNSIGNED,
            allowNull: false,
            primaryKey: true,
            autoIncrement: true
        },
        eventId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'event_id',
            allowNull: false
        },
        userId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'user_id',
            allowNull: false
        },
        recipientContextKey: {
            type: DataTypes.CHAR(64),
            field: 'recipient_context_key',
            allowNull: true,
            defaultValue: null
        },
        processingToken: {
            type: DataTypes.CHAR(36),
            field: 'processing_token',
            allowNull: true,
            defaultValue: null
        },
        channel: {
            type: DataTypes.ENUM('SMS'),
            allowNull: false,
            defaultValue: 'SMS'
        },
        partNumber: {
            type: DataTypes.SMALLINT.UNSIGNED,
            field: 'part_number',
            allowNull: false,
            defaultValue: 1
        },

        partCount: {
            type: DataTypes.SMALLINT.UNSIGNED,
            field: 'part_count',
            allowNull: false,
            defaultValue: 1
        },
        status: {
            type: DataTypes.ENUM(
                'PENDING',
                'SENDING',
                'QUEUED',
                'SENT',
                'DELIVERED',
                'FAILED',
                'SKIPPED',
                'UNKNOWN'
            ),
            allowNull: false,
            defaultValue: 'PENDING'
        },
        attemptCount: {
            type: DataTypes.SMALLINT.UNSIGNED,
            field: 'attempt_count',
            allowNull: false,
            defaultValue: 0
        },
        providerMessageId: {
            type: DataTypes.STRING(255),
            field: 'provider_message_id',
            allowNull: true,
            defaultValue: null
        },
        lastError: {
            type: DataTypes.STRING(500),
            field: 'last_error',
            allowNull: true,
            defaultValue: null
        },
        lastAttemptAt: {
            type: DataTypes.DATE,
            field: 'last_attempt_at',
            allowNull: true,
            defaultValue: null
        },
        nextAttemptAt: {
            type: DataTypes.DATE,
            field: 'next_attempt_at',
            allowNull: true,
            defaultValue: null
        },
        sentAt: {
            type: DataTypes.DATE,
            field: 'sent_at',
            allowNull: true,
            defaultValue: null
        },
        deliveredAt: {
            type: DataTypes.DATE,
            field: 'delivered_at',
            allowNull: true,
            defaultValue: null
        }
    },
    {
        tableName: 'notification_history',
        timestamps: true,
        underscored: true,
        indexes: [
            {
                name: 'uq_notification_event_recipient',
                unique: true,
                fields: [
                    'event_id',
                    'user_id',
                    'channel',
                    'part_number'
                ]
            },
            {
                name: 'idx_notification_recipient',
                fields: ['user_id', 'created_at']
            },
            {
                name: 'idx_notification_retry',
                fields: ['status', 'next_attempt_at']
            }
        ]
    }
);

export default NotificationHistory;

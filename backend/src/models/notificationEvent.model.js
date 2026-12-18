import { DataTypes } from 'sequelize';
import { sequelize } from '../config/database.js';

const NotificationEvent = sequelize.define(
    'NotificationEvent',
    {
        id: {
            type: DataTypes.BIGINT.UNSIGNED,
            allowNull: false,
            primaryKey: true,
            autoIncrement: true
        },
        workspaceId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'workspace_id',
            allowNull: false
        },
        alertId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'alert_id',
            allowNull: true,
            defaultValue: null
        },
        eventType: {
            type: DataTypes.ENUM(
                'LOW_STOCK',
                'EXPIRING_SOON',
                'DAILY_CONSUMPTION',
                'MONTHLY_SHOPPING'
            ),
            field: 'event_type',
            allowNull: false
        },
        dedupeKey: {
            type: DataTypes.CHAR(64),
            field: 'dedupe_key',
            allowNull: false
        },
        message: {
            type: DataTypes.TEXT,
            allowNull: false
        },
        reportingDate: {
            type: DataTypes.DATEONLY,
            field: 'reporting_date',
            allowNull: true,
            defaultValue: null
        },
        expiresAt: {
            type: DataTypes.DATE,
            field: 'expires_at',
            allowNull: false
        }
    },
    {
        tableName: 'notification_events',
        timestamps: true,
        underscored: true,
        indexes: [
            {
                name: 'uq_notification_event_dedupe',
                unique: true,
                fields: [
                    'workspace_id',
                    'dedupe_key'
                ]
            },
            {
                name: 'idx_notification_event_workspace',
                fields: [
                    'workspace_id',
                    'created_at'
                ]
            },
            {
                name: 'idx_notification_event_alert',
                fields: ['alert_id']
            },
            {
                name: 'idx_notification_event_expiry',
                fields: ['expires_at']
            }
        ]
    }
);

export default NotificationEvent;
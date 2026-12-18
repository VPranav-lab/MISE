import { randomBytes } from 'node:crypto';
import {
    formatLowStockAlertText,
    formatExpiryAlertText
} from '../utils/smsMessage.utils.js';
import alertRepository
    from '../repositories/alert.repository.js';

import pantryItemRepository
    from '../repositories/pantryItem.repository.js';

import {
    serializePantryItem
} from '../utils/pantryItem.serializer.js';

import {
    toScaledQuantity
} from '../utils/quantity.utils.js';

const ALERT_TYPES = Object.freeze({
    LOW_STOCK: 'LOW_STOCK',
    EXPIRING_SOON: 'EXPIRING_SOON',
    EXPIRED: 'EXPIRED'
});

const MANAGED_ALERT_TYPES = new Set(
    Object.values(ALERT_TYPES)
);

const EXPIRY_WARNING_STATUSES = new Set([
    'EXPIRING_SOON',
    'EXPIRES_TODAY'
]);

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const getConditionKey = (alert) => {
    return JSON.stringify([
        alert.alertType,

        alert.pantryItemId == null
            ? null
            : String(alert.pantryItemId),

        alert.pantryBatchId == null
            ? null
            : String(alert.pantryBatchId)
    ]);
};

const generateEpisodeKey = () => {
    return randomBytes(32).toString('hex');
};

const buildLowStockAlert = (item) => {
    return {
        pantryItemId: item.id,

        pantryBatchId: null,

        alertType: ALERT_TYPES.LOW_STOCK,

        title: 'Low stock',

        message: formatLowStockAlertText(
            item.name
        )
    };
};

const buildExpiryAlert = (
    item,
    batch,
    alertType
) => {
    const expired =
        alertType === ALERT_TYPES.EXPIRED;

    return {
        pantryItemId: item.id,

        pantryBatchId: batch.id,

        alertType,

        title: expired
            ? 'Expired product'
            : 'Expiring soon',

        message: expired
            ? `${item.name}: batch expired on ${batch.expiryDate}.`
            : formatExpiryAlertText(
                item.name,
                batch.expiryDate
            )
    };
};

const getDesiredAlerts = (item) => {
    const alerts = [];

    const totalQuantity = toScaledQuantity(
        item.totalQuantity
    );

    if (totalQuantity === 0n) {
        return alerts;
    }

    if (item.lowStock) {
        alerts.push(
            buildLowStockAlert(item)
        );
    }

    for (const batch of item.batches ?? []) {
        if (
            toScaledQuantity(batch.quantity) === 0n ||
            !batch.expiryDate
        ) {
            continue;
        }

        if (
            EXPIRY_WARNING_STATUSES.has(
                batch.expiryStatus
            )
        ) {
            alerts.push(
                buildExpiryAlert(
                    item,
                    batch,
                    ALERT_TYPES.EXPIRING_SOON
                )
            );

            continue;
        }

        if (batch.expiryStatus === 'EXPIRED') {
            alerts.push(
                buildExpiryAlert(
                    item,
                    batch,
                    ALERT_TYPES.EXPIRED
                )
            );
        }
    }

    return alerts;
};

const reconcile = async (
    workspaceId,
    desiredAlerts,
    existingAlerts,
    transaction,
    now
) => {
    requireTransaction(transaction);

    const desiredByCondition = new Map(
        desiredAlerts.map((alert) => [
            getConditionKey(alert),
            alert
        ])
    );

    const matchedConditions = new Set();

    const resolvedAlertIds = [];
    const updatedAlertIds = [];
    const createdAlerts = [];

    for (const existing of existingAlerts) {
        if (
            !MANAGED_ALERT_TYPES.has(
                existing.alertType
            )
        ) {
            continue;
        }

        const key = getConditionKey(existing);

        const desired =
            desiredByCondition.get(key);

        if (
            !desired ||
            matchedConditions.has(key)
        ) {
            resolvedAlertIds.push(
                String(existing.id)
            );

            continue;
        }

        matchedConditions.add(key);

        if (
            existing.title !== desired.title ||
            existing.message !== desired.message
        ) {
            await alertRepository.updateContent(
                workspaceId,
                existing.id,
                {
                    title: desired.title,
                    message: desired.message
                },
                transaction
            );

            updatedAlertIds.push(
                String(existing.id)
            );
        }
    }

    await alertRepository.resolveByIds(
        workspaceId,
        resolvedAlertIds,
        transaction,
        now
    );

    for (const [key, desired] of desiredByCondition) {
        if (matchedConditions.has(key)) {
            continue;
        }

        const created =
            await alertRepository.create(
                workspaceId,
                {
                    ...desired,

                    dedupeKey:
                        generateEpisodeKey(),

                    status: 'ACTIVE',
                    resolvedAt: null
                },
                transaction
            );

        createdAlerts.push(created);
    }

    return {
        createdAlerts,
        updatedAlertIds,
        resolvedAlertIds
    };
};

const reconcileItemAlerts = async (
    workspace,
    item,
    transaction,
    now = new Date()
) => {
    requireTransaction(transaction);

    if (
        String(item.workspaceId) !==
        String(workspace.id)
    ) {
        throw new Error(
            'Pantry item does not belong to workspace'
        );
    }

    const existingAlerts =
        await alertRepository.findActive(
            workspace.id,
            transaction,
            item.id
        );

    const desiredAlerts =
        getDesiredAlerts(item);

    return reconcile(
        workspace.id,
        desiredAlerts,
        existingAlerts,
        transaction,
        now
    );
};

const reconcileWorkspaceAlerts = async (
    workspace,
    transaction,
    now = new Date()
) => {
    requireTransaction(transaction);

    const records =
        await pantryItemRepository
            .findAllByWorkspaceId(
                workspace.id,
                transaction
            );

    const items = records.map(
        (item) => serializePantryItem(
            item,
            workspace.timezone,
            now
        )
    );

    const desiredAlerts = items.flatMap(
        (item) => getDesiredAlerts(item)
    );

    const existingAlerts =
        await alertRepository.findActive(
            workspace.id,
            transaction
        );

    return reconcile(
        workspace.id,
        desiredAlerts,
        existingAlerts,
        transaction,
        now
    );
};

export default {
    reconcileItemAlerts,
    reconcileWorkspaceAlerts
};
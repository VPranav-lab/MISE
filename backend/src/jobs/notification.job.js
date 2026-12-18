import { Transaction } from 'sequelize';

import { sequelize } from '../config/database.js';

import smsConfig, {
    SMS_PROVIDERS
} from '../config/sms.config.js';

import notificationConfig
    from '../config/notification.config.js';

import workspaceRepository
    from '../repositories/workspace.repository.js';

import pantryAlertService
    from '../services/pantryAlert.service.js';

import notificationEventService
    from '../services/notificationEvent.service.js';

import notificationSummaryService
    from '../services/notificationSummary.service.js';

import notificationDeliveryService
    from '../services/notificationDelivery.service.js';

const processWorkspaceAlerts = async (
    workspaceId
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
                return;
            }

            const now = new Date();

            const alertResult =
                await pantryAlertService
                    .reconcileWorkspaceAlerts(
                        workspace,
                        transaction,
                        now
                    );

            await notificationEventService
                .queueAlertEvents(
                    workspace,
                    alertResult.createdAlerts,
                    transaction,
                    now
                );
        }
    );
};

const runWorkspaceCycle = async (
    isRunning
) => {
    let afterWorkspaceId = '0';

    while (isRunning()) {
        const records =
            await workspaceRepository
                .findWorkspaceBatch(
                    afterWorkspaceId,

                    notificationConfig
                        .workspaceBatchSize
                );

        if (records.length === 0) {
            break;
        }

        for (const record of records) {
            if (!isRunning()) {
                return;
            }

            const workspaceId =
                String(record.id);

            try {
                await processWorkspaceAlerts(
                    workspaceId
                );
            } catch {
                console.error(
                    '[NOTIFICATIONS] ' +
                    `Workspace ${workspaceId} ` +
                    'alert reconciliation failed'
                );
            }

            if (!isRunning()) {
                return;
            }

            try {
                await notificationSummaryService
                    .processWorkspaceSummaries(
                        workspaceId
                    );
            } catch {
                console.error(
                    '[NOTIFICATIONS] ' +
                    `Workspace ${workspaceId} ` +
                    'summary processing failed'
                );
            }
        }

        afterWorkspaceId = String(
            records[records.length - 1].id
        );

        if (
            records.length <
            notificationConfig.workspaceBatchSize
        ) {
            break;
        }
    }
};

const runDeliveryCycle = async (
    isRunning
) => {
    let processed = 0;
    let errors = 0;

    for (
        let index = 0;
        index < notificationConfig.deliveryBatchSize;
        index += 1
    ) {
        if (!isRunning()) {
            break;
        }

        const result =
            await notificationDeliveryService
                .processDueDeliveries(1);

        processed += result.processed;
        errors += result.errors;

        if (
            result.processed === 0 &&
            result.errors === 0
        ) {
            break;
        }
    }

    if (processed > 0 || errors > 0) {
        console.log(
            '[NOTIFICATIONS] ' +
            `Processed: ${processed}` +
            ` | Errors: ${errors}`
        );
    }
};

const createProcessingLoop = (
    name,
    intervalMs,
    runCycle
) => {
    let running = false;
    let timer = null;
    let inFlight = null;

    const scheduleNextCycle = () => {
        if (!running) {
            return;
        }

        timer = setTimeout(() => {
            timer = null;
            launchCycle();
        }, intervalMs);

        timer.unref();
    };

    const launchCycle = () => {
        if (!running || inFlight) {
            return;
        }

        inFlight = Promise.resolve()
            .then(() =>
                runCycle(() => running)
            )
            .catch(() => {
                console.error(
                    `[NOTIFICATIONS] ${name} cycle failed`
                );
            })
            .finally(() => {
                inFlight = null;

                scheduleNextCycle();
            });
    };

    const start = () => {
        if (running) {
            return;
        }

        running = true;

        launchCycle();
    };

    const stop = async () => {
        running = false;

        if (timer) {
            clearTimeout(timer);
            timer = null;
        }

        if (inFlight) {
            await inFlight;
        }
    };

    return {
        start,
        stop
    };
};

const workspaceLoop =
    createProcessingLoop(
        'Workspace',

        notificationConfig.scanIntervalMs,

        runWorkspaceCycle
    );

const deliveryLoop =
    createProcessingLoop(
        'Delivery',

        notificationConfig.deliveryIntervalMs,

        runDeliveryCycle
    );

const start = () => {
    if (!notificationConfig.enabled) {
        console.log(
            '[NOTIFICATIONS] Background job disabled'
        );

        return;
    }

    if (
        smsConfig.provider !==
            SMS_PROVIDERS.SMSGATE
    ) {
        console.log(
            '[NOTIFICATIONS] Live SMS provider disabled'
        );

        return;
    }

    workspaceLoop.start();
    deliveryLoop.start();

    console.log(
        '[NOTIFICATIONS] Background job started'
    );
};

const stop = async () => {
    await Promise.all([
        workspaceLoop.stop(),
        deliveryLoop.stop()
    ]);

    console.log(
        '[NOTIFICATIONS] Background job stopped'
    );
};

export default {
    start,
    stop
};
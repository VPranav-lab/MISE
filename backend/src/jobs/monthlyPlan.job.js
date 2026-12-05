import monthlyPlanRepository
    from '../repositories/monthlyPlan.repository.js';

import monthlyPlanRuntimeService
    from '../services/monthlyPlanRuntime.service.js';

import {
    MONTHLY_PLAN_JOB_INTERVAL_MS,
    MONTHLY_PLAN_JOB_BATCH_SIZE
} from '../config/monthlyPlan.config.js';

let running = false;
let timer = null;
let inFlight = null;

const runCycle = async () => {
    const now = new Date();

    let afterWorkspaceId = '0';

    while (running) {
        const records =
            await monthlyPlanRepository
                .findWorkspacesNeedingProcessing(
                    afterWorkspaceId,
                    now,
                    MONTHLY_PLAN_JOB_BATCH_SIZE
                );

        if (records.length === 0) {
            break;
        }

        for (const record of records) {
            if (!running) {
                return;
            }

            const workspaceId =
                String(record.workspaceId);

            try {
                const result =
                    await monthlyPlanRuntimeService
                        .processWorkspacePlans(
                            workspaceId
                        );

                if (
                    result &&
                    (
                        result.closedPlanCount > 0 ||
                        result.activatedPlanCount > 0
                    )
                ) {
                    console.log(
                        `[MONTHLY PLAN] Workspace ${workspaceId}` +
                        ` | Closed: ${result.closedPlanCount}` +
                        ` | Activated: ${result.activatedPlanCount}` +
                        ` | Rolled over: ${result.rolledOverItemCount}`
                    );
                }
            } catch (error) {
                console.error(
                    `[MONTHLY PLAN] Workspace ${workspaceId} failed:`,
                    error.message
                );
            }
        }

        afterWorkspaceId = String(
            records[records.length - 1].workspaceId
        );

        if (
            records.length <
            MONTHLY_PLAN_JOB_BATCH_SIZE
        ) {
            break;
        }
    }
};

const scheduleNextCycle = () => {
    if (!running) {
        return;
    }

    timer = setTimeout(() => {
        timer = null;
        launchCycle();
    }, MONTHLY_PLAN_JOB_INTERVAL_MS);

    timer.unref();
};

const launchCycle = () => {
    if (!running || inFlight) {
        return;
    }

    inFlight = runCycle()
        .catch((error) => {
            console.error(
                '[MONTHLY PLAN] Processing cycle failed:',
                error.message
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

    console.log(
        '[MONTHLY PLAN] Background job started'
    );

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

    console.log(
        '[MONTHLY PLAN] Background job stopped'
    );
};

export default {
    start,
    stop
};
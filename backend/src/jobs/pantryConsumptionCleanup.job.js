import pantryConsumptionHistoryRepository
    from '../repositories/pantryConsumptionHistory.repository.js';

const RETENTION_DAYS = 90;

const DAY_MS = 24 * 60 * 60 * 1000;

const CLEANUP_INTERVAL_MS = DAY_MS;

const CLEANUP_BATCH_SIZE = 1000;

let running = false;
let timer = null;
let inFlight = null;

const runCycle = async () => {
    const cutoff = new Date(
        Date.now() - RETENTION_DAYS * DAY_MS
    );

    let totalDeleted = 0;

    while (running) {
        const deleted =
            await pantryConsumptionHistoryRepository
                .deleteOlderThan(
                    cutoff,
                    CLEANUP_BATCH_SIZE
                );

        totalDeleted += deleted;

        if (deleted < CLEANUP_BATCH_SIZE) {
            break;
        }
    }

    if (totalDeleted > 0) {
        console.log(
            '[CONSUMPTION CLEANUP]' +
            ` Deleted ${totalDeleted} expired history records`
        );
    }
};

const scheduleNextCycle = () => {
    if (!running) {
        return;
    }

    timer = setTimeout(() => {
        timer = null;
        launchCycle();
    }, CLEANUP_INTERVAL_MS);

    timer.unref();
};

const launchCycle = () => {
    if (!running || inFlight) {
        return;
    }

    inFlight = runCycle()
        .catch((error) => {
            console.error(
                '[CONSUMPTION CLEANUP] Processing failed:',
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
        '[CONSUMPTION CLEANUP] Background job started'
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
        '[CONSUMPTION CLEANUP] Background job stopped'
    );
};

export default {
    start,
    stop
};
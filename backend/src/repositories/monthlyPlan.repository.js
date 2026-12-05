import { Op } from 'sequelize';

import {
    MonthlyPlan
} from '../models/index.js';

import {
    MONTHLY_PLAN_STATUSES
} from '../config/monthlyPlan.config.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findByPeriodForUpdate = (
    workspaceId,
    year,
    month,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.findOne({
        where: {
            workspaceId,
            planYear: year,
            planMonth: month
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findByIdForUpdate = (
    workspaceId,
    planId,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.findOne({
        where: {
            id: planId,
            workspaceId
        },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const create = (
    workspaceId,
    userId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.create(
        {
            workspaceId,
            planYear: data.year,
            planMonth: data.month,
            planTimezone: data.timezone,
            deadlineAt: data.deadlineAt,
            status: data.status,
            closedAt: null,
            createdBy: userId
        },
        { transaction }
    );
};

const findExpiredForUpdate = (
    workspaceId,
    now,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.findAll({
        where: {
            workspaceId,
            status: {
                [Op.in]: [
                    MONTHLY_PLAN_STATUSES.PLANNING,
                    MONTHLY_PLAN_STATUSES.ACTIVE
                ]
            },
            deadlineAt: {
                [Op.lte]: now
            }
        },
        order: [
            ['deadlineAt', 'ASC'],
            ['id', 'ASC']
        ],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const markActive = (
    workspaceId,
    planId,
    now,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.update(
        {
            status: MONTHLY_PLAN_STATUSES.ACTIVE
        },
        {
            where: {
                id: planId,
                workspaceId,
                status: MONTHLY_PLAN_STATUSES.PLANNING,
                closedAt: null,
                deadlineAt: {
                    [Op.gt]: now
                }
            },
            transaction
        }
    );
};

const markClosed = (
    workspaceId,
    planId,
    closedAt,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.update(
        {
            status: MONTHLY_PLAN_STATUSES.CLOSED,
            closedAt
        },
        {
            where: {
                id: planId,
                workspaceId,
                closedAt: null,
                status: {
                    [Op.in]: [
                        MONTHLY_PLAN_STATUSES.PLANNING,
                        MONTHLY_PLAN_STATUSES.ACTIVE
                    ]
                },
                deadlineAt: {
                    [Op.lte]: closedAt
                }
            },
            transaction
        }
    );
};
const findPlanningForUpdate = (
    workspaceId,
    now,
    transaction
) => {
    requireTransaction(transaction);

    return MonthlyPlan.findAll({
        where: {
            workspaceId,
            status: MONTHLY_PLAN_STATUSES.PLANNING,
            closedAt: null,
            deadlineAt: {
                [Op.gt]: now
            }
        },
        order: [
            ['planYear', 'ASC'],
            ['planMonth', 'ASC'],
            ['id', 'ASC']
        ],
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findWorkspacesNeedingProcessing = (
    afterWorkspaceId,
    now,
    limit
) => {
    return MonthlyPlan.findAll({
        attributes: ['workspaceId'],
        where: {
            workspaceId: {
                [Op.gt]: afterWorkspaceId
            },
            [Op.or]: [
                {
                    status:
                        MONTHLY_PLAN_STATUSES.PLANNING
                },
                {
                    status:
                        MONTHLY_PLAN_STATUSES.ACTIVE,
                    deadlineAt: {
                        [Op.lte]: now
                    }
                }
            ]
        },
        group: ['workspaceId'],
        order: [
            ['workspaceId', 'ASC']
        ],
        limit,
        raw: true
    });
};

export default {
    findByPeriodForUpdate,
    findByIdForUpdate,
    create,
    findExpiredForUpdate,
    findPlanningForUpdate,
    findWorkspacesNeedingProcessing,
    markActive,
    markClosed
};
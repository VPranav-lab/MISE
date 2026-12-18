import { Op } from 'sequelize';

import { Alert } from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findActive = (
    workspaceId,
    transaction,
    pantryItemId = null
) => {
    requireTransaction(transaction);

    const where = {
        workspaceId,
        status: 'ACTIVE'
    };

    if (pantryItemId !== null) {
        where.pantryItemId = pantryItemId;
    }

    return Alert.findAll({
        where,
        order: [['id', 'ASC']],
        transaction
    });
};

const create = (
    workspaceId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return Alert.create(
        {
            ...data,
            workspaceId
        },
        { transaction }
    );
};

const updateContent = (
    workspaceId,
    alertId,
    { title, message },
    transaction
) => {
    requireTransaction(transaction);

    return Alert.update(
        {
            title,
            message
        },
        {
            where: {
                id: alertId,
                workspaceId,
                status: 'ACTIVE'
            },
            transaction
        }
    );
};

const resolveByIds = async (
    workspaceId,
    alertIds,
    transaction,
    now = new Date()
) => {
    requireTransaction(transaction);

    if (alertIds.length === 0) {
        return 0;
    }

    const [affectedRows] = await Alert.update(
        {
            status: 'RESOLVED',
            resolvedAt: now
        },
        {
            where: {
                workspaceId,
                id: {
                    [Op.in]: alertIds
                },
                status: 'ACTIVE'
            },
            transaction
        }
    );

    return affectedRows;
};

export default {
    findActive,
    create,
    updateContent,
    resolveByIds
};
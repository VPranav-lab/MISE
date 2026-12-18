import { Op, QueryTypes } from 'sequelize';

import { sequelize } from '../config/database.js';

import {
    PantryConsumptionHistory
} from '../models/index.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const findProductSnapshot = async (
    workspaceId,
    itemId,
    transaction
) => {
    requireTransaction(transaction);

    const rows = await sequelize.query(
        `
            SELECT
                id AS pantryItemId,
                workspace_id AS workspaceId,
                name AS itemName,
                item_key AS productKey,
                unit
            FROM pantry_items
            WHERE workspace_id = :workspaceId
              AND id = :itemId
            LIMIT 1
        `,
        {
            replacements: {
                workspaceId,
                itemId
            },
            type: QueryTypes.SELECT,
            transaction
        }
    );

    return rows[0] ?? null;
};

const create = (
    workspaceId,
    data,
    transaction
) => {
    requireTransaction(transaction);

    return PantryConsumptionHistory.create(
        {
            pantryItemId: data.pantryItemId,
            userId: data.userId,
            itemName: data.itemName,
            productKey: data.productKey,
            quantity: data.quantity,
            unit: data.unit,
            consumptionType: data.consumptionType,
            consumedAt: data.consumedAt,
            workspaceId
        },
        { transaction }
    );
};

const aggregateByWorkspaceAndPeriod = async (
    workspaceId,
    startAt,
    endAt,
    transaction
) => {
    requireTransaction(transaction);

    const rows = await sequelize.query(
        `
            SELECT
                productKey,
                itemName,
                unit,
                totalQuantity
            FROM (
                SELECT
                    product_key AS productKey,
                    item_name AS itemName,
                    unit,

                    CAST(
                        SUM(quantity) OVER (
                            PARTITION BY product_key, unit
                        ) AS CHAR
                    ) AS totalQuantity,

                    ROW_NUMBER() OVER (
                        PARTITION BY product_key, unit
                        ORDER BY consumed_at DESC, id DESC
                    ) AS rowNumber

                FROM pantry_consumption_history

                WHERE workspace_id = :workspaceId
                  AND consumed_at >= :startAt
                  AND consumed_at < :endAt
            ) AS aggregated

            WHERE rowNumber = 1

            ORDER BY itemName, unit, productKey
        `,
        {
            replacements: {
                workspaceId,
                startAt: startAt.toISOString()
                    .slice(0, 19)
                    .replace('T', ' '),
                endAt: endAt.toISOString()
                    .slice(0, 19)
                    .replace('T', ' ')
            },
            type: QueryTypes.SELECT,
            transaction
        }
    );

    return rows;
};

const deleteOlderThan = (
    cutoff,
    limit = 1000
) => {
    return PantryConsumptionHistory.destroy({
        where: {
            consumedAt: {
                [Op.lt]: cutoff
            }
        },
        limit
    });
};

export default {
    findProductSnapshot,
    create,
    aggregateByWorkspaceAndPeriod,
    deleteOlderThan
};
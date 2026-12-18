import { DataTypes } from 'sequelize';
import { sequelize } from '../config/database.js';

const PantryConsumptionHistory = sequelize.define(
    'PantryConsumptionHistory',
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
        pantryItemId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'pantry_item_id',
            allowNull: true,
            defaultValue: null
        },
        userId: {
            type: DataTypes.BIGINT.UNSIGNED,
            field: 'user_id',
            allowNull: true,
            defaultValue: null
        },
        itemName: {
            type: DataTypes.STRING(150),
            field: 'item_name',
            allowNull: false
        },
        productKey: {
            type: DataTypes.STRING(160),
            field: 'product_key',
            allowNull: false
        },
        quantity: {
            type: DataTypes.DECIMAL(12, 3),
            allowNull: false
        },
        unit: {
            type: DataTypes.ENUM(
                'PIECES',
                'KG',
                'LITERS',
                'PACKS'
            ),
            allowNull: false
        },
        consumptionType: {
            type: DataTypes.ENUM(
                'PARTIAL',
                'COMPLETE'
            ),
            field: 'consumption_type',
            allowNull: false
        },
        consumedAt: {
            type: DataTypes.DATE,
            field: 'consumed_at',
            allowNull: false
        }
    },
    {
        tableName: 'pantry_consumption_history',
        timestamps: false,
        underscored: true,
        indexes: [
            {
                name: 'idx_consumption_workspace_date',
                fields: ['workspace_id', 'consumed_at']
            },
            {
                name: 'idx_consumption_retention',
                fields: ['consumed_at']
            },
            {
                name: 'idx_consumption_pantry_item',
                fields: ['pantry_item_id']
            },
            {
                name: 'idx_consumption_user',
                fields: ['user_id']
            }
        ]
    }
);

export default PantryConsumptionHistory;

import {
    HouseholdMember,
    Household,
    User
} from '../models/index.js';

const create = (data, transaction) => {
    return HouseholdMember.create(data, {
        transaction
    });
};

const findByUserId = (userId, transaction) => {
    return HouseholdMember.findOne({
        where: { userId },
        include: [
            {
                model: Household,
                as: 'household',
                required: true
            }
        ],
        transaction
    });
};

const findByHouseholdAndUser = (
    householdId,
    userId,
    transaction
) => {
    return HouseholdMember.findOne({
        where: {
            householdId,
            userId
        },
        transaction
    });
};

const findByUserIdForUpdate = (
    userId,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    return HouseholdMember.findOne({
        where: { userId },
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findAllByHouseholdId = (
    householdId,
    transaction
) => {
    return HouseholdMember.findAll({
        where: { householdId },
        include: [
            {
                model: User,
                as: 'user',
                attributes: [
                    'id',
                    'username',
                    'firstName',
                    'lastName'
                ],
                required: true
            }
        ],
        order: [
            ['joinedAt', 'ASC'],
            ['id', 'ASC']
        ],
        transaction
    });
};

const findAdminsByHouseholdId = (
    householdId,
    transaction
) => {
    return HouseholdMember.findAll({
        where: {
            householdId,
            role: 'ADMIN'
        },
        transaction
    });
};

const countByHouseholdId = (
    householdId,
    transaction
) => {
    return HouseholdMember.count({
        where: { householdId },
        transaction
    });
};

const updateRole = (
    householdId,
    userId,
    role,
    transaction
) => {
    return HouseholdMember.update(
        { role },
        {
            where: {
                householdId,
                userId
            },
            transaction
        }
    );
};

const deleteByHouseholdAndUser = (
    householdId,
    userId,
    transaction
) => {
    return HouseholdMember.destroy({
        where: {
            householdId,
            userId
        },
        transaction
    });
};

const deleteAllByHouseholdId = (
    householdId,
    transaction
) => {
    return HouseholdMember.destroy({
        where: { householdId },
        transaction
    });
};

export default {
    create,
    findByUserId,
    findByHouseholdAndUser,
    findByUserIdForUpdate,
    findAllByHouseholdId,
    findAdminsByHouseholdId,
    countByHouseholdId,
    updateRole,
    deleteByHouseholdAndUser,
    deleteAllByHouseholdId
};

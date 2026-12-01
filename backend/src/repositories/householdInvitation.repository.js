
import { Op } from 'sequelize';

import {
    HouseholdInvitation,
    Household,
    User
} from '../models/index.js';

const userAttributes = [
    'id',
    'username',
    'firstName',
    'lastName'
];

const create = (data, transaction) => {
    return HouseholdInvitation.create(data, {
        transaction
    });
};

const findById = (id, transaction) => {
    return HouseholdInvitation.findByPk(id, {
        transaction
    });
};

const findByIdForUpdate = (id, transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    return HouseholdInvitation.findByPk(id, {
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findPending = (
    householdId,
    inviteeUserId,
    transaction
) => {
    return HouseholdInvitation.findOne({
        where: {
            householdId,
            inviteeUserId,
            status: 'PENDING'
        },
        transaction
    });
};

const findPendingReceived = (
    inviteeUserId,
    transaction
) => {
    return HouseholdInvitation.findAll({
        where: {
            inviteeUserId,
            status: 'PENDING'
        },
        include: [
            {
                model: Household,
                as: 'household',
                attributes: ['id', 'name'],
                required: true
            },
            {
                model: User,
                as: 'inviter',
                attributes: userAttributes,
                required: true
            }
        ],
        order: [
            ['createdAt', 'DESC'],
            ['id', 'DESC']
        ],
        transaction
    });
};

const findPendingSent = (
    householdId,
    transaction
) => {
    return HouseholdInvitation.findAll({
        where: {
            householdId,
            status: 'PENDING'
        },
        include: [
            {
                model: User,
                as: 'inviter',
                attributes: userAttributes,
                required: true
            },
            {
                model: User,
                as: 'invitee',
                attributes: userAttributes,
                required: true
            }
        ],
        order: [
            ['createdAt', 'DESC'],
            ['id', 'DESC']
        ],
        transaction
    });
};

const updatePendingStatus = (
    id,
    status,
    transaction
) => {
    if (
        !['ACCEPTED', 'DECLINED', 'CANCELLED']
            .includes(status)
    ) {
        throw new Error('Invalid invitation status');
    }

    return HouseholdInvitation.update(
        {
            status,
            respondedAt: new Date()
        },
        {
            where: {
                id,
                status: 'PENDING'
            },
            transaction
        }
    );
};

const cancelPendingForInvitee = (
    inviteeUserId,
    transaction,
    excludedInvitationId = null
) => {
    const where = {
        inviteeUserId,
        status: 'PENDING'
    };

    if (excludedInvitationId !== null) {
        where.id = {
            [Op.ne]: excludedInvitationId
        };
    }

    return HouseholdInvitation.update(
        {
            status: 'CANCELLED',
            respondedAt: new Date()
        },
        {
            where,
            transaction
        }
    );
};

const cancelPendingByInviter = (
    householdId,
    inviterUserId,
    transaction
) => {
    return HouseholdInvitation.update(
        {
            status: 'CANCELLED',
            respondedAt: new Date()
        },
        {
            where: {
                householdId,
                inviterUserId,
                status: 'PENDING'
            },
            transaction
        }
    );
};

const cancelPendingForHousehold = (
    householdId,
    transaction
) => {
    return HouseholdInvitation.update(
        {
            status: 'CANCELLED',
            respondedAt: new Date()
        },
        {
            where: {
                householdId,
                status: 'PENDING'
            },
            transaction
        }
    );
};

export default {
    create,
    findById,
    findByIdForUpdate,
    findPending,
    findPendingReceived,
    findPendingSent,
    updatePendingStatus,
    cancelPendingForInvitee,
    cancelPendingByInviter,
    cancelPendingForHousehold
};

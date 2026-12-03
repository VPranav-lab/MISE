
import { Household } from '../models/index.js';

const create = (data, transaction) => {
    return Household.create(data, { transaction });
};

const findById = (id, transaction) => {
    return Household.findByPk(id, { transaction });
};

const findByWorkspaceId = (workspaceId, transaction) => {
    return Household.findOne({
        where: { workspaceId },
        transaction
    });
};

const findByIdWithInvitationCode = (id, transaction) => {
    return Household.scope('withInvitationCode').findByPk(
        id,
        { transaction }
    );
};

const findByInvitationCode = (
    invitationCode,
    transaction
) => {
    return Household.findOne({
        where: { invitationCode },
        transaction
    });
};

const findByIdForUpdate = (id, transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    return Household.findByPk(id, {
        transaction,
        lock: transaction.LOCK.UPDATE
    });
};

const findByIdWithInvitationCodeForUpdate = (
    id,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    return Household.scope('withInvitationCode').findByPk(
        id,
        {
            transaction,
            lock: transaction.LOCK.UPDATE
        }
    );
};

const updateById = (id, data, transaction) => {
    return Household.update(data, {
        where: { id },
        transaction
    });
};

const deleteById = (id, transaction) => {
    return Household.destroy({
        where: { id },
        transaction
    });
};

export default {
    create,
    findById,
    findByWorkspaceId,
    findByIdWithInvitationCode,
    findByInvitationCode,
    findByIdForUpdate,
    findByIdWithInvitationCodeForUpdate,
    updateById,
    deleteById
};

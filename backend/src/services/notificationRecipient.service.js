import { createHmac } from 'node:crypto';

import { Op } from 'sequelize';

import {
    User,
    UserPreference
} from '../models/index.js';

import otpConfig from '../config/otp.config.js';

import workspaceRepository
    from '../repositories/workspace.repository.js';

import householdRepository
    from '../repositories/household.repository.js';

import householdMemberRepository
    from '../repositories/householdMember.repository.js';

import {
    isValidPhoneNumber
} from '../utils/phoneNumber.utils.js';

const requireTransaction = (transaction) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }
};

const resolveWorkspaceContext = async (
    workspaceId,
    transaction
) => {
    requireTransaction(transaction);

    const workspace =
        await workspaceRepository.findById(
            workspaceId,
            transaction
        );

    if (!workspace) {
        throw new Error(
            'Notification workspace not found'
        );
    }

    if (workspace.workspaceType === 'PERSONAL') {
        return {
            workspaceId: String(workspace.id),
            workspaceType: 'PERSONAL',
            workspaceName: 'Personal',
            timezone: workspace.timezone,

            members: [
                {
                    userId: String(
                        workspace.createdByUserId
                    ),
                    membershipId: null,
                    joinedAt: null
                }
            ]
        };
    }

    if (
        workspace.workspaceType !== 'HOUSEHOLD'
    ) {
        throw new Error(
            'Unsupported notification workspace type'
        );
    }

    const household =
        await householdRepository.findByWorkspaceId(
            workspace.id,
            transaction
        );

    if (!household) {
        throw new Error(
            'Notification household not found'
        );
    }

    const members =
        await householdMemberRepository
            .findAllByHouseholdId(
                household.id,
                transaction
            );

    return {
        workspaceId: String(workspace.id),
        workspaceType: 'HOUSEHOLD',
        workspaceName: household.name,
        timezone: workspace.timezone,

        members: members.map((member) => ({
            userId: String(member.userId),
            membershipId: String(member.id),
            joinedAt: member.joinedAt
        }))
    };
};

const createRecipientContextKey = ({
    workspaceId,
    userId,
    membershipId,
    preferences
}) => {
    const context = JSON.stringify([
        'MISE_SMS_RECIPIENT_V1',

        String(workspaceId),
        String(userId),
        membershipId,

        preferences.phoneNumber,

        new Date(
            preferences.phoneVerifiedAt
        ).toISOString(),

        new Date(
            preferences.smsConsentAt
        ).toISOString(),

        preferences.smsConsentVersion
    ]);

    return createHmac(
        'sha256',
        otpConfig.secret
    )
        .update(context)
        .digest('hex');
};

const resolveRecipients = async (
    workspaceId,
    transaction,
    eligibleBefore = null
) => {
    requireTransaction(transaction);

    const context =
        await resolveWorkspaceContext(
            workspaceId,
            transaction
        );

    if (context.members.length === 0) {
        return {
            ...context,
            recipients: []
        };
    }

    const membershipByUserId = new Map(
        context.members.map((member) => [
            member.userId,
            member
        ])
    );

    const users = await User.findAll({
        attributes: ['id'],

        where: {
            id: {
                [Op.in]: context.members.map(
                    (member) => member.userId
                )
            },

            emailVerifiedAt: {
                [Op.ne]: null
            }
        },

        include: [
            {
                model: UserPreference,
                as: 'preferences',
                required: true,

                attributes: [
                    'phoneNumber',
                    'phoneVerifiedAt',
                    'smsEnabled',
                    'smsConsentAt',
                    'smsConsentVersion'
                ],

                where: {
                    smsEnabled: 1,

                    phoneNumber: {
                        [Op.ne]: null
                    },

                    phoneVerifiedAt: {
                        [Op.ne]: null
                    },

                    smsConsentAt: {
                        [Op.ne]: null
                    },

                    smsConsentVersion: {
                        [Op.ne]: null
                    }
                }
            }
        ],

        order: [['id', 'ASC']],

        transaction
    });

    const recipients = [];

    for (const user of users) {
        const userId = String(user.id);

        const membership =
            membershipByUserId.get(userId);

        const preferences =
            user.preferences;

        if (
            !membership ||
            !preferences ||
            !isValidPhoneNumber(
                preferences.phoneNumber
            )
        ) {
            continue;
        }

        if (eligibleBefore !== null) {
            const cutoff = new Date(
                eligibleBefore
            ).getTime();

            const consentAt = new Date(
                preferences.smsConsentAt
            ).getTime();

            const verifiedAt = new Date(
                preferences.phoneVerifiedAt
            ).getTime();

            const joinedAt =
                membership.joinedAt == null
                    ? null
                    : new Date(
                        membership.joinedAt
                    ).getTime();

            if (
                !Number.isFinite(cutoff) ||
                !Number.isFinite(consentAt) ||
                !Number.isFinite(verifiedAt) ||
                consentAt >= cutoff ||
                verifiedAt >= cutoff ||
                (
                    context.workspaceType === 'HOUSEHOLD' &&
                    (
                        joinedAt === null ||
                        !Number.isFinite(joinedAt) ||
                        joinedAt >= cutoff
                    )
                )
            ) {
                continue;
            }
        }

        recipients.push({
            userId,

            phoneNumber:
                preferences.phoneNumber,

            recipientContextKey:
                createRecipientContextKey({
                    workspaceId:
                        context.workspaceId,

                    userId,

                    membershipId:
                        membership.membershipId,

                    preferences
                })
        });
    }

    return {
        ...context,
        recipients
    };
};

export default {
    resolveWorkspaceContext,
    resolveRecipients
};
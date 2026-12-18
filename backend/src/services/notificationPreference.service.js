import { sequelize } from '../config/database.js';
import { randomUUID } from 'node:crypto';
import userRepository
    from '../repositories/user.repository.js';
import sessionRepository
    from '../repositories/session.repository.js';
import userPreferenceRepository
    from '../repositories/userPreference.repository.js';

import phoneOtpService
    from './phoneOtp.service.js';

import {
    normalizePhoneNumber,
    maskPhoneNumber
} from '../utils/phoneNumber.utils.js';

import AppError from '../utils/AppError.js';

const serializePreferences = (preferences) => {
    const phoneVerified = Boolean(
        preferences.phoneNumber &&
        preferences.phoneVerifiedAt
    );

    return {
        phoneNumber:
            preferences.phoneNumber ?? null,

        phoneVerified,

        phoneVerifiedAt:
            phoneVerified
                ? preferences.phoneVerifiedAt
                : null,

        smsEnabled: Boolean(
            phoneVerified &&
            preferences.smsEnabled &&
            preferences.smsConsentAt &&
            preferences.smsConsentVersion
        ),

        smsConsentAt:
            preferences.smsConsentAt ?? null
    };
};

const withLockedPreferences = async (
    auth,
    callback
) => {
    return sequelize.transaction(
        async (transaction) => {
            const user =
                await userRepository.findByIdForUpdate(
                    auth.userId,
                    transaction
                );

            if (!user?.emailVerifiedAt) {
                throw new AppError(
                    'Authentication required',
                    401,
                    'UNAUTHORIZED'
                );
            }

            const session =
                await sessionRepository
                    .findActiveByIdForUpdate(
                        auth.sessionId,
                        user.id,
                        transaction
                    );

            if (!session) {
                throw new AppError(
                    'Session is invalid or expired',
                    401,
                    'INVALID_SESSION'
                );
            }

            const preferences =
                await userPreferenceRepository
                    .findByUserId(
                        user.id,
                        transaction
                    );

            if (!preferences) {
                throw new Error(
                    'User preferences not found'
                );
            }

            return callback({
                user,
                session,
                preferences,
                transaction
            });
        }
    );
};

const requestPhoneOtp = async (
    auth,
    data
) => {
    const phoneNumber =
        normalizePhoneNumber(
            data.phoneNumber
        );

    const challenge =
        await withLockedPreferences(
            auth,

            async ({
                user,
                session,
                preferences,
                transaction
            }) => {
                if (
                    preferences.phoneNumber ===
                        phoneNumber &&
                    preferences.phoneVerifiedAt
                ) {
                    throw new AppError(
                        'Phone number is already verified',
                        409,
                        'PHONE_ALREADY_VERIFIED'
                    );
                }

                const challengeId = randomUUID();

                const issuedChallenge =
                    await phoneOtpService.issueOtp({
                        userId: user.id,
                        sessionId: session.id,
                        phoneNumber,
                        challengeId
                    });

                await userPreferenceRepository
                    .updateByUserId(
                        user.id,
                        {
                            phoneVerifiedAt: null,
                            phoneOtpChallengeId: challengeId,
                            smsEnabled: 0,
                            smsConsentAt: null,
                            smsConsentVersion: null
                        },
                        transaction
                    );

                return issuedChallenge;
            }
        );

    const delivery =
        await phoneOtpService.deliverOtp(
            challenge
        );

    return {
        maskedPhoneNumber:
            maskPhoneNumber(phoneNumber),

        ...delivery
    };
};

const verifyPhoneOtp = async (
    auth,
    data
) => {
    const phoneNumber =
        normalizePhoneNumber(
            data.phoneNumber
        );

    return withLockedPreferences(
        auth,

        async ({
            user,
            session,
            preferences,
            transaction
        }) => {
            if (!preferences.phoneOtpChallengeId) {
                throw new AppError(
                    'Verification code expired or already used',
                    400,
                    'PHONE_OTP_EXPIRED'
                );
            }
            await phoneOtpService.verifyOtp({
                userId: user.id,
                sessionId: session.id,
                phoneNumber,

                challengeId:
                    preferences.phoneOtpChallengeId,

                code: data.code
            });

            const now = new Date();

            const updates = {
                phoneNumber,
                phoneVerifiedAt: now,
                phoneOtpChallengeId: null,
                smsEnabled: 0,
                smsConsentAt: null,
                smsConsentVersion: null
            };

            await userPreferenceRepository
                .updateByUserId(
                    user.id,
                    updates,
                    transaction
                );

            return serializePreferences(
                updates
            );
        }
    );
};

const removePhoneNumber = async (auth) => {
    return withLockedPreferences(
        auth,

        async ({
            user,
            transaction
        }) => {
            const updates = {
                phoneNumber: null,
                phoneVerifiedAt: null,
                phoneOtpChallengeId: null,
                smsEnabled: 0,
                smsConsentAt: null,
                smsConsentVersion: null
            };

            await userPreferenceRepository
                .updateByUserId(
                    user.id,
                    updates,
                    transaction
                );

            return serializePreferences(
                updates
            );
        }
    );
};

const getPreferences = async (userId) => {
    const preferences =
        await userPreferenceRepository
            .findByUserId(userId);

    if (!preferences) {
        throw new AppError(
            'User preferences not found',
            404,
            'USER_PREFERENCES_NOT_FOUND'
        );
    }

    return serializePreferences(
        preferences
    );
};

const updatePreferences = async (
    auth,
    data
) => {
    return withLockedPreferences(
        auth,

        async ({
            user,
            preferences,
            transaction
        }) => {
            if (
                typeof data.smsEnabled !== 'boolean'
            ) {
                throw new AppError(
                    'Invalid SMS preference',
                    400,
                    'INVALID_SMS_PREFERENCE'
                );
            }

            const currentPreferences =
                serializePreferences(
                    preferences
                );

            if (
                data.smsEnabled &&
                !currentPreferences.phoneVerified
            ) {
                throw new AppError(
                    'Verify your phone number before enabling SMS alerts',
                    409,
                    'PHONE_VERIFICATION_REQUIRED'
                );
            }

            const updates = {
                smsEnabled:
                    data.smsEnabled ? 1 : 0,

                smsConsentAt:
                    data.smsEnabled
                        ? (
                            currentPreferences.smsEnabled
                                ? currentPreferences.smsConsentAt
                                : new Date()
                        )
                        : null,

                smsConsentVersion:
                    data.smsEnabled
                        ? (
                            currentPreferences.smsEnabled &&
                            preferences.smsConsentVersion
                                ? preferences.smsConsentVersion
                                : randomUUID()
                        )
                        : null
            };

            await userPreferenceRepository
                .updateByUserId(
                    user.id,
                    updates,
                    transaction
                );

            return serializePreferences({
                phoneNumber:
                    preferences.phoneNumber,

                phoneVerifiedAt:
                    preferences.phoneVerifiedAt,

                ...updates
            });
        }
    );
};

export default {
    requestPhoneOtp,
    verifyPhoneOtp,
    removePhoneNumber,
    getPreferences,
    updatePreferences
};
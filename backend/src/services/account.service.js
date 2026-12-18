import { sequelize } from '../config/database.js';

import userRepository
    from '../repositories/user.repository.js';

import sessionRepository
    from '../repositories/session.repository.js';

import {
    serializeUser
} from '../utils/user.serializer.js';

import AppError from '../utils/AppError.js';
import {
    hashPassword,
    verifyPassword
} from '../utils/password.utils.js';

import {
    OTP_PURPOSES
} from '../config/otp.config.js';

import otpService from './otp.service.js';
const usernameAlreadyExists = () => {
    return new AppError(
        'Username already exists',
        409,
        'USERNAME_ALREADY_EXISTS'
    );
};

const withLockedAccount = async (
    auth,
    callback,
    withPassword = false
) => {
    return sequelize.transaction(
        async (transaction) => {
            const user = withPassword
                ? await userRepository
                    .findByIdWithPasswordForUpdate(
                        auth.userId,
                        transaction
                    )
                : await userRepository
                    .findByIdForUpdate(
                        auth.userId,
                        transaction
                    );

            if (!user) {
                throw new AppError(
                    'Authentication required',
                    401,
                    'UNAUTHORIZED'
                );
            }

            if (!user.emailVerifiedAt) {
                throw new AppError(
                    'Email verification is required',
                    403,
                    'EMAIL_NOT_VERIFIED'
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

            return callback({
                user,
                session,
                transaction
            });
        }
    );
};

const updateProfile = async (
    auth,
    data
) => {
    return withLockedAccount(
        auth,

        async ({
            user,
            transaction
        }) => {
            if (
                data.firstName === undefined &&
                data.lastName === undefined
            ) {
                throw new AppError(
                    'At least one name must be provided',
                    400,
                    'INVALID_PROFILE_UPDATE'
                );
            }

            const updates = {};

            if (
                data.firstName !== undefined &&
                data.firstName !== user.firstName
            ) {
                updates.firstName =
                    data.firstName;
            }

            if (
                data.lastName !== undefined &&
                data.lastName !== user.lastName
            ) {
                updates.lastName =
                    data.lastName;
            }

            if (Object.keys(updates).length === 0) {
                return {
                    user: serializeUser(user)
                };
            }

            await userRepository.updateById(
                user.id,
                updates,
                transaction
            );

            const updatedUser =
                await userRepository.findById(
                    user.id,
                    transaction
                );

            return {
                user: serializeUser(
                    updatedUser
                )
            };
        }
    );
};

const updateUsername = async (
    auth,
    data
) => {
    return withLockedAccount(
        auth,

        async ({
            user,
            transaction
        }) => {
            const username = data.username;

            if (username === user.username) {
                return {
                    user: serializeUser(user)
                };
            }

            const existingUser =
                await userRepository.findByUsername(
                    username,
                    transaction
                );

            if (
                existingUser &&
                String(existingUser.id) !==
                    String(user.id)
            ) {
                throw usernameAlreadyExists();
            }

            try {
                await userRepository.updateById(
                    user.id,
                    {
                        username
                    },
                    transaction
                );
            } catch (error) {
                if (
                    error.name ===
                    'SequelizeUniqueConstraintError'
                ) {
                    throw usernameAlreadyExists();
                }

                throw error;
            }

            const updatedUser =
                await userRepository.findById(
                    user.id,
                    transaction
                );

            return {
                user: serializeUser(
                    updatedUser
                )
            };
        }
    );
};

const requireCurrentPassword = async (
    user,
    currentPassword
) => {
    if (
        !await verifyPassword(
            currentPassword,
            user.passwordHash
        )
    ) {
        throw new AppError(
            'Current password is incorrect',
            403,
            'INVALID_CURRENT_PASSWORD'
        );
    }
};

const changePassword = async (
    auth,
    data
) => {
    return withLockedAccount(
        auth,

        async ({
            user,
            transaction
        }) => {
            await requireCurrentPassword(
                user,
                data.currentPassword
            );

            if (
                await verifyPassword(
                    data.newPassword,
                    user.passwordHash
                )
            ) {
                throw new AppError(
                    'New password must be different from the current password',
                    400,
                    'PASSWORD_UNCHANGED'
                );
            }

            const passwordHash =
                await hashPassword(
                    data.newPassword
                );

            await userRepository.updateById(
                user.id,
                {
                    passwordHash
                },
                transaction
            );

            await sessionRepository
                .revokeAllForUser(
                    user.id,
                    transaction
                );

            return {
                passwordChanged: true,
                loginRequired: true
            };
        },

        true
    );
};
const emailAlreadyExists = () => {
    return new AppError(
        'Email address already registered',
        409,
        'EMAIL_ALREADY_EXISTS'
    );
};
const requireAvailableEmail = async (
    user,
    newEmail,
    transaction
) => {
    if (
        newEmail ===
        user.email.trim().toLowerCase()
    ) {
        throw new AppError(
            'New email must be different from the current email',
            400,
            'EMAIL_UNCHANGED'
        );
    }

    const existingUser =
        await userRepository.findByEmail(
            newEmail,
            transaction
        );

    if (
        existingUser &&
        String(existingUser.id) !==
            String(user.id)
    ) {
        throw emailAlreadyExists();
    }
};
const getEmailChangeCredentialContext = (
    user,
    session
) => {
    return JSON.stringify([
        'EMAIL_CHANGE_CONTEXT_V1',

        String(user.id),

        String(session.id),

        user.email.trim().toLowerCase(),

        user.passwordHash
    ]);
};
const requestEmailChangeOtp = async (
    auth,
    data
) => {
    const newEmail =
        data.newEmail.trim().toLowerCase();

    const challenge =
        await withLockedAccount(
            auth,

            async ({
                user,
                session,
                transaction
            }) => {
                await requireCurrentPassword(
                    user,
                    data.currentPassword
                );

                await requireAvailableEmail(
                    user,
                    newEmail,
                    transaction
                );

                return {
                    userId: String(user.id),

                    email: newEmail,

                    purpose:
                        OTP_PURPOSES.EMAIL_CHANGE,

                    credentialContext:
                        getEmailChangeCredentialContext(
                            user,
                            session
                        )
                };
            },

            true
        );

    const otp =
        await otpService.sendOtp(
            challenge
        );

    return {
        email: newEmail,
        verificationRequired: true,
        ...otp
    };
};
const verifyEmailChangeOtp = async (
    auth,
    data
) => {
    const newEmail =
        data.newEmail.trim().toLowerCase();

    return withLockedAccount(
        auth,

        async ({
            user,
            session,
            transaction
        }) => {
            await requireCurrentPassword(
                user,
                data.currentPassword
            );

            await requireAvailableEmail(
                user,
                newEmail,
                transaction
            );

            await otpService.verifyOtp({
                userId: user.id,

                email: newEmail,

                purpose:
                    OTP_PURPOSES.EMAIL_CHANGE,

                code: data.code,

                credentialContext:
                    getEmailChangeCredentialContext(
                        user,
                        session
                    )
            });

            const now = new Date();

            const passwordHash =
                await hashPassword(
                    data.currentPassword
                );

            try {
                await userRepository.updateById(
                    user.id,

                    {
                        email: newEmail,

                        emailVerifiedAt: now,

                        passwordHash
                    },

                    transaction
                );
            } catch (error) {
                if (
                    error.name ===
                    'SequelizeUniqueConstraintError'
                ) {
                    throw emailAlreadyExists();
                }

                throw error;
            }

            await sessionRepository
                .revokeAllForUser(
                    user.id,
                    transaction
                );

            const updatedUser =
                await userRepository.findById(
                    user.id,
                    transaction
                );

            return {
                user: serializeUser(
                    updatedUser
                ),

                emailChanged: true,

                loginRequired: true
            };
        },

        true
    );
};

export default {
    updateProfile,
    updateUsername,
    changePassword,
    requestEmailChangeOtp,
    verifyEmailChangeOtp
};
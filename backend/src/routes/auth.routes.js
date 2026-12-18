
import { Router } from 'express';

import authController from '../controllers/auth.controller.js';
import authenticate from '../middleware/auth.middleware.js';
import validate from '../middleware/validate.middleware.js';
import {
    authRateLimits,
    createRateLimiter
} from '../middleware/rateLimit.middleware.js';

import {
    registerSchema,
    loginSchema,
    verifyEmailSchema,
    resendOtpSchema,
    forgotPasswordSchema,
    verifyResetOtpSchema,
    resetPasswordSchema,
    refreshTokenSchema,
    updateProfileSchema,
    updateUsernameSchema,
    changePasswordSchema,
    requestEmailChangeOtpSchema,
    verifyEmailChangeOtpSchema
} from '../validators/auth.validation.js';

const router = Router();

const accountProfileUserLimit = createRateLimiter({
    scope: 'account-profile-user',
    limit: 30,
    windowSeconds: 900,
    getIdentity: (req) => req.auth.userId
});

const accountSensitiveIpLimit = createRateLimiter({
    scope: 'account-sensitive-ip',
    limit: 30,
    windowSeconds: 900
});

const accountSensitiveUserLimit = createRateLimiter({
    scope: 'account-sensitive-user',
    limit: 10,
    windowSeconds: 900,
    getIdentity: (req) => req.auth.userId
});

router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
});

router.post(
    '/register',
    authRateLimits.register,
    validate({ body: registerSchema }),
    authController.register
);

router.post(
    '/verify-email',
    authRateLimits.otpVerify,
    validate({ body: verifyEmailSchema }),
    authController.verifyEmail
);

router.post(
    '/resend-otp',
    authRateLimits.otpRequest,
    validate({ body: resendOtpSchema }),
    authController.resendOtp
);

router.post(
    '/login',
    authRateLimits.login,
    validate({ body: loginSchema }),
    authRateLimits.loginIdentity,
    authController.login
);

router.post(
    '/forgot-password',
    authRateLimits.otpRequest,
    validate({ body: forgotPasswordSchema }),
    authController.forgotPassword
);

router.post(
    '/verify-reset-otp',
    authRateLimits.otpVerify,
    validate({ body: verifyResetOtpSchema }),
    authController.verifyResetOtp
);

router.post(
    '/reset-password',
    authRateLimits.resetPassword,
    validate({ body: resetPasswordSchema }),
    authController.resetPassword
);

router.post(
    '/refresh',
    authRateLimits.refresh,
    validate({ body: refreshTokenSchema }),
    authController.refresh
);

router.post(
    '/logout',
    authenticate,
    authController.logout
);

router.get(
    '/me',
    authenticate,
    authController.getMe
);

router.patch(
    '/profile',

    authenticate,
    accountProfileUserLimit,

    validate({
        body: updateProfileSchema
    }),

    authController.updateProfile
);

router.patch(
    '/username',

    authenticate,
    accountProfileUserLimit,

    validate({
        body: updateUsernameSchema
    }),

    authController.updateUsername
);

router.patch(
    '/password',

    authenticate,
    accountSensitiveIpLimit,
    accountSensitiveUserLimit,

    validate({
        body: changePasswordSchema
    }),

    authController.changePassword
);

router.post(
    '/email/request-otp',

    authenticate,
    accountSensitiveIpLimit,
    accountSensitiveUserLimit,

    validate({
        body: requestEmailChangeOtpSchema
    }),

    authController.requestEmailChangeOtp
);

router.post(
    '/email/verify-otp',

    authenticate,
    accountSensitiveIpLimit,
    accountSensitiveUserLimit,

    validate({
        body: verifyEmailChangeOtpSchema
    }),

    authController.verifyEmailChangeOtp
);

export default router;

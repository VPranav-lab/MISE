import { Router } from 'express';

import notificationController
    from '../controllers/notification.controller.js';

import authenticate
    from '../middleware/auth.middleware.js';

import validate
    from '../middleware/validate.middleware.js';

import {
    createRateLimiter
} from '../middleware/rateLimit.middleware.js';

import {
    requestPhoneOtpSchema,
    verifyPhoneOtpSchema,
    updateNotificationPreferencesSchema
} from '../validators/notification.validation.js';

const router = Router();

const phoneOtpRequestIpLimit = createRateLimiter({
    scope: 'phone-otp-request-ip',
    limit: 20,
    windowSeconds: 900
});

const phoneOtpVerifyIpLimit = createRateLimiter({
    scope: 'phone-otp-verify-ip',
    limit: 30,
    windowSeconds: 900
});

const phoneOtpVerifyUserLimit = createRateLimiter({
    scope: 'phone-otp-verify-user',
    limit: 20,
    windowSeconds: 900,
    getIdentity: (req) => req.auth.userId
});

const phoneOtpGatewayLimit = createRateLimiter({
    scope: 'phone-otp-gateway',
    limit: 30,
    windowSeconds: 3600,
    getIdentity: () => 'smsgate'
});

router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
});

router.use(authenticate);

router.get(
    '/preferences',
    notificationController.getPreferences
);

router.post(
    '/phone/request-otp',

    phoneOtpRequestIpLimit,

    validate({
        body: requestPhoneOtpSchema
    }),

    phoneOtpGatewayLimit,

    notificationController.requestPhoneOtp
);

router.post(
    '/phone/verify-otp',

    phoneOtpVerifyIpLimit,
    phoneOtpVerifyUserLimit,

    validate({
        body: verifyPhoneOtpSchema
    }),

    notificationController.verifyPhoneOtp
);

router.delete(
    '/phone',
    notificationController.removePhoneNumber
);

router.patch(
    '/preferences',

    validate({
        body: updateNotificationPreferencesSchema
    }),

    notificationController.updatePreferences
);

export default router;
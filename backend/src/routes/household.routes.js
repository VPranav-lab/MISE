
import { Router } from 'express';

import householdController from '../controllers/household.controller.js';

import authenticate from '../middleware/auth.middleware.js';
import requireOnboarding from '../middleware/onboarding.middleware.js';
import validate from '../middleware/validate.middleware.js';

import {
    createRateLimiter
} from '../middleware/rateLimit.middleware.js';

import {
    createHouseholdSchema,
    sendInvitationSchema,
    joinHouseholdSchema,
    invitationParamsSchema,
    acceptInvitationSchema,
    renameHouseholdSchema,
    memberParamsSchema,
    transferAdminSchema,
    deleteHouseholdSchema
} from '../validators/household.validation.js';

const router = Router();

const invitationRateLimit = createRateLimiter({
    scope: 'household-invitations',
    limit: 20,
    windowSeconds: 3600,
    getIdentity: (req) => req.auth.userId
});

const joinRateLimit = createRateLimiter({
    scope: 'household-join',
    limit: 20,
    windowSeconds: 900,
    getIdentity: (req) => req.auth.userId
});

const joinIpRateLimit = createRateLimiter({
    scope: 'household-join-ip',
    limit: 60,
    windowSeconds: 900
});

router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
});

router.use(authenticate);

router.post(
    '/',
    validate({ body: createHouseholdSchema }),
    householdController.createHousehold
);

router.post(
    '/join',
    joinIpRateLimit,
    joinRateLimit,
    validate({ body: joinHouseholdSchema }),
    householdController.joinHousehold
);

router.get(
    '/current',
    requireOnboarding,
    householdController.getCurrentHousehold
);

router.patch(
    '/current',
    requireOnboarding,
    validate({ body: renameHouseholdSchema }),
    householdController.renameHousehold
);

router.delete(
    '/current',
    requireOnboarding,
    validate({ body: deleteHouseholdSchema }),
    householdController.deleteHousehold
);

router.get(
    '/current/members',
    requireOnboarding,
    householdController.getHouseholdMembers
);

router.delete(
    '/current/members/:userId',
    requireOnboarding,
    validate({ params: memberParamsSchema }),
    householdController.removeMember
);

router.post(
    '/current/leave',
    requireOnboarding,
    householdController.leaveHousehold
);

router.post(
    '/current/transfer-admin',
    requireOnboarding,
    validate({ body: transferAdminSchema }),
    householdController.transferAdministration
);

router.get(
    '/current/invitation-code',
    requireOnboarding,
    householdController.getInvitationCode
);

router.post(
    '/current/invitation-code/regenerate',
    requireOnboarding,
    householdController.regenerateInvitationCode
);

router.post(
    '/current/invitations',
    requireOnboarding,
    invitationRateLimit,
    validate({ body: sendInvitationSchema }),
    householdController.sendInvitation
);

router.get(
    '/current/invitations',
    requireOnboarding,
    householdController.getSentInvitations
);

router.get(
    '/invitations/received',
    householdController.getReceivedInvitations
);

router.post(
    '/invitations/:invitationId/accept',
    validate({
        params: invitationParamsSchema,
        body: acceptInvitationSchema
    }),
    householdController.acceptInvitation
);

router.post(
    '/invitations/:invitationId/decline',
    validate({
        params: invitationParamsSchema
    }),
    householdController.declineInvitation
);

export default router;

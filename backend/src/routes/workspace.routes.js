
import { Router } from 'express';

import workspaceController from '../controllers/workspace.controller.js';
import authenticate from '../middleware/auth.middleware.js';
import validate from '../middleware/validate.middleware.js';

import {
    personalOnboardingSchema
} from '../validators/workspace.validation.js';

const router = Router();

router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
});

router.use(authenticate);

router.get(
    '/context',
    workspaceController.getContext
);

router.post(
    '/onboarding/personal',
    validate({ body: personalOnboardingSchema }),
    workspaceController.completePersonalOnboarding
);

export default router;

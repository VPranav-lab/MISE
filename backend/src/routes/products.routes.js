
import { Router } from 'express';

import productsController from '../controllers/products.controller.js';

import authenticate from '../middleware/auth.middleware.js';
import requireOnboarding from '../middleware/onboarding.middleware.js';
import requireWorkspace from '../middleware/workspace.middleware.js';
import validate from '../middleware/validate.middleware.js';

import {
    barcodeParamsSchema
} from '../validators/products.validation.js';

const router = Router();

router.use(authenticate);
router.use(requireOnboarding);
router.use(requireWorkspace);

router.get(
    '/barcode/:barcode',
    validate({
        params: barcodeParamsSchema
    }),
    productsController.lookupBarcode
);

export default router;

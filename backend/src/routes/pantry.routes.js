
import { Router } from 'express';

import pantryController from '../controllers/pantry.controller.js';

import pantryImageController from '../controllers/pantryImage.controller.js';
import uploadPantryImage from '../middleware/uploadPantryImage.middleware.js';

import {
    pantryItemImageParamsSchema
} from '../validators/pantryImage.validation.js';
import authenticate from '../middleware/auth.middleware.js';
import requireOnboarding from '../middleware/onboarding.middleware.js';
import requireWorkspace from '../middleware/workspace.middleware.js';
import validate from '../middleware/validate.middleware.js';

import {
    createPantryItemSchema,
    pantryQuerySchema,
    pantryItemParamsSchema,
    pantryBatchParamsSchema,
    addPantryBatchSchema,
    consumeQuantitySchema,
    updatePantryBatchSchema,
    updatePantryItemSchema,
    deletePantryItemSchema
} from '../validators/pantry.validation.js';

const router = Router();

router.use((req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
});

router.use(authenticate);
router.use(requireOnboarding);
router.use(requireWorkspace);

router.get(
    '/items',
    validate({
        query: pantryQuerySchema
    }),
    pantryController.getPantryItems
);

router.post(
    '/items',
    validate({
        body: createPantryItemSchema
    }),
    pantryController.createPantryItem
);

router.get(
    '/items/:itemId',
    validate({
        params: pantryItemParamsSchema
    }),
    pantryController.getPantryItem
);

router.patch(
    '/items/:itemId',
    validate({
        params: pantryItemParamsSchema,
        body: updatePantryItemSchema
    }),
    pantryController.updatePantryItem
);

router.delete(
    '/items/:itemId',
    validate({
        params: pantryItemParamsSchema,
        body: deletePantryItemSchema
    }),
    pantryController.deletePantryItem
);

router.post(
    '/items/:itemId/batches',
    validate({
        params: pantryItemParamsSchema,
        body: addPantryBatchSchema
    }),
    pantryController.addPantryBatch
);

router.post(
    '/items/:itemId/consume',
    validate({
        params: pantryItemParamsSchema,
        body: consumeQuantitySchema
    }),
    pantryController.consumePantryQuantity
);

router.patch(
    '/items/:itemId/batches/:batchId',
    validate({
        params: pantryBatchParamsSchema,
        body: updatePantryBatchSchema
    }),
    pantryController.updatePantryBatch
);

router.delete(
    '/items/:itemId/batches/:batchId',
    validate({
        params: pantryBatchParamsSchema
    }),
    pantryController.deletePantryBatch
);



router.post(
    '/items/:itemId/image',
    validate({
        params: pantryItemParamsSchema
    }),
    uploadPantryImage,
    pantryImageController.uploadImage
);

router.delete(
    '/items/:itemId/image',
    validate({
        params: pantryItemParamsSchema
    }),
    pantryImageController.deleteImage
);



export default router;

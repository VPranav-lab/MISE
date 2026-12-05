import { Router } from 'express';

import shoppingController
    from '../controllers/shopping.controller.js';

import monthlyPlanController
    from '../controllers/monthlyPlan.controller.js';

import authenticate
    from '../middleware/auth.middleware.js';

import requireOnboarding
    from '../middleware/onboarding.middleware.js';

import requireWorkspace
    from '../middleware/workspace.middleware.js';

import validate
    from '../middleware/validate.middleware.js';

import {
    shoppingItemParamsSchema,
    createShoppingItemSchema,
    updateShoppingItemSchema,
    assignShoppingBuyerSchema,
    emptyShoppingActionBodySchema,
    restockShoppingItemSchema,
    monthlyPlanQuerySchema,
    createMonthlyPlanItemSchema,
    updateMonthlyPlanItemSchema
} from '../validators/shopping.validation.js';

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
    shoppingController.getQuickShoppingList
);

router.post(
    '/items',
    validate({
        body: createShoppingItemSchema
    }),
    shoppingController.createShoppingItem
);

router.get(
    '/items/:itemId',
    validate({
        params: shoppingItemParamsSchema
    }),
    shoppingController.getShoppingItem
);

router.patch(
    '/items/:itemId',
    validate({
        params: shoppingItemParamsSchema,
        body: updateShoppingItemSchema
    }),
    shoppingController.updateShoppingItem
);

router.delete(
    '/items/:itemId',
    validate({
        params: shoppingItemParamsSchema
    }),
    shoppingController.deleteShoppingItem
);

router.post(
    '/items/:itemId/claim',
    validate({
        params: shoppingItemParamsSchema,
        body: emptyShoppingActionBodySchema
    }),
    shoppingController.claimShoppingItem
);

router.post(
    '/items/:itemId/assign',
    validate({
        params: shoppingItemParamsSchema,
        body: assignShoppingBuyerSchema
    }),
    shoppingController.assignShoppingItem
);

router.post(
    '/items/:itemId/release',
    validate({
        params: shoppingItemParamsSchema,
        body: emptyShoppingActionBodySchema
    }),
    shoppingController.releaseShoppingItem
);

router.post(
    '/items/:itemId/purchase',
    validate({
        params: shoppingItemParamsSchema,
        body: emptyShoppingActionBodySchema
    }),
    shoppingController.purchaseShoppingItem
);

router.post(
    '/items/:itemId/restock',
    validate({
        params: shoppingItemParamsSchema,
        body: restockShoppingItemSchema
    }),
    shoppingController.restockShoppingItem
);

router.get(
    '/monthly',
    validate({
        query: monthlyPlanQuerySchema
    }),
    monthlyPlanController.getMonthlyPlan
);

router.post(
    '/monthly/items',
    validate({
        body: createMonthlyPlanItemSchema
    }),
    monthlyPlanController.createMonthlyPlanItem
);

router.patch(
    '/monthly/items/:itemId',
    validate({
        params: shoppingItemParamsSchema,
        body: updateMonthlyPlanItemSchema
    }),
    monthlyPlanController.updateMonthlyPlanItem
);

router.delete(
    '/monthly/items/:itemId',
    validate({
        params: shoppingItemParamsSchema
    }),
    monthlyPlanController.deleteMonthlyPlanItem
);

export default router;
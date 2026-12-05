import shoppingService
    from '../services/shopping.service.js';
import shoppingLifecycleService
    from '../services/shoppingLifecycle.service.js';
const getQuickShoppingList = async (
    req,
    res
) => {
    const data =
        await shoppingService.getQuickShoppingList(
            req.auth.userId,
            req.workspace.id
        );

    return res.status(200).json({
        success: true,
        message: 'Quick shopping list retrieved successfully',
        data
    });
};

const createShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingService.createShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.body
        );

    return res.status(201).json({
        success: true,
        message: 'Shopping item created successfully',
        data
    });
};

const getShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingService.getShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item retrieved successfully',
        data
    });
};

const updateShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingService.updateShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: data.changed
            ? 'Shopping item updated successfully'
            : 'Shopping item is unchanged',
        data
    });
};

const deleteShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingService.deleteShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item deleted successfully',
        data
    });
};

const claimShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingLifecycleService.claimShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item claimed successfully',
        data
    });
};

const assignShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingLifecycleService.assignShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId,
            req.validated.body.userId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping buyer assigned successfully',
        data
    });
};

const releaseShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingLifecycleService.releaseShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item released successfully',
        data
    });
};

const purchaseShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingLifecycleService.purchaseShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item marked as purchased',
        data
    });
};

const restockShoppingItem = async (
    req,
    res
) => {
    const data =
        await shoppingLifecycleService.restockShoppingItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: 'Shopping item restocked successfully',
        data
    });
};

export default {
    getQuickShoppingList,
    createShoppingItem,
    getShoppingItem,
    updateShoppingItem,
    deleteShoppingItem,
    claimShoppingItem,
    assignShoppingItem,
    releaseShoppingItem,
    purchaseShoppingItem,
    restockShoppingItem
};
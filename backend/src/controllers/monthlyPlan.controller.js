import monthlyPlanService
    from '../services/monthlyPlan.service.js';

const getMonthlyPlan = async (
    req,
    res
) => {
    const data =
        await monthlyPlanService.getMonthlyPlan(
            req.auth.userId,
            req.workspace.id,
            req.validated.query
        );

    return res.status(200).json({
        success: true,
        message: 'Monthly plan retrieved successfully',
        data
    });
};

const createMonthlyPlanItem = async (
    req,
    res
) => {
    const data =
        await monthlyPlanService.createMonthlyPlanItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.body
        );

    return res.status(201).json({
        success: true,
        message: 'Monthly plan item created successfully',
        data
    });
};

const updateMonthlyPlanItem = async (
    req,
    res
) => {
    const data =
        await monthlyPlanService.updateMonthlyPlanItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: data.changed
            ? 'Monthly plan item updated successfully'
            : 'Monthly plan item is unchanged',
        data
    });
};

const deleteMonthlyPlanItem = async (
    req,
    res
) => {
    const data =
        await monthlyPlanService.deleteMonthlyPlanItem(
            req.auth.userId,
            req.workspace.id,
            req.validated.params.itemId
        );

    return res.status(200).json({
        success: true,
        message: 'Monthly plan item deleted successfully',
        data
    });
};

export default {
    getMonthlyPlan,
    createMonthlyPlanItem,
    updateMonthlyPlanItem,
    deleteMonthlyPlanItem
};
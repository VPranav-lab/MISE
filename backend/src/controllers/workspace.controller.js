
import workspaceService from '../services/workspace.service.js';

const getContext = async (req, res) => {
    const data = await workspaceService.getContext(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Workspace context retrieved successfully',
        data
    });
};

const completePersonalOnboarding = async (req, res) => {
    const data =
        await workspaceService.completePersonalOnboarding(
            req.auth.userId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: 'Personal workspace activated successfully',
        data
    });
};

export default {
    getContext,
    completePersonalOnboarding
};

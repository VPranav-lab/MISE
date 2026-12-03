
import workspaceAccessService from '../services/workspaceAccess.service.js';

import AppError from '../utils/AppError.js';

const requireWorkspace = async (req, res, next) => {
    if (!req.auth?.userId) {
        throw new AppError(
            'Authentication required',
            401,
            'AUTHENTICATION_REQUIRED'
        );
    }

    const workspaceId = req.get('X-Workspace-Id');

    const workspace =
        await workspaceAccessService.authorizeWorkspace(
            req.auth.userId,
            workspaceId
        );

    req.workspace = workspace;

    return next();
};

export default requireWorkspace;

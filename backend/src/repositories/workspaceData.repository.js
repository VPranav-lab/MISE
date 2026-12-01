
import {
    ShoppingItem,
    MonthlyPlanItem,
    MonthlyPlan,
    Alert,
    PantryItem
} from '../models/index.js';

const countPendingRestocks = (
    workspaceId,
    userId,
    transaction
) => {
    return ShoppingItem.count({
        where: {
            workspaceId,
            assignedTo: userId,
            status: 'PURCHASED_AWAITING_PANTRY'
        },
        transaction
    });
};

const releaseMemberClaims = (
    workspaceId,
    userId,
    transaction
) => {
    return ShoppingItem.update(
        {
            status: 'TO_BUY',
            assignedTo: null,
            claimedAt: null
        },
        {
            where: {
                workspaceId,
                assignedTo: userId,
                status: 'CLAIMED'
            },
            transaction
        }
    );
};

const deleteWorkspaceData = async (
    workspaceId,
    transaction
) => {
    if (!transaction) {
        throw new Error('Transaction is required');
    }

    const options = {
        where: { workspaceId },
        transaction
    };

    await ShoppingItem.destroy(options);
    await MonthlyPlanItem.destroy(options);
    await MonthlyPlan.destroy(options);
    await Alert.destroy(options);
    await PantryItem.destroy(options);
};

export default {
    countPendingRestocks,
    releaseMemberClaims,
    deleteWorkspaceData
};

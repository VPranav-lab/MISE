import monthlyPlanRuntimeService
    from './monthlyPlanRuntime.service.js';

import ingredientService
    from './ingredient.service.js';

import monthlyPlanRepository
    from '../repositories/monthlyPlan.repository.js';

import monthlyPlanItemRepository
    from '../repositories/monthlyPlanItem.repository.js';

import AppError from '../utils/AppError.js';

import {
    MONTHLY_PLAN_STATUSES,
    MONTHLY_PLAN_PRIORITIES
} from '../config/monthlyPlan.config.js';

import {
    SHOPPING_LISTS,
    SHOPPING_STATUSES,
    SHOPPING_SOURCES
} from '../config/shopping.config.js';

import {
    getCurrentMonthlyPeriod,
    getMonthlyPlanWindow,
    isMonthlyPeriodInWindow,
    getMonthlyPlanDeadline,
    getNextMonthlyPeriod
} from '../utils/monthlyPlanCalendar.utils.js';

import {
    normalizeQuantity,
    isQuantityCompatibleWithUnit
} from '../utils/quantity.utils.js';

import {
    serializeMonthlyPlanItem,
    getMonthlyPlanItemPermissions
} from '../utils/monthlyPlanItem.serializer.js';
import monthlyPlanTimingService
    from './monthlyPlanTiming.service.js';
const assertPeriodInWindow = (
    period,
    workspace,
    now
) => {
    if (
        !isMonthlyPeriodInWindow(
            period,
            workspace.timezone,
            now
        )
    ) {
        throw new AppError(
            'Monthly plan is outside the accessible planning window',
            400,
            'MONTHLY_PLAN_OUTSIDE_WINDOW'
        );
    }
};

const assertPlanOpen = (status) => {
    if (
        status !== MONTHLY_PLAN_STATUSES.PLANNING &&
        status !== MONTHLY_PLAN_STATUSES.ACTIVE
    ) {
        throw new AppError(
            'Closed monthly plans are read-only',
            409,
            'MONTHLY_PLAN_CLOSED'
        );
    }
};

const monthlyItemNotFound = () => {
    return new AppError(
        'Monthly plan item not found',
        404,
        'MONTHLY_PLAN_ITEM_NOT_FOUND'
    );
};

const resolvePlanContext = async (
    workspace,
    period,
    now,
    transaction
) => {
    assertPeriodInWindow(
        period,
        workspace,
        now
    );

    const plan =
        await monthlyPlanRepository.findByPeriodForUpdate(
            workspace.id,
            period.year,
            period.month,
            transaction
        );

    let timezone =
        plan?.planTimezone ?? workspace.timezone;

    if (!plan) {
        const nextPeriod =
            getNextMonthlyPeriod(period);

        const successorPlan =
            await monthlyPlanRepository
                .findByPeriodForUpdate(
                    workspace.id,
                    nextPeriod.year,
                    nextPeriod.month,
                    transaction
                );

        if (successorPlan) {
            timezone = successorPlan.planTimezone;
        }
    }

    const deadlineAt = plan
        ? new Date(plan.deadlineAt)
        : getMonthlyPlanDeadline(
            period,
            timezone
        );

    const status =
        await monthlyPlanTimingService.resolveEffectiveStatus(
            workspace.id,
            plan ?? {
                planYear: period.year,
                planMonth: period.month,
                planTimezone: timezone,
                deadlineAt,
                status: MONTHLY_PLAN_STATUSES.PLANNING
            },
            now,
            transaction
        );

    return {
        plan,
        status,
        timezone,
        deadlineAt
    };
};

const getItemResponse = async (
    workspace,
    plan,
    status,
    itemId,
    transaction
) => {
    const item =
        await monthlyPlanItemRepository.findByIdWithDetails(
            workspace.id,
            itemId,
            transaction
        );

    if (!item) {
        throw monthlyItemNotFound();
    }

    return {
        workspaceId: workspace.id,
        planId: String(plan.id),
        planStatus: status,
        item: serializeMonthlyPlanItem(
            item,
            workspace,
            status
        )
    };
};

const getMonthlyPlan = async (
    userId,
    workspaceId,
    query
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const period = query.year !== undefined
                ? {
                    year: query.year,
                    month: query.month
                }
                : getCurrentMonthlyPeriod(
                    workspace.timezone,
                    now
                );

            const context =
                await resolvePlanContext(
                    workspace,
                    period,
                    now,
                    transaction
                );

            const {
                plan,
                status,
                timezone,
                deadlineAt
            } = context;

            if (
                plan &&
                status === MONTHLY_PLAN_STATUSES.CLOSED &&
                plan.status !== MONTHLY_PLAN_STATUSES.CLOSED
            ) {
                throw new AppError(
                    'Monthly plan closure has not yet been processed',
                    409,
                    'MONTHLY_PLAN_CLOSURE_PENDING'
                );
            }

            const records = plan
                ? await monthlyPlanItemRepository
                    .findAllWithDetails(
                        workspace.id,
                        plan.id,
                        transaction
                    )
                : [];

            const items = records.map(
                (item) => serializeMonthlyPlanItem(
                    item,
                    workspace,
                    status
                )
            );

            const sections = {
                essential: [],
                optional: []
            };

            for (const item of items) {
                if (
                    item.priority ===
                    MONTHLY_PLAN_PRIORITIES.ESSENTIAL
                ) {
                    sections.essential.push(item);
                } else {
                    sections.optional.push(item);
                }
            }

            const summary = {
                totalItems: items.length,
                essentialCount: sections.essential.length,
                optionalCount: sections.optional.length,
                toBuyCount: 0,
                claimedCount: 0,
                purchasedCount: 0,
                purchasedAwaitingPantryCount: 0,
                restockedCount: 0,
                rolledOverCount: 0
            };
            for (const item of items) {
                switch (item.status) {
                    case SHOPPING_STATUSES.TO_BUY:
                        summary.toBuyCount++;
                        break;

                    case SHOPPING_STATUSES.CLAIMED:
                        summary.claimedCount++;
                        break;

                    case SHOPPING_STATUSES.PURCHASED_AWAITING_PANTRY:
                        summary.purchasedCount++;
                        summary.purchasedAwaitingPantryCount++;
                        break;

                    case SHOPPING_STATUSES.RESTOCKED:
                        summary.purchasedCount++;
                        summary.restockedCount++;
                        break;
                }

                if (item.wasRolledOver) {
                    summary.rolledOverCount++;
                }
            }

            return {
                workspaceId: workspace.id,
                workspaceMode: workspace.mode,
                role: workspace.role,
                currentUserId: workspace.userId,
                navigation: getMonthlyPlanWindow(
                    workspace.timezone,
                    now
                ),
                plan: {
                    id: nullablePlanId(plan),
                    year: period.year,
                    month: period.month,
                    timezone,
                    deadlineAt,
                    status,
                    closedAt: plan?.closedAt ?? null,
                    exists: Boolean(plan),
                    canAddItem:
                        status !== MONTHLY_PLAN_STATUSES.CLOSED
                },
                summary,
                sections
            };
        }
    );
};

const nullablePlanId = (plan) => {
    return plan ? String(plan.id) : null;
};

const createMonthlyPlanItem = async (
    userId,
    workspaceId,
    data
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const period = {
                year: data.year,
                month: data.month
            };

            const context =
                await resolvePlanContext(
                    workspace,
                    period,
                    now,
                    transaction
                );

            assertPlanOpen(context.status);

            let plan = context.plan;

            if (!plan) {
                plan =
                    await monthlyPlanRepository.create(
                        workspace.id,
                        workspace.userId,
                        {
                            year: period.year,
                            month: period.month,
                            timezone: context.timezone,
                            deadlineAt: context.deadlineAt,
                            status: context.status
                        },
                        transaction
                    );
            }

            const ingredient =
                await ingredientService.matchIngredient(
                    data.name,
                    transaction
                );

            const itemData = {
                name: data.name,
                quantity: data.quantity,
                unit: data.unit,
                priority: data.priority,
                notes: data.notes ?? null,
                ingredientId: ingredient?.id ?? null
            };

            const item =
                await monthlyPlanItemRepository.create(
                    workspace.id,
                    plan.id,
                    workspace.userId,
                    itemData,
                    transaction
                );

            await monthlyPlanItemRepository
                .createShoppingItem(
                    workspace.id,
                    item.id,
                    workspace.userId,
                    itemData,
                    transaction
                );

            return getItemResponse(
                workspace,
                plan,
                context.status,
                item.id,
                transaction
            );
        }
    );
};

const getManageableItem = async (
    workspace,
    itemId,
    action,
    transaction,
    now
) => {
    const item =
        await monthlyPlanItemRepository.findByIdForUpdate(
            workspace.id,
            itemId,
            transaction
        );

    if (!item) {
        throw monthlyItemNotFound();
    }

    const plan =
        await monthlyPlanRepository.findByIdForUpdate(
            workspace.id,
            item.monthlyPlanId,
            transaction
        );

    if (!plan) {
        throw monthlyItemNotFound();
    }


    assertPeriodInWindow(
        {
            year: Number(plan.planYear),
            month: Number(plan.planMonth)
        },
        workspace,
        now
    );

    const status =
        await monthlyPlanTimingService.resolveEffectiveStatus(
            workspace.id,
            plan,
            now,
            transaction
        );

    assertPlanOpen(status);

    const shoppingItem =
        await monthlyPlanItemRepository
            .findShoppingItemForUpdate(
                workspace.id,
                item.id,
                transaction
            );

    if (!shoppingItem) {
        throw new Error(
            'Monthly plan item has no linked shopping task'
        );
    }

    if (
        shoppingItem.activeList !==
            SHOPPING_LISTS.MONTHLY ||
        shoppingItem.source !==
            SHOPPING_SOURCES.MANUAL ||
        shoppingItem.status !==
            SHOPPING_STATUSES.TO_BUY ||
        shoppingItem.assignedTo != null ||
        item.statusAtClosure != null
    ) {
        throw new AppError(
            'Only unclaimed monthly items can be edited or deleted',
            409,
            'MONTHLY_PLAN_ITEM_NOT_MANAGEABLE'
        );
    }

    const permissions =
        getMonthlyPlanItemPermissions(
            item,
            shoppingItem,
            workspace,
            status
        );

    const allowed = action === 'DELETE'
        ? permissions.canDelete
        : permissions.canEdit;

    if (!allowed) {
        throw new AppError(
            'You do not have permission to manage this monthly item',
            403,
            'MONTHLY_PLAN_ITEM_FORBIDDEN'
        );
    }

    return {
        plan,
        item,
        shoppingItem,
        status
    };
};

const updateMonthlyPlanItem = async (
    userId,
    workspaceId,
    itemId,
    data
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const {
                plan,
                item,
                shoppingItem,
                status
            } = await getManageableItem(
                workspace,
                itemId,
                'EDIT',
                transaction,
                now
            );

            const currentQuantity =
                normalizeQuantity(item.quantity);

            const nextQuantity =
                data.quantity ?? currentQuantity;

            const nextUnit =
                data.unit ?? item.unit;

            if (
                !isQuantityCompatibleWithUnit(
                    nextQuantity,
                    nextUnit
                )
            ) {
                throw new AppError(
                    'Quantity is incompatible with the measurement unit',
                    400,
                    'VALIDATION_ERROR',
                    [
                        {
                            field: 'body.quantity',
                            message:
                                'Quantity is incompatible with the resulting measurement unit'
                        }
                    ]
                );
            }

            const changes = {};

            if (
                data.name !== undefined &&
                data.name !== item.name
            ) {
                const ingredient =
                    await ingredientService.matchIngredient(
                        data.name,
                        transaction
                    );

                changes.name = data.name;
                changes.ingredientId =
                    ingredient?.id ?? null;
            }

            if (
                data.quantity !== undefined &&
                nextQuantity !== currentQuantity
            ) {
                changes.quantity = nextQuantity;
            }

            if (
                data.unit !== undefined &&
                data.unit !== item.unit
            ) {
                changes.unit = data.unit;
            }

            if (
                data.notes !== undefined &&
                data.notes !== (item.notes ?? null)
            ) {
                changes.notes = data.notes;
            }

            if (
                data.priority !== undefined &&
                data.priority !== item.priority
            ) {
                changes.priority = data.priority;
            }

            const changed =
                Object.keys(changes).length > 0;

            if (changed) {
                const {
                    priority,
                    ...shoppingChanges
                } = changes;

                await monthlyPlanItemRepository.update(
                    item,
                    changes,
                    transaction
                );

                if (
                    Object.keys(shoppingChanges).length > 0
                ) {
                    await monthlyPlanItemRepository
                        .updateShoppingItem(
                            shoppingItem,
                            shoppingChanges,
                            transaction
                        );
                }
            }

            const response = await getItemResponse(
                workspace,
                plan,
                status,
                item.id,
                transaction
            );

            return {
                ...response,
                changed
            };
        }
    );
};

const deleteMonthlyPlanItem = async (
    userId,
    workspaceId,
    itemId
) => {
    return monthlyPlanRuntimeService.withShoppingWorkspaceAccess(
        userId,
        workspaceId,
        async ({ workspace, transaction, now }) => {
            const {
                plan,
                item,
                shoppingItem
            } = await getManageableItem(
                workspace,
                itemId,
                'DELETE',
                transaction,
                now
            );

            const deletedItemId = String(item.id);
            const deletedShoppingItemId =
                String(shoppingItem.id);

            await monthlyPlanItemRepository
                .deleteShoppingItem(
                    shoppingItem,
                    transaction
                );

            await monthlyPlanItemRepository.deleteItem(
                item,
                transaction
            );

            return {
                workspaceId: workspace.id,
                planId: String(plan.id),
                itemId: deletedItemId,
                shoppingItemId: deletedShoppingItemId,
                deleted: true
            };
        }
    );
};

export default {
    getMonthlyPlan,
    createMonthlyPlanItem,
    updateMonthlyPlanItem,
    deleteMonthlyPlanItem
};
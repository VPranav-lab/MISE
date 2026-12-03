
import { z } from 'zod';
import { timezoneSchema } from './workspace.validation.js';

export const createHouseholdSchema = z.strictObject({
    name: z.string()
        .trim()
        .min(1, 'Household name is required')
        .max(100, 'Household name cannot exceed 100 characters'),
    timezone: timezoneSchema.optional()
});

export const sendInvitationSchema = z.strictObject({
    username: z.string()
        .trim()
        .min(3, 'Username must contain at least 3 characters')
        .max(30, 'Username cannot exceed 30 characters')
        .regex(
            /^[a-zA-Z0-9_]+$/,
            'Invalid username format'
        )
});

export const joinHouseholdSchema = z.strictObject({
    invitationCode: z.string()
        .trim()
        .regex(
            /^[A-Za-z0-9_-]{16}$/,
            'Invalid household invitation code'
        ),
    timezone: timezoneSchema.optional()
});

export const invitationParamsSchema = z.strictObject({
    invitationId: z.string().refine(
        (value) =>
            /^[1-9]\d{0,19}$/.test(value) &&
            BigInt(value) <= 18446744073709551615n,
        'Invalid invitation ID'
    )
});

export const acceptInvitationSchema = z.strictObject({
    timezone: timezoneSchema.optional()
}).default({});

export const renameHouseholdSchema = z.strictObject({
    name: z.string()
        .trim()
        .min(1, 'Household name is required')
        .max(100, 'Household name cannot exceed 100 characters')
});

const userIdSchema = z.string().refine(
    (value) =>
        /^[1-9]\d{0,19}$/.test(value) &&
        BigInt(value) <= 18446744073709551615n,
    'Invalid user ID'
);

export const memberParamsSchema = z.strictObject({
    userId: userIdSchema
});

export const transferAdminSchema = z.strictObject({
    userId: userIdSchema
});

export const deleteHouseholdSchema = z.strictObject({
    confirm: z.literal(true)
});

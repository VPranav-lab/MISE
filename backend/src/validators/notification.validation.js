import { z } from 'zod';

const phoneNumberSchema = z.string()
    .trim()
    .regex(
        /^\+[1-9]\d{1,14}$/,
        'Phone number must use international E.164 format'
    );

const otpSchema = z.string()
    .regex(
        /^\d{6}$/,
        'Verification code must contain exactly 6 digits'
    );

export const requestPhoneOtpSchema =
    z.strictObject({
        phoneNumber: phoneNumberSchema
    });

export const verifyPhoneOtpSchema =
    z.strictObject({
        phoneNumber: phoneNumberSchema,
        code: otpSchema
    });

export const updateNotificationPreferencesSchema =
    z.strictObject({
        smsEnabled: z.boolean()
    });
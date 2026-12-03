
import { z } from 'zod';

export const timezoneSchema = z.string()
    .trim()
    .min(1)
    .max(64)
    .refine(
        (timezone) => {
            try {
                if (/^[+-]/.test(timezone)) {
                    return false;
                }

                new Intl.DateTimeFormat('en-US', {
                    timeZone: timezone
                });

                return true;
            } catch {
                return false;
            }
        },
        'Invalid timezone'
    );

export const personalOnboardingSchema = z.strictObject({
    timezone: timezoneSchema.default('UTC')
});

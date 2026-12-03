
import { z } from 'zod';

export const pantryItemImageParamsSchema = z.strictObject({
    id: z.string().uuid()
});

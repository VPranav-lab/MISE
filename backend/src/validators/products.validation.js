
import { z } from 'zod';

export const barcodeParamsSchema = z.strictObject({
    barcode: z.string()
        .trim()
        .regex(
            /^\d{8,14}$/,
            'Barcode must contain between 8 and 14 digits'
        )
});

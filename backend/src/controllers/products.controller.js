
import productLookupService from '../services/productLookup.service.js';

const lookupBarcode = async (req, res) => {
    const data = await productLookupService.getByBarcode(
        req.validated.params.barcode
    );

    return res.status(200).json({
        success: true,
        message: 'Product found successfully',
        data
    });
};

export default {
    lookupBarcode
};

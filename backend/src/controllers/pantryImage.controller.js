
import pantryImageService from '../services/pantryImage.service.js';

const uploadImage = async (req, res) => {
    const data = await pantryImageService.uploadImage({
        pantryItemId: req.validated.params.itemId,
        workspaceId: req.workspace.id,
        file: req.file
    });

    return res.status(200).json({
        success: true,
        message: 'Pantry item image uploaded successfully',
        data
    });
};

const deleteImage = async (req, res) => {
    const data = await pantryImageService.deleteImage({
        pantryItemId: req.validated.params.itemId,
        workspaceId: req.workspace.id
    });

    return res.status(200).json({
        success: true,
        message: 'Pantry item image removed successfully',
        data
    });
};

export default {
    uploadImage,
    deleteImage
};

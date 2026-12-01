
import sharp from 'sharp';
import { v2 as cloudinary } from 'cloudinary';

import pantryItemRepository from '../repositories/pantryItem.repository.js';
import AppError from '../utils/AppError.js';

const configureCloudinary = () => {
    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;

    if (!cloudName || !apiKey || !apiSecret) {
        throw new AppError(
            'Cloudinary configuration is incomplete',
            500,
            'IMAGE_STORAGE_NOT_CONFIGURED'
        );
    }

    cloudinary.config({
        cloud_name: cloudName,
        api_key: apiKey,
        api_secret: apiSecret,
        secure: true
    });
};

const findAuthorizedItem = async (pantryItemId, workspaceId) => {
    const item =
    await pantryItemRepository.findByIdWithBatches(
        workspaceId,
        pantryItemId
    );

    if (
        !item ||
        String(item.workspaceId) !== String(workspaceId)
    ) {
        throw new AppError(
            'Pantry item not found',
            404,
            'PANTRY_ITEM_NOT_FOUND'
        );
    }

    return item;
};

const optimizeImage = async (buffer) => {
    try {
        return await sharp(buffer, {
            limitInputPixels: 25000000
        })
            .rotate()
            .resize({
                width: 1600,
                height: 1600,
                fit: 'inside',
                withoutEnlargement: true
            })
            .webp({
                quality: 82
            })
            .toBuffer();
    } catch {
        throw new AppError(
            'Uploaded file is not a valid supported image',
            422,
            'INVALID_IMAGE_FILE'
        );
    }
};

const uploadToCloudinary = async (buffer) => {
    configureCloudinary();

    return new Promise((resolve, reject) => {
        const stream = cloudinary.uploader.upload_stream(
            {
                folder: 'mise/pantry',
                resource_type: 'image',
                format: 'webp',
                overwrite: false
            },
            (error, result) => {
                if (error) {
                    return reject(error);
                }

                resolve(result);
            }
        );

        stream.end(buffer);
    });
};

const removeCloudinaryImage = async (publicId) => {
    if (!publicId) {
        return;
    }

    try {
        configureCloudinary();

        await cloudinary.uploader.destroy(publicId, {
            resource_type: 'image',
            invalidate: true
        });
    } catch (error) {
        console.error(
            'Cloudinary image cleanup failed:',
            error.message
        );
    }
};

const uploadImage = async ({
    pantryItemId,
    workspaceId,
    file
}) => {
    if (!file) {
        throw new AppError(
            'An image is required',
            400,
            'IMAGE_REQUIRED'
        );
    }

    const item = await findAuthorizedItem(
        pantryItemId,
        workspaceId
    );

    const optimizedBuffer = await optimizeImage(file.buffer);

    let uploadedImage;

    try {
        uploadedImage = await uploadToCloudinary(optimizedBuffer);
    } catch {
        throw new AppError(
            'Unable to upload image to storage',
            503,
            'IMAGE_UPLOAD_FAILED'
        );
    }

    try {
        const [affectedCount] =
            await pantryItemRepository.updateById(
                workspaceId,
                pantryItemId,
                {
                    imageUrl: uploadedImage.secure_url,
                    imagePublicId: uploadedImage.public_id
                }
            );

        if (!affectedCount) {
            throw new AppError(
                'Unable to update pantry item image',
                500,
                'IMAGE_UPDATE_FAILED'
            );
        }
    } catch (error) {
        await removeCloudinaryImage(uploadedImage.public_id);
        throw error;
    }

    if (item.imagePublicId) {
        await removeCloudinaryImage(item.imagePublicId);
    }

    return {
        pantryItemId,
        imageUrl: uploadedImage.secure_url
    };
};

const deleteImage = async ({
    pantryItemId,
    workspaceId
}) => {
    const item = await findAuthorizedItem(
        pantryItemId,
        workspaceId
    );

    if (!item.imageUrl && !item.imagePublicId) {
        return {
            pantryItemId,
            imageUrl: null
        };
    }

    const [affectedCount] =
        await pantryItemRepository.updateById(
            workspaceId,
            pantryItemId,
            {
                imageUrl: null,
                imagePublicId: null
            }
        );

    if (!affectedCount) {
        throw new AppError(
            'Unable to remove pantry item image',
            500,
            'IMAGE_DELETE_FAILED'
        );
    }

    if (item.imagePublicId) {
        await removeCloudinaryImage(item.imagePublicId);
    }

    return {
        pantryItemId,
        imageUrl: null
    };
};

const deleteStoredImage = async (publicId) => {
    await removeCloudinaryImage(publicId);
};


export default {
    uploadImage,
    deleteImage,
    deleteStoredImage
};

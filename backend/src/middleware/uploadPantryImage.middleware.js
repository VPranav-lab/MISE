
import multer from 'multer';
import AppError from '../utils/AppError.js';

const allowedTypes = [
    'image/jpeg',
    'image/png',
    'image/webp'
];

const upload = multer({
    storage: multer.memoryStorage(),
    limits: {
        fileSize: 5 * 1024 * 1024,
        files: 1
    },
    fileFilter: (req, file, callback) => {
        if (!allowedTypes.includes(file.mimetype)) {
            return callback(
                new AppError(
                    'Only JPEG, PNG and WebP images are allowed',
                    400,
                    'INVALID_IMAGE_TYPE'
                )
            );
        }

        callback(null, true);
    }
});

const uploadPantryImage = (req, res, next) => {
    upload.single('image')(req, res, (error) => {
        if (!error) {
            return next();
        }

        if (error instanceof multer.MulterError) {
            if (error.code === 'LIMIT_FILE_SIZE') {
                return next(
                    new AppError(
                        'Image size cannot exceed 5 MB',
                        413,
                        'IMAGE_TOO_LARGE'
                    )
                );
            }

            return next(
                new AppError(
                    'Invalid image upload',
                    400,
                    'INVALID_IMAGE_UPLOAD'
                )
            );
        }

        next(error);
    });
};

export default uploadPantryImage;

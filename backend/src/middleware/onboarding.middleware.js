
import userRepository from '../repositories/user.repository.js';
import AppError from '../utils/AppError.js';

const requireOnboarding = async (req, res, next) => {
    if (!req.auth?.userId) {
        throw new AppError(
            'Authentication required',
            401,
            'AUTHENTICATION_REQUIRED'
        );
    }

    const user = await userRepository.findById(
        req.auth.userId
    );

    if (!user?.emailVerifiedAt) {
        throw new AppError(
            'Authentication required',
            401,
            'UNAUTHORIZED'
        );
    }

    if (!user.onboardingCompletedAt) {
        throw new AppError(
            'Complete onboarding before accessing this feature',
            403,
            'ONBOARDING_REQUIRED'
        );
    }

    return next();
};

export default requireOnboarding;

import notificationPreferenceService
    from '../services/notificationPreference.service.js';

const getPreferences = async (req, res) => {
    const data =
        await notificationPreferenceService
            .getPreferences(
                req.auth.userId
            );

    return res.status(200).json({
        success: true,
        message:
            'Notification preferences retrieved successfully',
        data
    });
};

const requestPhoneOtp = async (req, res) => {
    const data =
        await notificationPreferenceService
            .requestPhoneOtp(
                req.auth,
                req.validated.body
            );

    return res.status(200).json({
        success: true,
        message:
            'Phone verification SMS submitted successfully',
        data
    });
};

const verifyPhoneOtp = async (req, res) => {
    const data =
        await notificationPreferenceService
            .verifyPhoneOtp(
                req.auth,
                req.validated.body
            );

    return res.status(200).json({
        success: true,
        message:
            'Phone number verified successfully',
        data
    });
};

const removePhoneNumber = async (req, res) => {
    const data =
        await notificationPreferenceService
            .removePhoneNumber(
                req.auth
            );

    return res.status(200).json({
        success: true,
        message:
            'Phone number removed successfully',
        data
    });
};

const updatePreferences = async (req, res) => {
    const data =
        await notificationPreferenceService
            .updatePreferences(
                req.auth,
                req.validated.body
            );

    return res.status(200).json({
        success: true,
        message:
            'Notification preferences updated successfully',
        data
    });
};

export default {
    getPreferences,
    requestPhoneOtp,
    verifyPhoneOtp,
    removePhoneNumber,
    updatePreferences
};
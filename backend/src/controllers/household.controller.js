
import householdService from '../services/household.service.js';

const createHousehold = async (req, res) => {
    const data = await householdService.createHousehold(
        req.auth.userId,
        req.validated.body
    );

    return res.status(201).json({
        success: true,
        message: 'Household created successfully',
        data
    });
};

const getInvitationCode = async (req, res) => {
    const data = await householdService.getInvitationCode(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Invitation code retrieved successfully',
        data
    });
};

const sendInvitation = async (req, res) => {
    const data = await householdService.sendInvitation(
        req.auth.userId,
        req.validated.body
    );

    return res.status(201).json({
        success: true,
        message: 'Household invitation sent successfully',
        data
    });
};

const getSentInvitations = async (req, res) => {
    const data = await householdService.getSentInvitations(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Sent invitations retrieved successfully',
        data
    });
};

const getReceivedInvitations = async (req, res) => {
    const data = await householdService.getReceivedInvitations(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Received invitations retrieved successfully',
        data
    });
};


const joinHousehold = async (req, res) => {
    const data = await householdService.joinHousehold(
        req.auth.userId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Household joined successfully',
        data
    });
};

const acceptInvitation = async (req, res) => {
    const data = await householdService.acceptInvitation(
        req.auth.userId,
        req.validated.params.invitationId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Household invitation accepted successfully',
        data
    });
};

const declineInvitation = async (req, res) => {
    const data = await householdService.declineInvitation(
        req.auth.userId,
        req.validated.params.invitationId
    );

    return res.status(200).json({
        success: true,
        message: 'Household invitation declined successfully',
        data
    });
};

const getCurrentHousehold = async (req, res) => {
    const data = await householdService.getCurrentHousehold(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Household details retrieved successfully',
        data
    });
};

const getHouseholdMembers = async (req, res) => {
    const data = await householdService.getHouseholdMembers(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Household members retrieved successfully',
        data
    });
};

const renameHousehold = async (req, res) => {
    const data = await householdService.renameHousehold(
        req.auth.userId,
        req.validated.body
    );

    return res.status(200).json({
        success: true,
        message: 'Household renamed successfully',
        data
    });
};

const regenerateInvitationCode = async (req, res) => {
    const data =
        await householdService.regenerateInvitationCode(
            req.auth.userId
        );

    return res.status(200).json({
        success: true,
        message: 'Invitation code regenerated successfully',
        data
    });
};

const leaveHousehold = async (req, res) => {
    const data = await householdService.leaveHousehold(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Household left successfully',
        data
    });
};

const removeMember = async (req, res) => {
    const data = await householdService.removeMember(
        req.auth.userId,
        req.validated.params.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Household member removed successfully',
        data
    });
};

const transferAdministration = async (req, res) => {
    const data =
        await householdService.transferAdministration(
            req.auth.userId,
            req.validated.body
        );

    return res.status(200).json({
        success: true,
        message: 'Household administration transferred successfully',
        data
    });
};

const deleteHousehold = async (req, res) => {
    const data = await householdService.deleteHousehold(
        req.auth.userId
    );

    return res.status(200).json({
        success: true,
        message: 'Household deleted successfully',
        data
    });
};


export default {
    createHousehold,
    getInvitationCode,
    sendInvitation,
    getSentInvitations,
    getReceivedInvitations,
    joinHousehold,
    acceptInvitation,
    declineInvitation,
    getCurrentHousehold,
    getHouseholdMembers,
    renameHousehold,
    regenerateInvitationCode,
    leaveHousehold,
    removeMember,
    transferAdministration,
    deleteHousehold
};




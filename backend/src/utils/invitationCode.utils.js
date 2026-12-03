
import { randomBytes } from 'node:crypto';

export const generateInvitationCode = () => {
    return randomBytes(12).toString('base64url');
};

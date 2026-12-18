export const serializeUser = (user) => ({
    id: String(user.id),
    username: user.username,
    firstName: user.firstName,
    lastName: user.lastName,
    email: user.email,
    emailVerified: Boolean(user.emailVerifiedAt),
    createdAt: user.createdAt,
    lastLoginAt: user.lastLoginAt
});

import assert from 'node:assert/strict';

import {
    sequelize,
    connectDatabase,
    disconnectDatabase
} from './src/config/database.js';

import householdRepository
    from './src/repositories/household.repository.js';

import householdMemberRepository
    from './src/repositories/householdMember.repository.js';

import householdInvitationRepository
    from './src/repositories/householdInvitation.repository.js';

try {
    await connectDatabase();

    await householdRepository.findById(1);
    await householdRepository.findByWorkspaceId(1);
    await householdRepository.findByIdWithInvitationCode(1);

    await householdRepository.findByInvitationCode(
        '0000000000000000'
    );

    console.log('Household repository: OK');

    await householdMemberRepository.findByUserId(1);
    await householdMemberRepository.findByHouseholdAndUser(1, 1);

    const members =
        await householdMemberRepository.findAllByHouseholdId(1);

    assert.ok(Array.isArray(members));

    await householdMemberRepository.findAdminsByHouseholdId(1);
    await householdMemberRepository.countByHouseholdId(1);

    console.log('Household member repository: OK');

    await householdInvitationRepository.findById(1);
    await householdInvitationRepository.findPending(1, 1);

    const received =
        await householdInvitationRepository.findPendingReceived(1);

    const sent =
        await householdInvitationRepository.findPendingSent(1);

    assert.ok(Array.isArray(received));
    assert.ok(Array.isArray(sent));

    console.log('Household invitation repository: OK');

    await sequelize.transaction(async (transaction) => {
        await householdRepository.findByIdForUpdate(
            1,
            transaction
        );

        await householdRepository.findByIdWithInvitationCodeForUpdate(
            1,
            transaction
        );

        await householdMemberRepository.findByUserIdForUpdate(
            1,
            transaction
        );

        await householdInvitationRepository.findByIdForUpdate(
            1,
            transaction
        );
    });

    console.log('Transaction queries: OK');
    console.log('All household repository tests passed');
} catch (error) {
    console.error(error.name, error.message);
    process.exitCode = 1;
} finally {
    await disconnectDatabase();
}

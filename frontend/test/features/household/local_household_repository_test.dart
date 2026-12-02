import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/features/household/data/household_repository.dart';
import 'package:mise/features/household/data/local_household_repository.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _me = HouseholdUser(
  id: '1',
  username: 'jane_doe',
  firstName: 'Jane',
  lastName: 'Doe',
);
const _other = HouseholdUser(
  id: '2',
  username: 'tom_b',
  firstName: 'Tom',
  lastName: 'Brown',
);

LocalHouseholdRepository _repo() => LocalHouseholdRepository(
  prefs: SharedPreferencesAsync(),
  clock: () => DateTime(2026, 12, 1),
);

/// Fails with the expected [HouseholdError].
Matcher _throws(HouseholdError error) =>
    throwsA(isA<HouseholdException>().having((e) => e.error, 'error', error));

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('first use', () {
    test('a new user is personal with one demo invitation', () async {
      final snapshot = await _repo().load(_me);
      expect(snapshot.household, isNull);
      expect(snapshot.incoming, hasLength(1));
      expect(snapshot.incoming.single.householdName, 'Paradise Household');
      expect(snapshot.incoming.single.inviter.firstName, 'Kane');
    });

    test('the demo is added once, not at every load', () async {
      final repo = _repo();
      await repo.load(_me);
      await repo.respondToInvitation(
        _me,
        (await repo.load(_me)).incoming.single.id,
        accept: false,
      );
      expect((await repo.load(_me)).incoming, isEmpty);
    });

    test('the demo directory is searchable by username', () async {
      final found = await _repo().searchUsers(_me, 'SAM');
      expect(found.map((u) => u.username), ['sam_mise']);
      expect(await _repo().searchUsers(_me, '  '), isEmpty);
    });
  });

  group('create and join', () {
    test('the creator becomes Admin of a household', () async {
      final repo = _repo();
      await repo.createHousehold(_me, '  Our Flat ');
      final household = (await repo.load(_me)).household!;
      expect(household.name, 'Our Flat');
      expect(household.memberCount, 1);
      expect(household.roleOf(_me.id), HouseholdRole.admin);
    });

    test('a name is required', () async {
      expect(
        () => _repo().createHousehold(_me, '   '),
        _throws(HouseholdError.invalidName),
      );
    });

    test('one household per user', () async {
      final repo = _repo();
      await repo.createHousehold(_me, 'Our Flat');
      expect(
        () => repo.createHousehold(_me, 'Second'),
        _throws(HouseholdError.alreadyInHousehold),
      );
    });

    test('accepting an invitation adds a Member', () async {
      final repo = _repo();
      final invitation = (await repo.load(_me)).incoming.single;
      await repo.respondToInvitation(_me, invitation.id, accept: true);
      final snapshot = await repo.load(_me);
      expect(snapshot.household!.name, 'Paradise Household');
      expect(snapshot.household!.roleOf(_me.id), HouseholdRole.member);
      expect(snapshot.household!.memberCount, 3);
      expect(snapshot.incoming, isEmpty);
    });

    test('an invitation cannot be accepted twice', () async {
      final repo = _repo();
      final id = (await repo.load(_me)).incoming.single.id;
      await repo.respondToInvitation(_me, id, accept: true);
      expect(
        () => repo.respondToInvitation(_me, id, accept: true),
        _throws(HouseholdError.invitationNotPending),
      );
    });

    test('declining leaves the user personal', () async {
      final repo = _repo();
      final id = (await repo.load(_me)).incoming.single.id;
      await repo.respondToInvitation(_me, id, accept: false);
      expect((await repo.load(_me)).household, isNull);
    });

    test("another user's invitation cannot be answered", () async {
      final repo = _repo();
      final id = (await repo.load(_me)).incoming.single.id;
      await repo.load(_other);
      expect(
        () => repo.respondToInvitation(_other, id, accept: true),
        _throws(HouseholdError.invitationNotFound),
      );
    });
  });

  group('invitations sent by an admin', () {
    late LocalHouseholdRepository repo;

    setUp(() async {
      repo = _repo();
      await repo.createHousehold(_me, 'Our Flat');
    });

    test('a pending invitation does not change the member count', () async {
      await repo.invite(_me, 'Sam_Mise');
      final snapshot = await repo.load(_me);
      expect(snapshot.household!.memberCount, 1);
      expect(snapshot.outgoing.single.invitee.username, 'sam_mise');
    });

    test('rejects unknown users, self, duplicates and taken users', () async {
      expect(
        () => repo.invite(_me, 'nobody'),
        _throws(HouseholdError.userNotFound),
      );
      expect(
        () => repo.invite(_me, 'jane_doe'),
        _throws(HouseholdError.cannotInviteSelf),
      );
      expect(
        () => repo.invite(_me, 'kane_mise'),
        _throws(HouseholdError.userInAnotherHousehold),
      );
      await repo.invite(_me, 'sam_mise');
      expect(
        () => repo.invite(_me, 'sam_mise'),
        _throws(HouseholdError.invitationAlreadyPending),
      );
    });

    test('the invitee sees it and accepting adds them', () async {
      await repo.load(_other);
      await repo.invite(_me, 'tom_b');
      final received = (await repo.load(_other)).incoming;
      final ours = received.firstWhere((i) => i.householdName == 'Our Flat');
      await repo.respondToInvitation(_other, ours.id, accept: true);
      expect((await repo.load(_me)).household!.memberCount, 2);
      expect((await repo.load(_me)).outgoing, isEmpty);
    });

    test('a cancelled invitation can no longer be accepted', () async {
      await repo.load(_other);
      await repo.invite(_me, 'tom_b');
      final id = (await repo.load(_me)).outgoing.single.id;
      await repo.cancelInvitation(_me, id);
      expect(
        () => repo.respondToInvitation(_other, id, accept: true),
        _throws(HouseholdError.invitationNotPending),
      );
    });

    test('a member cannot invite', () async {
      await repo.load(_other);
      await repo.invite(_me, 'tom_b');
      final id = (await repo.load(_other)).incoming
          .firstWhere((i) => i.householdName == 'Our Flat')
          .id;
      await repo.respondToInvitation(_other, id, accept: true);
      expect(
        () => repo.invite(_other, 'sam_mise'),
        _throws(HouseholdError.notAdmin),
      );
    });
  });

  group('leaving, removal, transfer and deletion', () {
    late LocalHouseholdRepository repo;

    /// Jane is Admin of "Our Flat", Tom is Member.
    setUp(() async {
      repo = _repo();
      await repo.createHousehold(_me, 'Our Flat');
      await repo.load(_other);
      await repo.invite(_me, 'tom_b');
      final id = (await repo.load(_other)).incoming
          .firstWhere((i) => i.householdName == 'Our Flat')
          .id;
      await repo.respondToInvitation(_other, id, accept: true);
    });

    test('a member can leave and returns to personal', () async {
      await repo.leave(_other);
      expect((await repo.load(_other)).household, isNull);
      expect((await repo.load(_me)).household!.memberCount, 1);
    });

    test('an admin with members must transfer before leaving', () async {
      expect(() => repo.leave(_me), _throws(HouseholdError.adminMustTransfer));
    });

    test('a sole admin must delete instead of leaving', () async {
      await repo.removeMember(_me, _other.id);
      expect(
        () => repo.leave(_me),
        _throws(HouseholdError.soleAdminMustDelete),
      );
    });

    test('transfer swaps both roles at once', () async {
      await repo.transferOwnership(_me, _other.id);
      final household = (await repo.load(_me)).household!;
      expect(household.roleOf(_other.id), HouseholdRole.admin);
      expect(household.roleOf(_me.id), HouseholdRole.member);
      // Jane is now a member and can leave.
      await repo.leave(_me);
      expect((await repo.load(_me)).household, isNull);
    });

    test('only the admin removes, transfers or deletes', () async {
      expect(
        () => repo.removeMember(_other, _me.id),
        _throws(HouseholdError.notAdmin),
      );
      expect(
        () => repo.transferOwnership(_other, _other.id),
        _throws(HouseholdError.notAdmin),
      );
      expect(
        () => repo.deleteHousehold(_other),
        _throws(HouseholdError.notAdmin),
      );
    });

    test('a removed member returns to personal', () async {
      await repo.removeMember(_me, _other.id);
      expect((await repo.load(_other)).household, isNull);
    });

    test(
      'deleting returns everyone to personal and cancels invitations',
      () async {
        await repo.invite(_me, 'sam_mise');
        await repo.deleteHousehold(_me);
        expect((await repo.load(_me)).household, isNull);
        expect((await repo.load(_other)).household, isNull);
      },
    );
  });

  test('data survives a new repository instance (app restart)', () async {
    await _repo().createHousehold(_me, 'Our Flat');
    expect((await _repo().load(_me)).household!.name, 'Our Flat');
  });

  test('a failed action changes nothing', () async {
    final repo = _repo();
    await repo.createHousehold(_me, 'Our Flat');
    await expectLater(
      repo.createHousehold(_me, 'Again'),
      _throws(HouseholdError.alreadyInHousehold),
    );
    expect((await repo.load(_me)).household!.name, 'Our Flat');
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/auth/data/auth_repository.dart';
import 'package:mise/features/auth/models/auth_user.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/features/household/data/household_repository.dart';
import 'package:mise/features/household/data/local_household_repository.dart';
import 'package:mise/features/household/household_controller.dart';
import 'package:mise/features/household/workspace_resolver.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../helpers/fake_backend.dart';

const _user = AuthUser(
  id: '1',
  username: 'jane_doe',
  firstName: 'Jane',
  lastName: 'Doe',
  email: 'jane@example.com',
  emailVerified: true,
);

const _personal = WorkspaceInfo(
  mode: WorkspaceMode.personal,
  workspaceId: '1',
  personalWorkspaceId: '1',
);

/// A signed-in session (personal) that never calls the network.
SessionController _session({bool fromEmailVerification = false}) {
  final tokens = InMemoryTokenStorage();
  final api = ApiClient(
    baseUrl: 'http://test',
    tokens: tokens,
    dio: Dio()
      ..httpClientAdapter = FakeBackend((_) => (500, FakeBackend.fail('X'))),
  );
  return SessionController(AuthRepository(api: api, tokens: tokens))..signedIn(
    const AccountState(user: _user, workspace: _personal),
    fromEmailVerification: fromEmailVerification,
  );
}

void main() {
  late SessionController session;
  late HouseholdController controller;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    session = _session();
    controller = HouseholdController(
      repository: LocalHouseholdRepository(prefs: SharedPreferencesAsync()),
      session: session,
    );
  });

  test('load exposes the household and invitations', () async {
    await controller.load();
    expect(controller.household, isNull);
    expect(controller.incoming, hasLength(1));
    expect(controller.isAdmin, isFalse);
  });

  test('creating a household switches the session to it as Admin', () async {
    await controller.load();
    await controller.createHousehold('Our Flat');

    final workspace = session.account!.workspace;
    expect(workspace.isHousehold, isTrue);
    expect(workspace.household!.name, 'Our Flat');
    expect(workspace.household!.isAdmin, isTrue);
    expect(workspace.workspaceId, isNot('1'));
    expect(workspace.personalWorkspaceId, '1');
    expect(controller.isAdmin, isTrue);
  });

  test('accepting an invitation switches to the household as Member', () async {
    await controller.load();
    await controller.respond(controller.incoming.single, accept: true);
    expect(session.account!.workspace.household!.name, 'Paradise Household');
    expect(session.account!.workspace.household!.isAdmin, isFalse);
  });

  test('leaving returns the session to the personal workspace', () async {
    await controller.load();
    await controller.respond(controller.incoming.single, accept: true);
    await controller.leave();
    expect(session.account!.workspace.isHousehold, isFalse);
    expect(session.account!.workspace.workspaceId, '1');
  });

  test('a refused action is rethrown and nothing changes', () async {
    await controller.load();
    await expectLater(controller.leave(), throwsA(isA<HouseholdException>()));
    expect(controller.busy, isFalse);
    expect(session.account!.workspace.isHousehold, isFalse);
  });

  test('the onboarding flag is kept when the workspace changes', () async {
    session = _session(fromEmailVerification: true);
    controller = HouseholdController(
      repository: LocalHouseholdRepository(prefs: SharedPreferencesAsync()),
      session: session,
    );
    await controller.load();
    await controller.createHousehold('Our Flat');
    expect(session.needsOnboarding, isTrue);
  });

  test('sameWorkspace compares values, not objects', () {
    const copy = WorkspaceInfo(
      mode: WorkspaceMode.personal,
      workspaceId: '1',
      personalWorkspaceId: '1',
    );
    expect(sameWorkspace(_personal, copy), isTrue);
    expect(
      sameWorkspace(
        _personal,
        const WorkspaceInfo(
          mode: WorkspaceMode.household,
          workspaceId: '9',
          personalWorkspaceId: '1',
          household: HouseholdInfo(
            id: 'h',
            name: 'H',
            role: HouseholdRole.member,
          ),
        ),
      ),
      isFalse,
    );
  });
}

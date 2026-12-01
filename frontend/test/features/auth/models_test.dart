import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/auth/models/auth_user.dart';
import 'package:mise/features/auth/models/workspace_info.dart';

void main() {
  test('AuthUser reads the API doc example', () {
    final user = AuthUser.fromJson({
      'id': '1',
      'username': 'alex_morgan',
      'firstName': 'Alex',
      'lastName': 'Morgan',
      'email': 'alex@example.com',
      'emailVerified': true,
      'createdAt': '2026-11-27T12:00:00.000Z',
      'lastLoginAt': '2026-11-27T13:00:00.000Z',
    });
    expect(user.id, '1');
    expect(user.username, 'alex_morgan');
    expect(user.emailVerified, isTrue);
  });

  test('WorkspaceInfo reads a personal workspace', () {
    final ws = WorkspaceInfo.fromJson({
      'mode': 'PERSONAL',
      'workspaceId': '1',
      'personalWorkspaceId': '1',
      'household': null,
    });
    expect(ws.mode, WorkspaceMode.personal);
    expect(ws.household, isNull);
    expect(ws.isHousehold, isFalse);
  });

  test('WorkspaceInfo reads a household workspace with its role', () {
    final ws = WorkspaceInfo.fromJson({
      'mode': 'HOUSEHOLD',
      'workspaceId': '8',
      'personalWorkspaceId': '1',
      'household': {'id': '3', 'name': 'Our Household', 'role': 'MEMBER'},
    });
    expect(ws.isHousehold, isTrue);
    expect(ws.household?.name, 'Our Household');
    expect(ws.household?.isAdmin, isFalse);
  });
}

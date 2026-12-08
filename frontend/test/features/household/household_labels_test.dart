import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/features/household/household_labels.dart';

void main() {
  test('roleLabel writes the role out', () {
    expect(roleLabel(HouseholdRole.admin), 'Admin');
    expect(roleLabel(HouseholdRole.member), 'Member');
  });

  test('memberCountLabel handles the singular', () {
    expect(memberCountLabel(1), '1 member');
    expect(memberCountLabel(3), '3 members');
  });

  test('pendingLabel', () {
    expect(pendingLabel(2), '2 pending');
  });
}

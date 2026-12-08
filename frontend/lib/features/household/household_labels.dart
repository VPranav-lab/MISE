import '../auth/models/workspace_info.dart';

/// "Admin" or "Member", as written on Home and in Household Management.
String roleLabel(HouseholdRole role) => switch (role) {
  HouseholdRole.admin => 'Admin',
  HouseholdRole.member => 'Member',
};

/// "1 member", "3 members".
String memberCountLabel(int count) =>
    count == 1 ? '1 member' : '$count members';

/// "1 pending", "2 pending": the Your invitations count on Home.
String pendingLabel(int count) => '$count pending';

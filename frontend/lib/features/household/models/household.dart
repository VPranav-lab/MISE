import '../../auth/models/workspace_info.dart';
import 'household_user.dart';
import 'invitation.dart';

/// A member of a household and their role (handover p. 17).
class HouseholdMember {
  const HouseholdMember({
    required this.user,
    required this.role,
    required this.joinedAt,
  });

  final HouseholdUser user;
  final HouseholdRole role;
  final DateTime joinedAt;

  bool get isAdmin => role == HouseholdRole.admin;
}

/// A shared household: its own workspace, separate from each member's
/// personal workspace (joining never merges personal data).
class Household {
  const Household({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.members,
  });

  final String id;

  /// Workspace holding the shared pantry and shopping list.
  final String workspaceId;
  final String name;

  /// Accepted members only: a pending invitation does not count.
  final List<HouseholdMember> members;

  int get memberCount => members.length;

  HouseholdMember? memberOf(String userId) {
    for (final member in members) {
      if (member.user.id == userId) return member;
    }
    return null;
  }

  /// The user's role, or null when not a member.
  HouseholdRole? roleOf(String userId) => memberOf(userId)?.role;
}

/// Everything the household screens need for one user, read in one go:
/// their household (if any) and the invitations that concern them.
class HouseholdSnapshot {
  const HouseholdSnapshot({
    this.household,
    this.incoming = const [],
    this.outgoing = const [],
  });

  /// Null in Personal Use.
  final Household? household;

  /// Pending invitations received by the user. Only users without a
  /// household can accept them (one household per user).
  final List<Invitation> incoming;

  /// Pending invitations sent by the user's household (admin view).
  final List<Invitation> outgoing;
}

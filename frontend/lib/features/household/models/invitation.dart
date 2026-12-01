import 'household_user.dart';

/// Life of an invitation (same values as `household_invitations.status`
/// in the backend schema).
enum InvitationStatus { pending, accepted, declined, cancelled }

/// An invitation to join a household, sent by username.
class Invitation {
  const Invitation({
    required this.id,
    required this.householdId,
    required this.householdName,
    required this.inviter,
    required this.invitee,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String householdId;

  /// Shown in "You've been invited to join Paradise Household".
  final String householdName;
  final HouseholdUser inviter;
  final HouseholdUser invitee;
  final InvitationStatus status;
  final DateTime createdAt;

  bool get isPending => status == InvitationStatus.pending;
}

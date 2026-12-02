import '../models/household.dart';
import '../models/household_user.dart';

/// Why a household action was refused. Codes mirror what the backend will
/// return, so screens show the same messages with the API implementation.
enum HouseholdError {
  notInHousehold('You are not in a household.'),
  alreadyInHousehold('You are already in a household. Leave it first.'),
  notAdmin('Only the household admin can do this.'),
  invalidName('Enter a household name (up to 100 characters).'),
  userNotFound('No MISE user has this username.'),
  cannotInviteSelf('You cannot invite yourself.'),
  alreadyMember('This user is already a member of your household.'),
  userInAnotherHousehold('This user already belongs to another household.'),
  invitationAlreadyPending('This user already has a pending invitation.'),
  invitationNotFound('This invitation no longer exists.'),
  invitationNotPending('This invitation was already answered or cancelled.'),
  notAMember('This user is not a member of your household.'),
  adminMustTransfer(
    'Transfer ownership to another member before leaving the household.',
  ),
  soleAdminMustDelete(
    'You are the only member. Delete the household instead of leaving it.',
  );

  const HouseholdError(this.message);

  /// Message shown to the user.
  final String message;
}

class HouseholdException implements Exception {
  const HouseholdException(this.error);

  final HouseholdError error;

  String get message => error.message;

  @override
  String toString() => 'HouseholdException(${error.name})';
}

/// Households, members and invitations (handover pp. 15–17).
///
/// Every method receives the acting user ([me]) and checks permissions
/// itself, the way the backend will: screens hide buttons, but hiding a
/// button is never what protects an action. Failures throw
/// [HouseholdException].
///
/// Today implemented on the device ([LocalHouseholdRepository]); an API
/// implementation will replace it when the backend exposes these endpoints.
abstract interface class HouseholdRepository {
  /// The user's household and pending invitations.
  Future<HouseholdSnapshot> load(HouseholdUser me);

  /// Creates a household; [me] becomes its Admin.
  Future<void> createHousehold(HouseholdUser me, String name);

  /// Accept adds [me] as Member; decline leaves the mode unchanged.
  Future<void> respondToInvitation(
    HouseholdUser me,
    String invitationId, {
    required bool accept,
  });

  /// Users whose username contains [query], for Invite member.
  Future<List<HouseholdUser>> searchUsers(HouseholdUser me, String query);

  /// Admin only. The invitation stays pending until the invitee answers.
  Future<void> invite(HouseholdUser me, String username);

  /// Admin only, pending invitations only.
  Future<void> cancelInvitation(HouseholdUser me, String invitationId);

  /// Admin only; the removed user returns to Personal Use.
  Future<void> removeMember(HouseholdUser me, String userId);

  /// Admin only: [userId] becomes Admin and [me] becomes Member, together.
  Future<void> transferOwnership(HouseholdUser me, String userId);

  /// Members, or an Admin once ownership is transferred.
  Future<void> leave(HouseholdUser me);

  /// Admin only; every member returns to Personal Use.
  Future<void> deleteHousehold(HouseholdUser me);
}

import '../../auth/models/auth_user.dart';

/// Public profile of a MISE user, as shown in household screens
/// (member list, invitations, "User found" in Invite member).
///
/// Never contains the email: other users only see the username and name.
class HouseholdUser {
  const HouseholdUser({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
  });

  factory HouseholdUser.fromAuth(AuthUser user) => HouseholdUser(
    id: user.id,
    username: user.username,
    firstName: user.firstName,
    lastName: user.lastName,
  );

  factory HouseholdUser.fromJson(Map<String, dynamic> json) => HouseholdUser(
    id: json['id'] as String,
    username: json['username'] as String,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
  );

  final String id;
  final String username;
  final String firstName;
  final String lastName;

  String get fullName => '$firstName $lastName'.trim();

  /// Letter shown in the round avatar ("Y" for You, "A" for Alex...).
  String get initial =>
      firstName.isEmpty ? '?' : firstName.substring(0, 1).toUpperCase();

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'firstName': firstName,
    'lastName': lastName,
  };
}

/// The signed-in account, as returned by the auth endpoints (API doc §5).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.emailVerified,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String,
    username: json['username'] as String,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    email: json['email'] as String,
    emailVerified: json['emailVerified'] as bool? ?? false,
  );

  /// All database IDs are strings.
  final String id;
  final String username;
  final String firstName;
  final String lastName;
  final String email;
  final bool emailVerified;
}

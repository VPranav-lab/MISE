/// SMS alert settings of one user (handover p. 14): one saved mobile
/// number, and whether alerts are on.
///
/// Turning alerts off keeps the number, so turning them back on needs no
/// typing.
class SmsSettings {
  const SmsSettings({this.phoneNumber, this.enabled = false});

  factory SmsSettings.fromJson(Map<String, dynamic> json) => SmsSettings(
    phoneNumber: json['phoneNumber'] as String?,
    enabled: json['enabled'] as bool? ?? false,
  );

  /// Normalized number ("+306912345678"), null until one is saved.
  final String? phoneNumber;
  final bool enabled;

  bool get hasNumber => phoneNumber != null;

  SmsSettings copyWith({String? phoneNumber, bool? enabled}) => SmsSettings(
    phoneNumber: phoneNumber ?? this.phoneNumber,
    enabled: enabled ?? this.enabled,
  );

  Map<String, dynamic> toJson() => {
    'phoneNumber': phoneNumber,
    'enabled': enabled,
  };
}

/// Checks and normalizes what the user types in "Mobile number".
abstract final class PhoneNumbers {
  /// Spaces, dashes, dots and brackets are only for readability.
  static final _separators = RegExp(r'[\s\-.()]');

  /// Optional "+", then 8 to 15 digits (15 is the international maximum).
  static final _valid = RegExp(r'^\+?\d{8,15}$');

  /// "+30 691 234-5678" → "+306912345678"; null if it is not a valid
  /// mobile number.
  static String? normalize(String input) {
    final compact = input.trim().replaceAll(_separators, '');
    return _valid.hasMatch(compact) ? compact : null;
  }

  static const invalidMessage =
      'Enter a valid mobile number: 8 to 15 digits, + allowed.';
}

/// Personal Use or shared household (handover p. 17).
enum WorkspaceMode { personal, household }

/// Role inside a household.
enum HouseholdRole { admin, member }

class HouseholdInfo {
  const HouseholdInfo({
    required this.id,
    required this.name,
    required this.role,
  });

  factory HouseholdInfo.fromJson(Map<String, dynamic> json) => HouseholdInfo(
    id: json['id'] as String,
    name: json['name'] as String,
    role: json['role'] == 'ADMIN' ? HouseholdRole.admin : HouseholdRole.member,
  );

  final String id;
  final String name;
  final HouseholdRole role;

  bool get isAdmin => role == HouseholdRole.admin;
}

/// The workspace whose data the user currently sees.
///
/// The client only uses this to choose what to display. Permissions are
/// always enforced by the backend: a role stored here is not a proof of
/// authorisation (API doc §5).
class WorkspaceInfo {
  const WorkspaceInfo({
    required this.mode,
    required this.workspaceId,
    required this.personalWorkspaceId,
    this.household,
  });

  factory WorkspaceInfo.fromJson(Map<String, dynamic> json) {
    final household = json['household'];
    return WorkspaceInfo(
      mode: json['mode'] == 'HOUSEHOLD'
          ? WorkspaceMode.household
          : WorkspaceMode.personal,
      workspaceId: json['workspaceId'] as String,
      personalWorkspaceId: json['personalWorkspaceId'] as String,
      household: household is Map<String, dynamic>
          ? HouseholdInfo.fromJson(household)
          : null,
    );
  }

  final WorkspaceMode mode;
  final String workspaceId;

  /// Stays available after joining a household.
  final String personalWorkspaceId;
  final HouseholdInfo? household;

  bool get isHousehold => mode == WorkspaceMode.household;
}

import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/models/workspace_info.dart';
import '../models/household.dart';
import '../models/household_user.dart';
import '../models/invitation.dart';
import 'household_repository.dart';

/// Households stored on the device until the backend exposes them.
///
/// The whole "database" (users, households, invitations) is one JSON
/// document in [SharedPreferencesAsync], read and written as a block. Each
/// action runs one after the other ([_serial]), so two quick taps cannot
/// read the same old state and overwrite each other.
///
/// Other people do not exist on a single device, so a small demo
/// directory (Kane, Alex, Sam...) makes inviting and receiving invitations
/// possible. See [_seedFor].
class LocalHouseholdRepository implements HouseholdRepository {
  LocalHouseholdRepository({required this._prefs, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const storageKey = 'mise.households.v1';

  /// Workspace of the demo "Paradise Household" (Kane admin, Alex member).
  static const demoWorkspaceId = 'local-ws-demo-paradise';

  final SharedPreferencesAsync _prefs;
  final DateTime Function() _clock;

  /// Tail of the queue of actions: each new action waits for it.
  Future<void> _queue = Future.value();

  // ---------------------------------------------------------------------
  // Reads

  @override
  Future<HouseholdSnapshot> load(HouseholdUser me) =>
      _serial((db) => db.snapshotFor(me.id), seedFor: me);

  @override
  Future<List<HouseholdUser>> searchUsers(HouseholdUser me, String query) {
    final q = query.trim().toLowerCase();
    return _serial((db) {
      if (q.isEmpty) return <HouseholdUser>[];
      return [
        for (final user in db.users.values)
          if (user.id != me.id && user.username.toLowerCase().contains(q)) user,
      ]..sort((a, b) => a.username.compareTo(b.username));
    }, seedFor: me);
  }

  // ---------------------------------------------------------------------
  // Writes

  @override
  Future<void> createHousehold(HouseholdUser me, String name) {
    final trimmed = name.trim();
    return _serial(
      (db) {
        if (trimmed.isEmpty || trimmed.length > 100) {
          throw const HouseholdException(HouseholdError.invalidName);
        }
        if (db.householdOf(me.id) != null) {
          throw const HouseholdException(HouseholdError.alreadyInHousehold);
        }
        final id = db.newId('h');
        db.households[id] = _HouseholdRow(
          id: id,
          workspaceId: 'local-ws-$id',
          name: trimmed,
          members: [_MemberRow(me.id, HouseholdRole.admin, _clock())],
        );
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> respondToInvitation(
    HouseholdUser me,
    String invitationId, {
    required bool accept,
  }) {
    return _serial(
      (db) {
        final invitation = db.invitations[invitationId];
        if (invitation == null || invitation.inviteeId != me.id) {
          throw const HouseholdException(HouseholdError.invitationNotFound);
        }
        if (invitation.status != InvitationStatus.pending) {
          throw const HouseholdException(HouseholdError.invitationNotPending);
        }
        final household = db.households[invitation.householdId];
        if (household == null) {
          throw const HouseholdException(HouseholdError.invitationNotFound);
        }
        if (accept) {
          if (db.householdOf(me.id) != null) {
            throw const HouseholdException(HouseholdError.alreadyInHousehold);
          }
          household.members.add(
            _MemberRow(me.id, HouseholdRole.member, _clock()),
          );
        }
        invitation.status = accept
            ? InvitationStatus.accepted
            : InvitationStatus.declined;
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> invite(HouseholdUser me, String username) {
    final wanted = username.trim().toLowerCase();
    return _serial(
      (db) {
        final household = db.adminHouseholdOf(me.id);
        final invitee = db.userByUsername(wanted);
        if (invitee == null) {
          throw const HouseholdException(HouseholdError.userNotFound);
        }
        if (invitee.id == me.id) {
          throw const HouseholdException(HouseholdError.cannotInviteSelf);
        }
        final inviteeHousehold = db.householdOf(invitee.id);
        if (inviteeHousehold?.id == household.id) {
          throw const HouseholdException(HouseholdError.alreadyMember);
        }
        if (inviteeHousehold != null) {
          throw const HouseholdException(HouseholdError.userInAnotherHousehold);
        }
        final duplicate = db.invitations.values.any(
          (i) =>
              i.householdId == household.id &&
              i.inviteeId == invitee.id &&
              i.status == InvitationStatus.pending,
        );
        if (duplicate) {
          throw const HouseholdException(
            HouseholdError.invitationAlreadyPending,
          );
        }
        final id = db.newId('i');
        db.invitations[id] = _InvitationRow(
          id: id,
          householdId: household.id,
          inviterId: me.id,
          inviteeId: invitee.id,
          status: InvitationStatus.pending,
          createdAt: _clock(),
        );
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> cancelInvitation(HouseholdUser me, String invitationId) {
    return _serial(
      (db) {
        final household = db.adminHouseholdOf(me.id);
        final invitation = db.invitations[invitationId];
        if (invitation == null || invitation.householdId != household.id) {
          throw const HouseholdException(HouseholdError.invitationNotFound);
        }
        if (invitation.status != InvitationStatus.pending) {
          throw const HouseholdException(HouseholdError.invitationNotPending);
        }
        invitation.status = InvitationStatus.cancelled;
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> removeMember(HouseholdUser me, String userId) {
    return _serial(
      (db) {
        final household = db.adminHouseholdOf(me.id);
        if (userId == me.id) {
          // An admin leaves through leave(), which checks ownership.
          throw const HouseholdException(HouseholdError.adminMustTransfer);
        }
        final removed = household.members.length;
        household.members.removeWhere((m) => m.userId == userId);
        if (household.members.length == removed) {
          throw const HouseholdException(HouseholdError.notAMember);
        }
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> transferOwnership(HouseholdUser me, String userId) {
    return _serial(
      (db) {
        final household = db.adminHouseholdOf(me.id);
        final target = household.memberRow(userId);
        if (target == null || userId == me.id) {
          throw const HouseholdException(HouseholdError.notAMember);
        }
        // Both roles change in the same saved state: never two admins or
        // no admin, even if the app is killed right after.
        target.role = HouseholdRole.admin;
        household.memberRow(me.id)!.role = HouseholdRole.member;
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> leave(HouseholdUser me) {
    return _serial(
      (db) {
        final household = db.householdOf(me.id);
        if (household == null) {
          throw const HouseholdException(HouseholdError.notInHousehold);
        }
        final row = household.memberRow(me.id)!;
        if (row.role == HouseholdRole.admin) {
          throw HouseholdException(
            household.members.length > 1
                ? HouseholdError.adminMustTransfer
                : HouseholdError.soleAdminMustDelete,
          );
        }
        household.members.remove(row);
      },
      seedFor: me,
      save: true,
    );
  }

  @override
  Future<void> deleteHousehold(HouseholdUser me) {
    return _serial(
      (db) {
        final household = db.adminHouseholdOf(me.id);
        db.households.remove(household.id);
        for (final invitation in db.invitations.values) {
          if (invitation.householdId == household.id &&
              invitation.status == InvitationStatus.pending) {
            invitation.status = InvitationStatus.cancelled;
          }
        }
      },
      seedFor: me,
      save: true,
    );
  }

  // ---------------------------------------------------------------------
  // Storage

  /// Runs [action] on the stored state after every earlier action, then
  /// saves it when [save] is true. If [action] throws, nothing is saved.
  Future<T> _serial<T>(
    T Function(_Db db) action, {
    required HouseholdUser seedFor,
    bool save = false,
  }) {
    final result = _queue.then((_) async {
      final db = await _read();
      final seeded = _seedFor(db, seedFor);
      final value = action(db);
      if (save || seeded) await _write(db);
      return value;
    });
    // The next action waits for this one, whether it succeeded or failed.
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<_Db> _read() async {
    final raw = await _prefs.getString(storageKey);
    return raw == null
        ? _Db.empty()
        : _Db.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> _write(_Db db) =>
      _prefs.setString(storageKey, jsonEncode(db.toJson()));

  /// First time a user opens the household features on this device:
  /// registers them in the local directory and adds the demo data.
  ///
  /// Demo: "Paradise Household" (admin Kane, member Alex), and, if the
  /// user has no household, a pending invitation from Kane so the Join
  /// flow can be tried. Sam and Lina stay free to be invited.
  /// Returns true when something changed and must be saved.
  bool _seedFor(_Db db, HouseholdUser me) {
    var changed = false;
    final known = db.users[me.id];
    if (known == null ||
        known.username != me.username ||
        known.firstName != me.firstName ||
        known.lastName != me.lastName) {
      db.users[me.id] = me;
      changed = true;
    }
    if (db.seededUserIds.contains(me.id)) return changed;

    for (final user in demoUsers) {
      db.users.putIfAbsent(user.id, () => user);
    }
    const paradiseId = 'demo-paradise';
    db.households.putIfAbsent(
      paradiseId,
      () => _HouseholdRow(
        id: paradiseId,
        workspaceId: demoWorkspaceId,
        name: 'Paradise Household',
        members: [
          _MemberRow('demo-kane', HouseholdRole.admin, _clock()),
          _MemberRow('demo-alex', HouseholdRole.member, _clock()),
        ],
      ),
    );
    if (db.householdOf(me.id) == null) {
      final id = db.newId('i');
      db.invitations[id] = _InvitationRow(
        id: id,
        householdId: paradiseId,
        inviterId: 'demo-kane',
        inviteeId: me.id,
        status: InvitationStatus.pending,
        createdAt: _clock(),
      );
    }
    db.seededUserIds.add(me.id);
    return true;
  }

  /// Demo directory: other MISE users that can be found and invited.
  static const demoUsers = [
    HouseholdUser(
      id: 'demo-kane',
      username: 'kane_mise',
      firstName: 'Kane',
      lastName: 'Walker',
    ),
    HouseholdUser(
      id: 'demo-alex',
      username: 'alex_mise',
      firstName: 'Alex',
      lastName: 'Rivera',
    ),
    HouseholdUser(
      id: 'demo-sam',
      username: 'sam_mise',
      firstName: 'Sam',
      lastName: 'Lee',
    ),
    HouseholdUser(
      id: 'demo-lina',
      username: 'lina_mise',
      firstName: 'Lina',
      lastName: 'Costa',
    ),
  ];
}

// -------------------------------------------------------------------------
// Stored rows. Mutable on purpose: an action edits them, then the whole
// document is saved. They never leave this file; screens get the
// immutable models.

class _MemberRow {
  _MemberRow(this.userId, this.role, this.joinedAt);

  factory _MemberRow.fromJson(Map<String, dynamic> json) => _MemberRow(
    json['userId'] as String,
    HouseholdRole.values.byName(json['role'] as String),
    DateTime.parse(json['joinedAt'] as String),
  );

  final String userId;
  HouseholdRole role;
  final DateTime joinedAt;

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'role': role.name,
    'joinedAt': joinedAt.toIso8601String(),
  };
}

class _HouseholdRow {
  _HouseholdRow({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.members,
  });

  factory _HouseholdRow.fromJson(Map<String, dynamic> json) => _HouseholdRow(
    id: json['id'] as String,
    workspaceId: json['workspaceId'] as String,
    name: json['name'] as String,
    members: [
      for (final m in json['members'] as List<dynamic>)
        _MemberRow.fromJson(m as Map<String, dynamic>),
    ],
  );

  final String id;
  final String workspaceId;
  final String name;
  final List<_MemberRow> members;

  _MemberRow? memberRow(String userId) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'workspaceId': workspaceId,
    'name': name,
    'members': [for (final m in members) m.toJson()],
  };
}

class _InvitationRow {
  _InvitationRow({
    required this.id,
    required this.householdId,
    required this.inviterId,
    required this.inviteeId,
    required this.status,
    required this.createdAt,
  });

  factory _InvitationRow.fromJson(Map<String, dynamic> json) => _InvitationRow(
    id: json['id'] as String,
    householdId: json['householdId'] as String,
    inviterId: json['inviterId'] as String,
    inviteeId: json['inviteeId'] as String,
    status: InvitationStatus.values.byName(json['status'] as String),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String id;
  final String householdId;
  final String inviterId;
  final String inviteeId;
  InvitationStatus status;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'householdId': householdId,
    'inviterId': inviterId,
    'inviteeId': inviteeId,
    'status': status.name,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// The stored document, with the lookups the rules need.
class _Db {
  _Db({
    required this.users,
    required this.households,
    required this.invitations,
    required this.seededUserIds,
    required this.nextId,
  });

  factory _Db.empty() => _Db(
    users: {},
    households: {},
    invitations: {},
    seededUserIds: {},
    nextId: 1,
  );

  factory _Db.fromJson(Map<String, dynamic> json) => _Db(
    users: {
      for (final u in json['users'] as List<dynamic>)
        (u as Map<String, dynamic>)['id'] as String: HouseholdUser.fromJson(u),
    },
    households: {
      for (final h in json['households'] as List<dynamic>)
        (h as Map<String, dynamic>)['id'] as String: _HouseholdRow.fromJson(h),
    },
    invitations: {
      for (final i in json['invitations'] as List<dynamic>)
        (i as Map<String, dynamic>)['id'] as String: _InvitationRow.fromJson(i),
    },
    seededUserIds: {
      for (final id in json['seededUserIds'] as List<dynamic>) id as String,
    },
    nextId: json['nextId'] as int,
  );

  final Map<String, HouseholdUser> users;
  final Map<String, _HouseholdRow> households;
  final Map<String, _InvitationRow> invitations;
  final Set<String> seededUserIds;
  int nextId;

  String newId(String prefix) => '$prefix${nextId++}';

  HouseholdUser? userByUsername(String lowercaseUsername) {
    for (final user in users.values) {
      if (user.username.toLowerCase() == lowercaseUsername) return user;
    }
    return null;
  }

  /// One household per user (backend: unique `household_members.user_id`).
  _HouseholdRow? householdOf(String userId) {
    for (final household in households.values) {
      if (household.memberRow(userId) != null) return household;
    }
    return null;
  }

  /// The household [userId] administers, or throws.
  _HouseholdRow adminHouseholdOf(String userId) {
    final household = householdOf(userId);
    if (household == null) {
      throw const HouseholdException(HouseholdError.notInHousehold);
    }
    if (household.memberRow(userId)!.role != HouseholdRole.admin) {
      throw const HouseholdException(HouseholdError.notAdmin);
    }
    return household;
  }

  HouseholdUser _user(String id) =>
      users[id] ??
      HouseholdUser(id: id, username: 'unknown', firstName: '?', lastName: '');

  Invitation _invitation(_InvitationRow row) => Invitation(
    id: row.id,
    householdId: row.householdId,
    householdName: households[row.householdId]?.name ?? 'Household',
    inviter: _user(row.inviterId),
    invitee: _user(row.inviteeId),
    status: row.status,
    createdAt: row.createdAt,
  );

  HouseholdSnapshot snapshotFor(String userId) {
    final row = householdOf(userId);
    final household = row == null
        ? null
        : Household(
            id: row.id,
            workspaceId: row.workspaceId,
            name: row.name,
            members: [
              for (final m in row.members)
                HouseholdMember(
                  user: _user(m.userId),
                  role: m.role,
                  joinedAt: m.joinedAt,
                ),
            ],
          );
    final pending = invitations.values.where(
      (i) => i.status == InvitationStatus.pending,
    );
    return HouseholdSnapshot(
      household: household,
      // Received invitations matter only while the user has no household.
      incoming: household != null
          ? const []
          : [
              for (final i in pending)
                if (i.inviteeId == userId) _invitation(i),
            ],
      outgoing:
          household == null ||
              row!.memberRow(userId)!.role != HouseholdRole.admin
          ? const []
          : [
              for (final i in pending)
                if (i.householdId == household.id) _invitation(i),
            ],
    );
  }

  Map<String, dynamic> toJson() => {
    'users': [for (final u in users.values) u.toJson()],
    'households': [for (final h in households.values) h.toJson()],
    'invitations': [for (final i in invitations.values) i.toJson()],
    'seededUserIds': seededUserIds.toList(),
    'nextId': nextId,
  };
}

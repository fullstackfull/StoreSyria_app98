/// `STAFF-001` — A COLLEAGUE ON THE MERCHANT'S TEAM, CLIENT SIDE.
/// =================================================================================================
///
/// READERS of the `GET api/admin/store-staff` payload. A colleague travels as WHO they are and WHAT
/// they may do — name, role names, account type and two status flags — never how to reach them: the
/// door sends no email or phone. EVERYTHING FAILS CLOSED: a non-map row is dropped, a missing list
/// yields an empty collection.
class StaffMember {
  final int id;
  final String name;

  /// The account type — `admin` (the owner) or `staff`.
  final String type;

  /// The role names that decide what this colleague may do. Empty is legitimate (no role yet).
  final List<String> roles;

  /// Whether this colleague may sign in, and whether their account is active.
  final bool loginEnabled;
  final bool isActive;

  /// True for the signed-in colleague's own row, so the UI marks it rather than offering to act on it.
  final bool isSelf;

  const StaffMember({
    required this.id,
    required this.name,
    required this.type,
    required this.roles,
    required this.loginEnabled,
    required this.isActive,
    required this.isSelf,
  });

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    final rawRoles = json['roles'];
    return StaffMember(
      id: _int(json['id']),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      roles: rawRoles is List
          ? rawRoles.map((r) => r.toString()).where((r) => r.isNotEmpty).toList()
          : <String>[],
      loginEnabled: json['login_enabled'] == true,
      isActive: json['is_active'] == true,
      isSelf: json['is_self'] == true,
    );
  }
}

/// The team roster.
class StaffRoster {
  final List<StaffMember> staff;

  /// True once a readable payload was parsed (distinct from "readable but empty").
  final bool readable;

  const StaffRoster({required this.staff, required this.readable});

  static const StaffRoster empty = StaffRoster(staff: <StaffMember>[], readable: false);

  factory StaffRoster.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return empty;
    }
    final rows = data['staff'];
    return StaffRoster(
      staff: rows is List
          ? rows
              .whereType<Map>()
              .map((m) => StaffMember.fromJson(Map<String, dynamic>.from(m)))
              .where((s) => s.id > 0)
              .toList()
          : <StaffMember>[],
      readable: true,
    );
  }
}

int _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

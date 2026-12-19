/// `ROLE-001` — A ROLE AND THE PERMISSIONS IT GRANTS, CLIENT SIDE.
/// =================================================================================================
///
/// READERS of the `GET api/admin/store-roles` payload — the companion to the staff roster. A role
/// travels as its name, display name and the permission names it grants; no personal data exists on
/// this surface. EVERYTHING FAILS CLOSED: a non-map row is dropped, a missing list is empty.
class StoreRole {
  final int id;
  final String name;
  final String displayName;
  final List<String> permissions;
  final int permissionCount;

  const StoreRole({
    required this.id,
    required this.name,
    required this.displayName,
    required this.permissions,
    required this.permissionCount,
  });

  factory StoreRole.fromJson(Map<String, dynamic> json) {
    final rawPerms = json['permissions'];
    final perms = rawPerms is List
        ? rawPerms.map((p) => p.toString()).where((p) => p.isNotEmpty).toList()
        : <String>[];
    return StoreRole(
      id: _int(json['id']),
      name: (json['name'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      permissions: perms,
      permissionCount: json['permission_count'] is int ? json['permission_count'] as int : perms.length,
    );
  }

  /// The label to show — the display name where there is one, else the machine name.
  String get label => displayName.isNotEmpty ? displayName : name;
}

/// The roles roster.
class StoreRoleList {
  final List<StoreRole> roles;
  final bool readable;

  const StoreRoleList({required this.roles, required this.readable});

  static const StoreRoleList empty = StoreRoleList(roles: <StoreRole>[], readable: false);

  factory StoreRoleList.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return empty;
    }
    final rows = data['roles'];
    return StoreRoleList(
      roles: rows is List
          ? rows
              .whereType<Map>()
              .map((m) => StoreRole.fromJson(Map<String, dynamic>.from(m)))
              .where((r) => r.id > 0)
              .toList()
          : <StoreRole>[],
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

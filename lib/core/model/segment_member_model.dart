/// `MKT-004` — A STATIC SEGMENT'S MEMBERS, CLIENT SIDE.
///
/// READERS of the `GET customer-segments/{id}/members` payload. The door carries id + name only (no
/// e-mail, no money), so these classes are deliberately thin. EVERYTHING FAILS CLOSED: a non-map row
/// is dropped, a non-list payload yields an empty page.
class SegmentMember {
  final int id;
  final String name;

  const SegmentMember({required this.id, required this.name});

  factory SegmentMember.fromJson(Map<String, dynamic> json) {
    return SegmentMember(
      id: _int(json['id']),
      name: (json['name'] ?? '').toString(),
    );
  }
}

/// One page of a segment's members, with the server's pagination block.
class SegmentMembersPage {
  final int segmentId;
  final String segmentName;
  final bool isDynamic;
  final List<SegmentMember> members;
  final int total;
  final int currentPage;
  final bool hasMore;

  const SegmentMembersPage({
    required this.segmentId,
    required this.segmentName,
    required this.isDynamic,
    required this.members,
    required this.total,
    required this.currentPage,
    required this.hasMore,
  });

  static const SegmentMembersPage empty = SegmentMembersPage(
    segmentId: 0,
    segmentName: '',
    isDynamic: false,
    members: <SegmentMember>[],
    total: 0,
    currentPage: 1,
    hasMore: false,
  );

  /// Read the `data` envelope of a successful `GET customer-segments/{id}/members`.
  factory SegmentMembersPage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return empty;
    }

    final segment = data['segment'];
    final Map<String, dynamic> seg =
        segment is Map ? Map<String, dynamic>.from(segment) : <String, dynamic>{};

    final rows = data['members'];
    final List<SegmentMember> members = rows is List
        ? rows
            .whereType<Map>()
            .map((m) => SegmentMember.fromJson(Map<String, dynamic>.from(m)))
            .where((m) => m.id > 0)
            .toList()
        : <SegmentMember>[];

    final pagination = data['pagination'];
    final Map<String, dynamic> page =
        pagination is Map ? Map<String, dynamic>.from(pagination) : <String, dynamic>{};

    return SegmentMembersPage(
      segmentId: _int(seg['id']),
      segmentName: (seg['name'] ?? '').toString(),
      isDynamic: seg['is_dynamic'] == true,
      members: members,
      total: _int(page['total']),
      currentPage: _int(page['current_page']) == 0 ? 1 : _int(page['current_page']),
      hasMore: page['has_more'] == true,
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

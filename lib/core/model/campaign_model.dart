/// `MKT-camp` — THE MERCHANT'S MARKETING CAMPAIGNS, CLIENT SIDE.
/// =================================================================================================
///
/// READERS of the `GET api/admin/marketing-campaigns` payload. The door is READ ONLY and carries no
/// message body — only each campaign's name, subject, status and the counts a send decided — so
/// these classes are a list of status rows, nothing more. EVERYTHING FAILS CLOSED: a non-map row is
/// dropped, a non-list payload yields an empty page, an unknown status reads `draft`.
class Campaign {
  final int id;
  final String name;
  final String subject;
  final String channel;

  /// The machine status key — one of draft/scheduled/sending/sent/cancelled. The app owns its own
  /// translated label from this; [statusLabel] is the server's English fallback.
  final String status;
  final String statusLabel;

  /// neutral / info / warning / success — the server's own tone for the badge.
  final String statusTone;

  final String? segmentName;
  final String? scheduledAt;
  final String? finishedAt;

  final int eligibleCount;
  final int sentCount;
  final int excludedCount;
  final int failedCount;

  const Campaign({
    required this.id,
    required this.name,
    required this.subject,
    required this.channel,
    required this.status,
    required this.statusLabel,
    required this.statusTone,
    required this.segmentName,
    required this.scheduledAt,
    required this.finishedAt,
    required this.eligibleCount,
    required this.sentCount,
    required this.excludedCount,
    required this.failedCount,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) {
    return Campaign(
      id: _int(json['id']),
      name: (json['name'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      channel: (json['channel'] ?? 'email').toString(),
      status: (json['status'] ?? 'draft').toString(),
      statusLabel: (json['status_label'] ?? '').toString(),
      statusTone: (json['status_tone'] ?? 'neutral').toString(),
      segmentName: json['segment_name']?.toString(),
      scheduledAt: json['scheduled_at']?.toString(),
      finishedAt: json['finished_at']?.toString(),
      eligibleCount: _int(json['eligible_count']),
      sentCount: _int(json['sent_count']),
      excludedCount: _int(json['excluded_count']),
      failedCount: _int(json['failed_count']),
    );
  }
}

/// One page of a store's campaigns.
class CampaignPage {
  /// Whether the campaigns substrate exists at all (false → the feature stands down, say so).
  final bool available;
  final List<Campaign> campaigns;
  final int total;
  final int currentPage;
  final bool hasMore;

  /// True once a readable payload was parsed (distinct from "available but empty").
  final bool readable;

  const CampaignPage({
    required this.available,
    required this.campaigns,
    required this.total,
    required this.currentPage,
    required this.hasMore,
    required this.readable,
  });

  static const CampaignPage empty = CampaignPage(
    available: false,
    campaigns: <Campaign>[],
    total: 0,
    currentPage: 1,
    hasMore: false,
    readable: false,
  );

  factory CampaignPage.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return empty;
    }

    final rows = data['campaigns'];
    final List<Campaign> campaigns = rows is List
        ? rows
            .whereType<Map>()
            .map((m) => Campaign.fromJson(Map<String, dynamic>.from(m)))
            .where((c) => c.id > 0)
            .toList()
        : <Campaign>[];

    final pagination = data['pagination'];
    final Map<String, dynamic> page =
        pagination is Map ? Map<String, dynamic>.from(pagination) : <String, dynamic>{};

    return CampaignPage(
      available: data['available'] == true,
      campaigns: campaigns,
      total: _int(page['total']),
      currentPage: _int(page['current_page']) == 0 ? 1 : _int(page['current_page']),
      hasMore: page['has_more'] == true,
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

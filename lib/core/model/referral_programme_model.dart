/// `MKT-005(a)` — THE MERCHANT'S REFERRAL PROGRAMME, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the referral screen since `MKT-005`: the rule the merchant's plan
/// sets (the commission percentage and the payout threshold) and a summary of what the programme has
/// done (how many customers hold a referral code, how many signed up with one, how many rewards were
/// granted and how much, and how many were reversed). The admin API gained its read door
/// (`GET api/admin/referral-programme`) onto the SAME authority the web screen reads
/// (`ReferralProgramme::summaryFor()`), so the two surfaces cannot disagree. This is the reader of
/// that payload, the sibling of `loyalty_programme_model`.
///
/// WHAT THESE CLASSES ARE: READERS of a payload. No network, no state. The two money figures — the
/// payout threshold and the total granted — are STRINGS to the minor unit exactly as the server sends
/// them, never parsed into a float on the client. No reward LEDGER ROW travels (the server sends the
/// summary only); the percentage is a RATE, not a currency amount. EVERYTHING FAILS CLOSED: an
/// unreadable payload yields [ReferralView.empty], whose `readable == false`.
class ReferralRule {
  /// Whether a rewarding rule is configured (the plan carries it and it is switched on).
  final bool configuredOn;

  /// The commission rate, a percentage (NOT currency). Null when no rule is configured.
  final double? percentage;

  /// The payout threshold, a money STRING to the minor unit. Null when no rule is configured.
  final String? minimumPayout;

  const ReferralRule({
    required this.configuredOn,
    required this.percentage,
    required this.minimumPayout,
  });

  factory ReferralRule.fromJson(Map<String, dynamic> json) {
    return ReferralRule(
      configuredOn: _bool(json['configured_on']),
      percentage: json['percentage'] == null ? null : _double(json['percentage']),
      minimumPayout: json['minimum_payout'] == null ? null : _money(json['minimum_payout']),
    );
  }

  static const ReferralRule zero = ReferralRule(
    configuredOn: false,
    percentage: null,
    minimumPayout: null,
  );
}

/// What the programme has done, aggregated — the merchant's own figures.
class ReferralSummary {
  final int referrers;
  final int referred;
  final int rewards;

  /// The total granted, valued in money, as a STRING to the minor unit.
  final String granted;

  /// Whether `granted` is a capped scan of the newest rows rather than the whole history.
  final bool grantedIsPartial;

  final int reversals;

  const ReferralSummary({
    required this.referrers,
    required this.referred,
    required this.rewards,
    required this.granted,
    required this.grantedIsPartial,
    required this.reversals,
  });

  factory ReferralSummary.fromJson(Map<String, dynamic> json) {
    return ReferralSummary(
      referrers: _int(json['referrers']),
      referred: _int(json['referred']),
      rewards: _int(json['rewards']),
      granted: _money(json['granted']),
      grantedIsPartial: _bool(json['granted_is_partial']),
      reversals: _int(json['reversals']),
    );
  }

  static const ReferralSummary zero = ReferralSummary(
    referrers: 0,
    referred: 0,
    rewards: 0,
    granted: '0.00',
    grantedIsPartial: false,
    reversals: 0,
  );
}

/// The whole referral payload: the rule, the summary, and why the programme is (or is not) live.
class ReferralView {
  /// Whether the payload was read. False is "nothing could be read", distinct from an off programme.
  final bool readable;

  final ReferralRule rule;
  final ReferralSummary summary;

  final bool substrateAvailable;

  /// One of `active`, `unavailable`, `off` — the word the server branches on.
  final String availability;

  const ReferralView({
    required this.readable,
    required this.rule,
    required this.summary,
    required this.substrateAvailable,
    required this.availability,
  });

  factory ReferralView.empty() {
    return const ReferralView(
      readable: false,
      rule: ReferralRule.zero,
      summary: ReferralSummary.zero,
      substrateAvailable: false,
      availability: 'off',
    );
  }

  /// Read the `data` envelope of a successful `GET referral-programme`.
  factory ReferralView.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return ReferralView.empty();
    }

    // The type tests are the guard the parser-handoff census asks for: a block that is not a Map is
    // read as the zero value rather than cast, so a malformed envelope cannot throw.
    final programme = data['programme'];
    final summary = data['summary'];

    return ReferralView(
      readable: true,
      rule: programme is Map
          ? ReferralRule.fromJson(Map<String, dynamic>.from(programme))
          : ReferralRule.zero,
      summary: summary is Map
          ? ReferralSummary.fromJson(Map<String, dynamic>.from(summary))
          : ReferralSummary.zero,
      substrateAvailable: _bool(data['substrate_available']),
      availability: data['availability']?.toString() ?? 'off',
    );
  }

  /// True only when the programme has a rule and is paying.
  bool get isActive => availability == 'active';

  /// True when the referral substrate is absent on this platform at all.
  bool get isUnavailable => availability == 'unavailable';
}

bool _bool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  final String text = value?.toString().toLowerCase().trim() ?? '';
  return text == '1' || text == 'true';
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

double _double(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

/// Money stays a STRING. The server sends it to the minor unit; the client never parses it into a
/// float, so no representation error can reach the screen. A missing or empty value reads `0.00`.
String _money(dynamic value) {
  final String text = value?.toString().trim() ?? '';
  return text.isEmpty ? '0.00' : text;
}

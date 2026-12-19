/// `MKT-005(a)` — THE MERCHANT'S FIRST-PARTY LOYALTY PROGRAMME, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the loyalty screen since `MKT-005`: the rules the merchant set
/// (how many points a unit of spend earns, what a point is worth, the redemption minimum, the share
/// cap and the coupon lifetime) and a summary of what the programme has done. The admin API gained
/// its read door (`GET api/admin/loyalty-programme`) onto the SAME authority the web screen reads
/// (`LoyaltyProgramme::forStore()` + `::summaryFor()`), so the two surfaces cannot disagree. This is
/// the reader of that payload.
///
/// NOT THE LEGACY REWARD-POINT CLIENT. `LoyaltyRepository`/`loyality_setting_screen` target the
/// VENDORED reward-club module's own settings endpoints (`/loyalitysetting`). This is the FIRST-PARTY
/// programme, a separate surface; the two never run at once (the first-party programme stands down
/// where the vendored module is installed, and says so through [LoyaltyView.availability]).
///
/// WHAT THESE CLASSES ARE: READERS of a payload. No network, no state. The only money is the
/// merchant's OWN point value and the value of their OWN outstanding balance — each a STRING to the
/// minor unit exactly as the server sends it, never parsed into a float on the client. No per-shopper
/// balance and no ledger row travels. EVERYTHING FAILS CLOSED: an unreadable payload yields
/// [LoyaltyView.empty], whose `readable == false`.
class LoyaltyRules {
  /// The toggle the merchant set.
  final bool configuredOn;

  /// Whether the programme is ACTUALLY paying (on AND earning AND a point is worth something AND the
  /// substrate is present). Can differ from [configuredOn].
  final bool rewardsAnything;

  final double pointsPerUnit;

  /// What one point is worth, as a money STRING to the minor unit (never a float).
  final String pointValue;

  final int minRedeemPoints;
  final int maxOrderShare;
  final int couponDays;

  const LoyaltyRules({
    required this.configuredOn,
    required this.rewardsAnything,
    required this.pointsPerUnit,
    required this.pointValue,
    required this.minRedeemPoints,
    required this.maxOrderShare,
    required this.couponDays,
  });

  factory LoyaltyRules.fromJson(Map<String, dynamic> json) {
    return LoyaltyRules(
      configuredOn: _bool(json['configured_on']),
      rewardsAnything: _bool(json['rewards_anything']),
      pointsPerUnit: _double(json['points_per_unit']),
      pointValue: _money(json['point_value']),
      minRedeemPoints: _int(json['min_redeem_points']),
      maxOrderShare: _int(json['max_order_share']),
      couponDays: _int(json['coupon_days']),
    );
  }

  static const LoyaltyRules zero = LoyaltyRules(
    configuredOn: false,
    rewardsAnything: false,
    pointsPerUnit: 0,
    pointValue: '0.00',
    minRedeemPoints: 0,
    maxOrderShare: 0,
    couponDays: 0,
  );
}

/// What the programme has done, aggregated — the merchant's own figures.
class LoyaltySummary {
  final int members;
  final double earned;
  final double redeemed;
  final double reversed;
  final double outstanding;

  /// The outstanding balance valued in money, as a STRING to the minor unit.
  final String outstandingValue;

  final int redemptions;

  const LoyaltySummary({
    required this.members,
    required this.earned,
    required this.redeemed,
    required this.reversed,
    required this.outstanding,
    required this.outstandingValue,
    required this.redemptions,
  });

  factory LoyaltySummary.fromJson(Map<String, dynamic> json) {
    return LoyaltySummary(
      members: _int(json['members']),
      earned: _double(json['earned']),
      redeemed: _double(json['redeemed']),
      reversed: _double(json['reversed']),
      outstanding: _double(json['outstanding']),
      outstandingValue: _money(json['outstanding_value']),
      redemptions: _int(json['redemptions']),
    );
  }

  static const LoyaltySummary zero = LoyaltySummary(
    members: 0,
    earned: 0,
    redeemed: 0,
    reversed: 0,
    outstanding: 0,
    outstandingValue: '0.00',
    redemptions: 0,
  );
}

/// The whole loyalty payload: the rules, the summary, and why the programme is (or is not) live.
class LoyaltyView {
  /// Whether the payload was read. False is "nothing could be read", distinct from an off programme.
  final bool readable;

  final LoyaltyRules rules;
  final LoyaltySummary summary;

  final bool substrateAvailable;
  final bool vendoredInstalled;

  /// One of `active`, `vendored_elsewhere`, `unavailable`, `off` — the word the server branches on.
  final String availability;

  const LoyaltyView({
    required this.readable,
    required this.rules,
    required this.summary,
    required this.substrateAvailable,
    required this.vendoredInstalled,
    required this.availability,
  });

  factory LoyaltyView.empty() {
    return const LoyaltyView(
      readable: false,
      rules: LoyaltyRules.zero,
      summary: LoyaltySummary.zero,
      substrateAvailable: false,
      vendoredInstalled: false,
      availability: 'off',
    );
  }

  /// Read the `data` envelope of a successful `GET loyalty-programme`.
  factory LoyaltyView.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return LoyaltyView.empty();
    }

    // The type tests are the guard the parser-handoff census asks for: a block that is not a Map is
    // read as the zero value rather than cast, so a malformed envelope cannot throw.
    final programme = data['programme'];
    final summary = data['summary'];

    return LoyaltyView(
      readable: true,
      rules: programme is Map
          ? LoyaltyRules.fromJson(Map<String, dynamic>.from(programme))
          : LoyaltyRules.zero,
      summary: summary is Map
          ? LoyaltySummary.fromJson(Map<String, dynamic>.from(summary))
          : LoyaltySummary.zero,
      substrateAvailable: _bool(data['substrate_available']),
      vendoredInstalled: _bool(data['vendored_installed']),
      availability: data['availability']?.toString() ?? 'off',
    );
  }

  /// True only when the programme is on and paying.
  bool get isActive => availability == 'active';

  /// True when another authority (the vendored add-on) owns points for this store.
  bool get isVendoredElsewhere => availability == 'vendored_elsewhere';

  /// True when the loyalty substrate is absent on this platform at all.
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

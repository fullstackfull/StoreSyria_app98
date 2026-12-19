import '../../network/result.dart';

/// `ANA-SUMMARY` — THE MERCHANT ANALYTICS HEADLINE, AS `api/admin/merchant-analytics` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel has the analytics dashboard (`MerchantAnalyticsController::index`): the
/// store's headline figures over a period, each stated with the caveats that keep it honest. The
/// admin API gained a READ door onto the SAME reader (`MerchantAnalyticsFigures::forStore`), so the
/// app can show how the store is doing. This is the reader of that payload.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - THE OPERATIONAL HALF ONLY, AND NO MONEY. Five KPIs travel — orders, visits, conversion,
///     customers, retention — all counts and ratios. The money tiles (payments, profit) stay on the
///     web dashboard; this model reads no price or currency.
///   - THE CAVEATS ARE MACHINE KEYS, NOT PROSE. Each figure carries its `caveats` as the server's
///     machine keys and whether it `authoritative`ly stands; the app owns the wording, because the
///     admin API does not run `SetLocate`. The screen shows a "qualified" marker when a figure is
///     not authoritative or carries caveats, rather than a confident bare number.
///   - EVERYTHING FAILS CLOSED. A payload that cannot be read yields [MerchantAnalyticsView.empty],
///     which says `readable == false` — "nothing could be read" — and every KPI is an
///     [MerchantAnalyticsKpi.empty] whose value is null, never a confident zero.
class MerchantAnalyticsKpi {
  /// The figure as the server formatted it, or null when it does not authoritatively stand.
  final String? value;

  /// The server's machine caveat keys for this figure (the app translates them).
  final List<String> caveats;

  /// False only for a BLOCKING caveat: an ordinary caveat qualifies a figure, a blocking one
  /// disqualifies it, and then [value] is null.
  final bool authoritative;

  const MerchantAnalyticsKpi({
    required this.value,
    required this.caveats,
    required this.authoritative,
  });

  /// Fail-closed: a figure that could not be read stands on nothing.
  factory MerchantAnalyticsKpi.empty() =>
      const MerchantAnalyticsKpi(value: null, caveats: <String>[], authoritative: false);

  /// Whether the figure has a value to show at all.
  bool get hasValue => value != null && value!.isNotEmpty;

  factory MerchantAnalyticsKpi.fromJson(dynamic json) {
    if (json is! Map) {
      return MerchantAnalyticsKpi.empty();
    }
    final map = Map<String, dynamic>.from(json);
    final rawValue = map['value'];
    return MerchantAnalyticsKpi(
      value: rawValue?.toString(),
      caveats: _stringList(map['caveats']),
      authoritative: map['authoritative'] == true,
    );
  }
}

class MerchantAnalyticsPeriod {
  final String key;
  final String from;
  final String to;
  final int days;
  final bool wasAskedFor;

  /// Whether the requested span exceeded the server's clamp. The app says so; the server does not
  /// send the prose.
  final bool clamped;

  const MerchantAnalyticsPeriod({
    required this.key,
    required this.from,
    required this.to,
    required this.days,
    required this.wasAskedFor,
    required this.clamped,
  });

  factory MerchantAnalyticsPeriod.empty() => const MerchantAnalyticsPeriod(
        key: '',
        from: '',
        to: '',
        days: 0,
        wasAskedFor: false,
        clamped: false,
      );

  factory MerchantAnalyticsPeriod.fromJson(dynamic json) {
    if (json is! Map) {
      return MerchantAnalyticsPeriod.empty();
    }
    final map = Map<String, dynamic>.from(json);
    return MerchantAnalyticsPeriod(
      key: _string(map['key']),
      from: _string(map['from']),
      to: _string(map['to']),
      days: _int(map['days']) ?? 0,
      wasAskedFor: map['was_asked_for'] == true,
      clamped: map['clamped'] == true,
    );
  }
}

class MerchantAnalyticsView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "all zero".
  final bool readable;

  final MerchantAnalyticsKpi orders;
  final MerchantAnalyticsKpi visits;
  final MerchantAnalyticsKpi conversion;
  final MerchantAnalyticsKpi customers;
  final MerchantAnalyticsKpi retention;

  final MerchantAnalyticsPeriod period;
  final int storeId;

  const MerchantAnalyticsView({
    required this.readable,
    required this.orders,
    required this.visits,
    required this.conversion,
    required this.customers,
    required this.retention,
    required this.period,
    required this.storeId,
  });

  /// Fail-closed: nothing could be read.
  factory MerchantAnalyticsView.empty() => MerchantAnalyticsView(
        readable: false,
        orders: MerchantAnalyticsKpi.empty(),
        visits: MerchantAnalyticsKpi.empty(),
        conversion: MerchantAnalyticsKpi.empty(),
        customers: MerchantAnalyticsKpi.empty(),
        retention: MerchantAnalyticsKpi.empty(),
        period: MerchantAnalyticsPeriod.empty(),
        storeId: 0,
      );

  /// The five KPIs in the web dashboard's display order, each with its translation key, so the screen
  /// lays out a stable tile set rather than hard-coding five widgets.
  List<MerchantAnalyticsTile> get tiles => <MerchantAnalyticsTile>[
        MerchantAnalyticsTile('merchant_analytics_orders', orders),
        MerchantAnalyticsTile('merchant_analytics_visits', visits),
        MerchantAnalyticsTile('merchant_analytics_conversion', conversion),
        MerchantAnalyticsTile('merchant_analytics_customers', customers),
        MerchantAnalyticsTile('merchant_analytics_retention', retention),
      ];

  factory MerchantAnalyticsView.fromData(dynamic data) {
    if (data is! Map) {
      return MerchantAnalyticsView.empty();
    }

    final map = Map<String, dynamic>.from(data);
    final kpis = jsonMap(map['kpis']);

    return MerchantAnalyticsView(
      readable: true,
      orders: MerchantAnalyticsKpi.fromJson(jsonMap(kpis['orders'])),
      visits: MerchantAnalyticsKpi.fromJson(jsonMap(kpis['visits'])),
      conversion: MerchantAnalyticsKpi.fromJson(jsonMap(kpis['conversion'])),
      customers: MerchantAnalyticsKpi.fromJson(jsonMap(kpis['customers'])),
      retention: MerchantAnalyticsKpi.fromJson(jsonMap(kpis['retention'])),
      period: MerchantAnalyticsPeriod.fromJson(jsonMap(map['period'])),
      storeId: _int(map['store_id']) ?? 0,
    );
  }
}

/// One KPI paired with the translation key the screen labels it by.
class MerchantAnalyticsTile {
  final String labelKey;
  final MerchantAnalyticsKpi kpi;

  const MerchantAnalyticsTile(this.labelKey, this.kpi);
}

List<String> _stringList(dynamic value) {
  final out = <String>[];
  for (final v in jsonList(value)) {
    out.add(v.toString());
  }
  return out;
}

String _string(dynamic value) => value == null ? '' : value.toString();

int? _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

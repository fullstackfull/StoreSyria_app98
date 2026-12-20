import 'package:get/get.dart';

import '../../view/new_widgets/order_status_badge.dart';

/// `ANA-002` — THE ORDER-STATUS COUNT, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the order-status report since `ANA-002` — how many of a store's
/// orders sit in each `delivered_status`, optionally within a period. The admin API gained its read
/// door (`GET api/admin/order-status-report`) reusing the web screen's own aggregation, and this is
/// the reader of that payload.
///
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT. They are READERS of a payload: no network, no
/// state, no money. A status is an operational fact, not a figure — the server sends only a status
/// value and a count, so this reader has no money field to parse and never shows one.
///
/// THE STATUS LABELS ARE TRANSLATED FROM THE INTEGER, NEVER PRINTED RAW. The admin API does not run
/// `SetLocate`, so the server sends the raw integer `delivered_status` and the labelling is the
/// client's — through [StatusBadgeHelper.getOrderLabel], the SAME map the order list and detail
/// screens already use, so a status reads identically wherever it appears. The server's out-of-range
/// "other" bucket arrives as status [OrderStatusCount.otherStatus] (`-1`) and is labelled on its own.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [OrderStatusReport.empty], which
/// says `readable == false` and carries no counts — "nothing could be read", not "no orders".

/// One `{status, count}` row of the report.
class OrderStatusCount {
  /// The out-of-range bucket the server sends when an order's `delivered_status` is none of 0..8.
  static const int otherStatus = -1;

  final int status;
  final int count;

  const OrderStatusCount({required this.status, required this.count});

  factory OrderStatusCount.fromJson(Map<String, dynamic> json) {
    return OrderStatusCount(
      status: _int(json['status']),
      count: _int(json['count']),
    );
  }

  /// Whether this is the catch-all bucket rather than a known status.
  bool get isOther => status == otherStatus;

  /// The merchant-language label for this row. Known statuses go through the app's one status map;
  /// the `-1` bucket is named on its own so a real status's label is never borrowed for it.
  String get label => isOther ? 'order_status_other'.tr : StatusBadgeHelper.getOrderLabel(status);
}

/// The period window the report was counted over, echoed by the server.
class OrderStatusPeriod {
  /// An `AnalyticsPeriod` key (e.g. `last_30_days`), or empty when counting all time.
  final String key;

  /// ISO dates bounding the window, or empty when all time.
  final String from;
  final String to;

  /// True when no period was applied — the count is all time.
  final bool allTime;

  /// True when the requested span was clamped to the server's maximum.
  final bool clamped;

  const OrderStatusPeriod({
    required this.key,
    required this.from,
    required this.to,
    required this.allTime,
    required this.clamped,
  });

  /// The all-time window, the default when the server sends no period or an unreadable one.
  factory OrderStatusPeriod.allTimeWindow() {
    return const OrderStatusPeriod(key: '', from: '', to: '', allTime: true, clamped: false);
  }

  factory OrderStatusPeriod.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return OrderStatusPeriod.allTimeWindow();
    }
    return OrderStatusPeriod(
      key: json['key']?.toString() ?? '',
      from: json['from']?.toString() ?? '',
      to: json['to']?.toString() ?? '',
      allTime: json['all_time'] == true,
      clamped: json['clamped'] == true,
    );
  }
}

/// The whole report: the per-status counts, the total, and the window they were counted over.
class OrderStatusReport {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real zero total.
  final bool readable;

  final List<OrderStatusCount> counts;
  final int total;
  final OrderStatusPeriod period;

  const OrderStatusReport({
    required this.readable,
    required this.counts,
    required this.total,
    required this.period,
  });

  /// The fail-closed value: readable is false, no counts, all-time window.
  factory OrderStatusReport.empty() {
    return OrderStatusReport(
      readable: false,
      counts: const <OrderStatusCount>[],
      total: 0,
      period: OrderStatusPeriod.allTimeWindow(),
    );
  }

  /// Read the `data` envelope of a successful `GET order-status-report`.
  factory OrderStatusReport.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return OrderStatusReport.empty();
    }

    final rawCounts = data['counts'];
    final counts = <OrderStatusCount>[];
    if (rawCounts is List) {
      for (final row in rawCounts) {
        if (row is Map) {
          counts.add(OrderStatusCount.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }

    return OrderStatusReport(
      readable: true,
      counts: counts,
      total: _int(data['total']),
      period: OrderStatusPeriod.fromJson(
        data['period'] is Map ? Map<String, dynamic>.from(data['period'] as Map) : null,
      ),
    );
  }

  /// True when the store has no orders in the window — a real, readable zero.
  bool get isEmpty => readable && total == 0;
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

import '../../network/result.dart';

/// `ORD-009` — THE "NEEDS FOLLOW-UP" CENTRE, AS `api/admin/order-follow-up` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel has a follow-up centre (`OrderFollowUpController::index`): every order
/// waiting on the merchant, grouped by the REASON each one does. The admin API gained its read door
/// onto the SAME authority (`App\Support\Orders\OrderFollowUp::reasonsFor`), so the two surfaces
/// cannot disagree. This is the reader of that payload.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - THE REASON HEADINGS AND NEXT STEPS ARE COMPOSED SERVER-SIDE. [FollowUpReason] carries the
///     `label` and `guidance` the server translated (keyed on `?lang=`), so the app renders a
///     merchant's language without a second copy of the vocabulary that could drift from the web
///     screen's.
///   - NO MONEY TRAVELS. A reason is a fact about `delivered_status`/`return_status`; this model
///     reads no order total and sums nothing.
///   - EVERYTHING FAILS CLOSED. A payload that cannot be read yields [FollowUpView.empty], which says
///     `readable == false` and carries no orders — "nothing could be read", not "nothing is waiting".
class FollowUpReason {
  /// The stable reason key (`return_requested`, `awaiting_confirmation`, …). Kept verbatim so a new
  /// server reason renders under its own heading rather than being dropped.
  final String key;

  /// The merchant-facing heading, composed and translated server-side.
  final String label;

  /// The one-line next step, composed and translated server-side.
  final String guidance;

  const FollowUpReason({required this.key, required this.label, required this.guidance});

  factory FollowUpReason.fromJson(Map<String, dynamic> json) {
    return FollowUpReason(
      key: _string(json['key']),
      label: _string(json['label']),
      guidance: _string(json['guidance']),
    );
  }
}

/// One order waiting on the merchant, with every reason it is waiting.
class FollowUpOrder {
  final int id;

  /// The human reference the web screen shows (`product_order_id`, else the row id).
  final String reference;

  /// The order date exactly as the server composed it, or null when none is recorded (never guessed).
  final String? orderDate;

  /// The raw `delivered_status` column verbatim, so the client can badge it.
  final String status;

  /// A machine-readable state (0..8), or null when the status is one no workflow can read — which is
  /// itself a reason (`state_unreadable`).
  final int? state;

  /// The `ORD-008` fulfilment stage, or null when that dimension is unavailable.
  final String? fulfilmentStage;

  /// Every reason this order is waiting, in the server's urgency order (most urgent first).
  final List<FollowUpReason> reasons;

  const FollowUpOrder({
    required this.id,
    required this.reference,
    required this.orderDate,
    required this.status,
    required this.state,
    required this.fulfilmentStage,
    required this.reasons,
  });

  factory FollowUpOrder.fromJson(Map<String, dynamic> json) {
    final reasons = <FollowUpReason>[];
    for (final r in jsonList(json['reasons'])) {
      // The parser-handoff guard the census asks for: a non-Map element is skipped rather than cast.
      if (r is Map) {
        reasons.add(FollowUpReason.fromJson(Map<String, dynamic>.from(r)));
      }
    }

    return FollowUpOrder(
      id: _int(json['id']) ?? 0,
      reference: _string(json['reference']),
      orderDate: _nullableString(json['order_date']),
      status: _string(json['status']),
      state: _int(json['state']),
      fulfilmentStage: _nullableString(json['fulfilment_stage']),
      reasons: reasons,
    );
  }
}

class FollowUpView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "nothing is
  /// waiting".
  final bool readable;

  final List<FollowUpOrder> orders;

  /// The per-reason counts across this page, keyed by reason key.
  final Map<String, int> counts;

  /// The whole reason vocabulary in the server's urgency order, so the client can lay out groups
  /// without hard-coding the set or the order.
  final List<String> reasons;

  final int page;
  final int lastPage;
  final int total;

  const FollowUpView({
    required this.readable,
    required this.orders,
    required this.counts,
    required this.reasons,
    required this.page,
    required this.lastPage,
    required this.total,
  });

  /// Fail-closed: nothing could be read.
  factory FollowUpView.empty() => const FollowUpView(
        readable: false,
        orders: <FollowUpOrder>[],
        counts: <String, int>{},
        reasons: <String>[],
        page: 1,
        lastPage: 1,
        total: 0,
      );

  /// True when the read succeeded but no order is waiting — distinct from [readable].
  bool get isEmpty => orders.isEmpty;

  /// The count for one reason, or 0.
  int countFor(String reason) => counts[reason] ?? 0;

  /// Build from the whole `data` block. Anything that is not a Map fails closed.
  factory FollowUpView.fromData(dynamic data) {
    if (data is! Map) {
      return FollowUpView.empty();
    }

    final map = Map<String, dynamic>.from(data);

    final orders = <FollowUpOrder>[];
    for (final row in jsonList(map['orders'])) {
      if (row is Map) {
        orders.add(FollowUpOrder.fromJson(Map<String, dynamic>.from(row)));
      }
    }

    final counts = <String, int>{};
    final rawCounts = map['counts'];
    if (rawCounts is Map) {
      rawCounts.forEach((key, value) {
        counts[key.toString()] = _int(value) ?? 0;
      });
    }

    final reasons = <String>[];
    for (final r in jsonList(map['reasons'])) {
      reasons.add(r.toString());
    }

    return FollowUpView(
      readable: true,
      orders: orders,
      counts: counts,
      reasons: reasons,
      page: _int(map['page']) ?? 1,
      lastPage: _int(map['last_page']) ?? 1,
      total: _int(map['total']) ?? orders.length,
    );
  }
}

String _string(dynamic value) => value == null ? '' : value.toString();

String? _nullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final s = value.toString();
  return s.isEmpty ? null : s;
}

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

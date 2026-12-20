import 'package:get/get.dart';

/// `RET-002` — THE RETURN-INSPECTION WORKLIST, CLIENT SIDE.
/// =================================================================================================
///
/// The merchant web panel has shown the return-inspection queue since `RET-002` — every returned
/// line of a store, across orders, and whether each has been inspected yet. The admin API gained its
/// read door in the same change that added these classes (`GET api/admin/order-returns`), and this
/// is the reader of that payload.
///
/// -------------------------------------------------------------------------------------------------
/// WHAT THESE CLASSES ARE, AND WHAT THEY ARE NOT
/// -------------------------------------------------------------------------------------------------
///
/// They are READERS of a payload. They touch no network, hold no state, and compute no money. **The
/// server's `ReturnInspectionQueue` builder is the authority on what is in the worklist** — the
/// tenancy predicate is its, the parsing of each order's lines is its, and NO PER-LINE FIGURE
/// TRAVELS: a line carries identifiers, a quantity, a name and a verdict/condition, never a price or
/// a refund, because `RefundIntegrityService` owns money on the server and a second answer would
/// drift. So this reader has no money field to parse and never shows one.
///
/// WHY THE CONDITION AND STATE KEYS ARE TRANSLATED FROM THE KEY, NEVER PRINTED RAW. The admin API
/// does not run `SetLocate`, so any `*_label` the server could send would arrive in the account's
/// STORED language rather than the phone's — the same reason `order_exchange.dart` translates its
/// keys. These labels are resolved from the stable key through GetX, and an unrecognised key falls
/// to a neutral sentence rather than a raw lowercase token.
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [OrderReturnWorklist.empty], which
/// says `available == false` and `readable == false` and carries no orders — "nothing could be read"
/// and not "nothing to inspect", which are different news to a merchant.

/// The `Order.return_status` values the worklist shows, as `ReturnInspectionQueue::STATES` declares.
class ReturnState {
  const ReturnState._();

  /// A return the shopper has requested, not yet approved.
  static const int requested = 1;

  /// A return the merchant has approved; its lines await an inspection verdict.
  static const int approved = 2;

  static const List<int> all = <int>[requested, approved];

  /// The merchant-language sentence for a state, or a neutral one for a value this app has not been
  /// taught. Reporting a wrong state is worse than reporting a general one.
  static String labelFor(int? state) {
    switch (state) {
      case requested:
        return 'returns_state_requested'.tr;
      case approved:
        return 'returns_state_approved'.tr;
      default:
        return 'returns_state_other'.tr;
    }
  }
}

/// The condition a line's recorded verdict puts it in, as `ReturnInspectionQueue` writes `condition`.
class ReturnLineCondition {
  const ReturnLineCondition._();

  /// No verdict recorded yet — the line is waiting to be inspected.
  static const String awaiting = 'awaiting';

  /// A verdict that says the line may go back on sale.
  static const String resellable = 'resellable';

  /// A verdict that withholds the line from sale.
  static const String withheld = 'withheld';

  static const List<String> all = <String>[awaiting, resellable, withheld];

  /// The condition a stored value names, or [awaiting] when it names none — fail-closed, because an
  /// unknown condition must not read as "already cleared for resale".
  static String conditionOf(Object? raw) {
    if (raw is! String) return awaiting;
    return all.contains(raw) ? raw : awaiting;
  }

  /// The merchant-language sentence for a condition.
  static String labelFor(String condition) {
    switch (condition) {
      case resellable:
        return 'returns_condition_resellable'.tr;
      case withheld:
        return 'returns_condition_withheld'.tr;
      case awaiting:
      default:
        return 'returns_condition_awaiting'.tr;
    }
  }
}

/// THE VERDICT VOCABULARY, as `ReturnInspection::VERDICTS` declares it on the server. A verdict is a
/// CONDITION, not a credit — the boolean beside each is "may this go back on sale", and the server is
/// the authority on it; this map is only so the control offers the keys the engine will accept, and
/// fails to send one it will not. Keeping the keys here in step with the server is pinned by the
/// contract suite's verdict case.
class ReturnVerdict {
  const ReturnVerdict._();

  /// Sound, may return to sale.
  static const String resellable = 'resellable';

  /// Damaged, withheld from sale.
  static const String damaged = 'damaged';

  /// Held back pending a closer look, withheld from sale.
  static const String quarantined = 'quarantined';

  /// Never arrived, withheld from sale.
  static const String notReceived = 'not_received';

  /// The verdicts a merchant may choose, in the order the control offers them. The resellable one
  /// leads because it is the common case at the counter.
  static const List<String> all = <String>[resellable, damaged, quarantined, notReceived];

  /// The merchant-language label for a verdict, or a neutral one for a key this app has not been
  /// taught — so a server that grows a verdict shows a general word rather than a raw token.
  static String labelFor(String verdict) {
    switch (verdict) {
      case resellable:
        return 'returns_verdict_resellable'.tr;
      case damaged:
        return 'returns_verdict_damaged'.tr;
      case quarantined:
        return 'returns_verdict_quarantined'.tr;
      case notReceived:
        return 'returns_verdict_not_received'.tr;
      default:
        return 'returns_verdict_other'.tr;
    }
  }
}

/// THE ROW THE SERVER RECORDED, read back off the write door's envelope. The engine is the authority:
/// whether the line may return to sale (`resellable`) and the resulting `condition` are the server's
/// answers, not recomputed here. Fails closed — an unparseable reply is not a recorded verdict.
class RecordedReturnVerdict {
  RecordedReturnVerdict({
    required this.orderId,
    required this.productId,
    required this.variantId,
    required this.verdict,
    required this.resellable,
    required this.condition,
    required this.message,
  });

  final int orderId;
  final int productId;
  final int variantId;
  final String verdict;

  /// The server's answer to "may this go back on sale", never recomputed from [verdict] on the client.
  final bool resellable;

  /// One of [ReturnLineCondition], the condition the recorded verdict puts the line in.
  final String condition;

  /// The server's own sentence, already in the merchant's language.
  final String message;

  factory RecordedReturnVerdict.fromJson(Map<String, dynamic> json) {
    return RecordedReturnVerdict(
      orderId: OrderReturnLine._int(json['order_id']),
      productId: OrderReturnLine._int(json['product_id']),
      variantId: OrderReturnLine._int(json['variant_id']),
      verdict: (json['verdict'] ?? '').toString(),
      resellable: json['resellable'] == true,
      condition: ReturnLineCondition.conditionOf(json['condition']),
      message: (json['message'] ?? '').toString(),
    );
  }
}

/// ONE RETURNED LINE, as `ReturnInspectionQueue::linesOf()` serialises it. No money field exists by
/// construction of the builder — see the file header.
class OrderReturnLine {
  OrderReturnLine({
    required this.productId,
    required this.variantId,
    required this.quantity,
    required this.name,
    required this.variantName,
    required this.shopperFlagged,
    required this.verdict,
    required this.condition,
  });

  final int productId;
  final int variantId;
  final int quantity;
  final String? name;
  final String? variantName;

  /// The shopper flagged this line as the one they are returning. Carried, never used as a filter —
  /// it tells the merchant where to look first.
  final bool shopperFlagged;

  /// The raw verdict token recorded against the line, or null when none is. Display uses [condition].
  final String? verdict;

  /// One of [ReturnLineCondition]; `awaiting` when no verdict is recorded (fail-closed).
  final String condition;

  bool get isAwaiting => condition == ReturnLineCondition.awaiting;

  /// The merchant-language sentence for this line's condition.
  String get conditionLabel => ReturnLineCondition.labelFor(condition);

  static int _int(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('${raw ?? ''}') ?? 0;
  }

  static String? _string(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) return raw;
    return null;
  }

  factory OrderReturnLine.fromJson(Map<String, dynamic> json) {
    return OrderReturnLine(
      productId: _int(json['product_id']),
      variantId: _int(json['variant_id']),
      quantity: _int(json['quantity']),
      name: _string(json['name']),
      variantName: _string(json['variant_name']),
      shopperFlagged: json['shopper_flagged'] == true,
      verdict: _string(json['verdict']),
      condition: ReturnLineCondition.conditionOf(json['condition']),
    );
  }
}

/// ONE ORDER ON THE WORKLIST, with its returned lines and a count of those still awaiting a verdict.
class OrderReturnRow {
  OrderReturnRow({
    required this.orderId,
    required this.orderReference,
    required this.returnStatus,
    required this.lines,
    required this.awaiting,
    required this.readable,
  });

  final int orderId;
  final String orderReference;
  final int returnStatus;
  final List<OrderReturnLine> lines;

  /// How many of this order's lines still await a verdict.
  final int awaiting;

  /// False when the order's line record could not be parsed — the merchant is told, rather than
  /// shown an empty (and falsely reassuring) line set.
  final bool readable;

  String get stateLabel => ReturnState.labelFor(returnStatus);

  factory OrderReturnRow.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'];
    final lines = <OrderReturnLine>[];
    if (rawLines is List) {
      for (final line in rawLines) {
        if (line is Map) {
          lines.add(OrderReturnLine.fromJson(Map<String, dynamic>.from(line)));
        }
      }
    }

    return OrderReturnRow(
      orderId: OrderReturnLine._int(json['order_id']),
      orderReference: (json['order_reference'] ?? '').toString(),
      returnStatus: OrderReturnLine._int(json['return_status']),
      lines: lines,
      awaiting: OrderReturnLine._int(json['awaiting']),
      readable: json['readable'] != false,
    );
  }
}

/// THE WHOLE WORKLIST ENVELOPE, as `ReturnInspectionQueue::forStore()` returns it.
class OrderReturnWorklist {
  OrderReturnWorklist({
    required this.available,
    required this.readable,
    required this.inspectionRequired,
    required this.state,
    required this.orders,
    required this.totalOrders,
    required this.awaitingOnThisPage,
    required this.page,
    required this.perPage,
    required this.pages,
  });

  /// Whether the inspection records are installed on this server at all.
  final bool available;

  /// Whether the worklist could be read (false on a read failure).
  final bool readable;

  /// Whether this store's policy holds an uninspected line from sale — which makes an awaiting line
  /// urgent rather than merely unrecorded.
  final bool inspectionRequired;

  /// The state the worklist is filtered to (1/2), or null for the unfiltered worklist.
  final int? state;

  final List<OrderReturnRow> orders;
  final int totalOrders;
  final int awaitingOnThisPage;
  final int page;
  final int perPage;
  final int pages;

  bool get isEmpty => orders.isEmpty;

  /// A worklist that could not be read. Fails closed: not available, not readable, no orders.
  factory OrderReturnWorklist.empty() {
    return OrderReturnWorklist(
      available: false,
      readable: false,
      inspectionRequired: false,
      state: null,
      orders: <OrderReturnRow>[],
      totalOrders: 0,
      awaitingOnThisPage: 0,
      page: 1,
      perPage: 25,
      pages: 0,
    );
  }

  factory OrderReturnWorklist.fromJson(Map<String, dynamic> json) {
    final rawOrders = json['orders'];
    final orders = <OrderReturnRow>[];
    if (rawOrders is List) {
      for (final order in rawOrders) {
        if (order is Map) {
          orders.add(OrderReturnRow.fromJson(Map<String, dynamic>.from(order)));
        }
      }
    }

    int asInt(Object? raw, int fallback) {
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      return int.tryParse('${raw ?? ''}') ?? fallback;
    }

    return OrderReturnWorklist(
      available: json['available'] == true,
      readable: json['readable'] == true,
      inspectionRequired: json['inspection_required'] == true,
      state: json['state'] == null ? null : asInt(json['state'], 0),
      orders: orders,
      totalOrders: asInt(json['total_orders'], 0),
      awaitingOnThisPage: asInt(json['awaiting_on_this_page'], 0),
      page: asInt(json['page'], 1),
      perPage: asInt(json['per_page'], 25),
      pages: asInt(json['pages'], 0),
    );
  }
}

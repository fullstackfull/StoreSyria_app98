/// P05-08 — the customer money ledger, as the admin API hands it over.
///
/// WHAT THIS IS FOR, and it is a correction rather than an addition. The app already showed
/// `total_spend`, and it showed it under the label `total_payments` — "Total Payments" /
/// "إجمالي المدفوعات". That is the name of a DIFFERENT figure. `total_spend` is order value;
/// payments collected is `ledger.payments_collected`, a separate number the server has been
/// sending and this client has been dropping. So a merchant has been reading order value as
/// though it were money received.
///
/// THE SERVER SENDS EIGHT KEYS IN BOTH BRANCHES of `DashboardController::customerLedgerPayload()`
/// — the refusal branch and the resolved one — so a reader never has to ask whether a key exists,
/// only whether a VALUE is available.
///
/// `available` IS THE WHOLE CONTRACT, AND NULL IS NOT ZERO. The server computes it as
/// `collected !== null && retained !== null`: it is false if EITHER figure is unreadable, which
/// happens when there is no ledger row at all, or when the customer's money spans several
/// currencies — which the server lists in the note and NEVER adds together. Rendering `0.00` for
/// any of those would state, in the most confident form the UI has, something nobody measured.
/// So every accessor here answers null and the screen renders the NOTE instead of a number.
///
/// THE NOTES ARE THE SERVER'S SENTENCES AND ARE NOT TRANSLATED HERE. They are composed per
/// customer — they name the other currencies, the amount carrying no currency, the reason a
/// figure could not be read — so there is no fixed string to put in `ar.dart`. The server
/// renders them through `__()` in the merchant's own language. A client-side copy would be a
/// second, drifting statement of a rule that already exists once.
///
/// AND IT IS NOT A PREDICTION. §15.3 defines lifetime value as payments COLLECTED over an
/// unbounded window — a record of what happened. A predicted lifetime value is a different
/// product decision and is the owner's; nothing here may invent one.
class CustomerLedger {
  const CustomerLedger({
    required this.available,
    this.paymentsCollected,
    this.netRetained,
    this.period,
    this.attribution,
    this.paymentsCollectedNote,
    this.netRetainedNote,
    this.orderValueNote,
  });

  /// False means a figure was WITHHELD, not that it is zero. See the class note.
  final bool available;

  /// Lifetime value: the money actually collected from this customer, over an unbounded window.
  /// Null whenever [available] is false.
  final String? paymentsCollected;

  /// What the store kept after refunds. Null whenever [available] is false.
  final String? netRetained;

  /// The window the figures cover, already rendered by the server (e.g. "all time").
  final String? period;

  /// How the server tied orders to this customer. `billing_email` is the one a merchant must be
  /// told about: it explains an otherwise inexplicable screen — money against a customer whose
  /// order count is zero — and [explainsZeroOrders] is that question asked directly.
  final String? attribution;

  final String? paymentsCollectedNote;
  final String? netRetainedNote;

  /// The hint belonging to `total_spend`, which is ORDER VALUE and keeps its shipped meaning.
  /// Sent in both branches, so it is present even when the two money figures are withheld.
  final String? orderValueNote;

  static const String attributionBillingEmail = 'billing_email';
  static const String attributionUnresolvable = 'unresolvable';

  /// `orders: 0` beside a non-zero payments figure is LEGITIMATE, not a bug to paper over: the
  /// customer has no order of their own and the money comes from guest orders billed to their
  /// email address. The server says so in the note; the screen surfaces the attribution rather
  /// than hiding the mismatch, because a merchant who cannot see why the two disagree will
  /// assume one of them is broken.
  bool get explainsZeroOrders => attribution == attributionBillingEmail;

  /// True when there is a figure to print. Kept as its own getter so a call site reads as the
  /// question it is asking, and so "withheld" cannot be spelled as `?? '0'` by accident.
  bool get hasPaymentsCollected => available && (paymentsCollected ?? '').isNotEmpty;

  bool get hasNetRetained => available && (netRetained ?? '').isNotEmpty;

  /// A customer row that carried no `ledger` object at all — an older server, or a response shape
  /// this client does not recognise. Unavailable with no notes: the screen prints nothing rather
  /// than inventing a sentence the server did not send.
  static const CustomerLedger absent = CustomerLedger(available: false);

  /// NO `?? 0` AND NO `?? '0'` ANYWHERE IN HERE. `available` is read strictly: anything that is
  /// not boolean `true` is false, so a server that one day sends `"true"` or `1` is treated as
  /// withheld — the safe direction, because the alternative is printing a figure on the strength
  /// of a type coercion.
  factory CustomerLedger.fromJson(Map<String, dynamic> json) {
    String? text(Object? v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    return CustomerLedger(
      available: json['available'] == true,
      paymentsCollected: text(json['payments_collected']),
      netRetained: text(json['net_retained']),
      period: text(json['period']),
      attribution: text(json['attribution']),
      paymentsCollectedNote: text(json['payments_collected_note']),
      netRetainedNote: text(json['net_retained_note']),
      orderValueNote: text(json['order_value_note']),
    );
  }

  /// Parse whatever sat under the `ledger` key, including nothing at all.
  static CustomerLedger parse(Object? raw) {
    if (raw is Map) {
      return CustomerLedger.fromJson(
        raw.map((k, v) => MapEntry(k.toString(), v)),
      );
    }

    return absent;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'available': available,
        'payments_collected': paymentsCollected,
        'net_retained': netRetained,
        'period': period,
        'attribution': attribution,
        'payments_collected_note': paymentsCollectedNote,
        'net_retained_note': netRetainedNote,
        'order_value_note': orderValueNote,
      };
}

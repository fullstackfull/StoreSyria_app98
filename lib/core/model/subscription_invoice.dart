// `SAAS-001` — THE SUBSCRIPTION INVOICES, CLIENT SIDE.
// =================================================================================================
//
// The merchant web billing screen has listed the subscription invoices since `SAAS-001` — the
// immutable record of every settled plan payment. The admin API gained its read doors
// (`GET api/admin/subscription-invoices` and `GET api/admin/subscription-invoice?number=`) onto the
// same immutable repository the web screen reads, and these are the readers of that payload.
//
// WHAT THESE CLASSES ARE. They are READERS of a payload: no network, no state. An invoice
// intrinsically carries money, and the server quotes every figure as a two-place STRING so the
// document reads identically on every backend — these classes keep it a string and never re-parse
// it to a float, because a statement is quoted, not computed.
//
// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [SubscriptionInvoiceList.empty],
// which says `readable == false` and carries no invoices — "nothing could be read", not "no
// invoices".

/// One subscription invoice. The list door sends the summary fields; the single door adds the
/// issuer identity, the merchant snapshot and the tax treatment. The extra fields are empty on a
/// row that came from the list.
class SubscriptionInvoice {
  final String number;
  final String planName;
  final String planDuration;
  final String currencyCode;

  /// Money as the document's exact two-place string (e.g. `"90.00"`). Kept as a string on purpose.
  final String grossAmount;
  final String discountAmount;
  final String netAmount;

  final String couponCode;
  final String periodStart;
  final String periodEnd;
  final String paymentType;
  final String paymentStatus;
  final String issuedAt;

  // --- the full-invoice extras (empty on a list row) -------------------------------------------
  final int? planId;
  final String merchantName;
  final String merchantEmail;
  final String issuerName;
  final String issuerDetail;
  final String taxNote;

  const SubscriptionInvoice({
    required this.number,
    required this.planName,
    required this.planDuration,
    required this.currencyCode,
    required this.grossAmount,
    required this.discountAmount,
    required this.netAmount,
    required this.couponCode,
    required this.periodStart,
    required this.periodEnd,
    required this.paymentType,
    required this.paymentStatus,
    required this.issuedAt,
    this.planId,
    this.merchantName = '',
    this.merchantEmail = '',
    this.issuerName = '',
    this.issuerDetail = '',
    this.taxNote = '',
  });

  factory SubscriptionInvoice.fromJson(Map<String, dynamic> json) {
    return SubscriptionInvoice(
      number: json['number']?.toString() ?? '',
      planName: json['plan_name']?.toString() ?? '',
      planDuration: json['plan_duration']?.toString() ?? '',
      currencyCode: json['currency_code']?.toString() ?? '',
      grossAmount: json['gross_amount']?.toString() ?? '',
      discountAmount: json['discount_amount']?.toString() ?? '',
      netAmount: json['net_amount']?.toString() ?? '',
      couponCode: json['coupon_code']?.toString() ?? '',
      periodStart: json['period_start']?.toString() ?? '',
      periodEnd: json['period_end']?.toString() ?? '',
      paymentType: json['payment_type']?.toString() ?? '',
      paymentStatus: json['payment_status']?.toString() ?? '',
      issuedAt: json['issued_at']?.toString() ?? '',
      planId: json['plan_id'] == null ? null : _int(json['plan_id']),
      merchantName: json['merchant_name']?.toString() ?? '',
      merchantEmail: json['merchant_email']?.toString() ?? '',
      issuerName: json['issuer_name']?.toString() ?? '',
      issuerDetail: json['issuer_detail']?.toString() ?? '',
      taxNote: json['tax_note']?.toString() ?? '',
    );
  }

  /// A coupon was applied when the server sent a non-empty code.
  bool get hasCoupon => couponCode.trim().isNotEmpty;

  /// A discount was taken when it is neither empty nor a zero figure.
  bool get hasDiscount => discountAmount.isNotEmpty && double.tryParse(discountAmount) != 0;
}

/// The list payload: the issued invoices and the total.
class SubscriptionInvoiceList {
  /// Whether the payload was read. False is "nothing could be read", distinct from a real empty list.
  final bool readable;

  final List<SubscriptionInvoice> invoices;
  final int total;

  const SubscriptionInvoiceList({
    required this.readable,
    required this.invoices,
    required this.total,
  });

  /// The fail-closed value: readable is false, no invoices.
  factory SubscriptionInvoiceList.empty() {
    return const SubscriptionInvoiceList(
      readable: false,
      invoices: <SubscriptionInvoice>[],
      total: 0,
    );
  }

  /// Read the `data` envelope of a successful `GET subscription-invoices`.
  factory SubscriptionInvoiceList.fromData(Map<String, dynamic>? data) {
    if (data == null) {
      return SubscriptionInvoiceList.empty();
    }

    final rawInvoices = data['invoices'];
    final invoices = <SubscriptionInvoice>[];
    if (rawInvoices is List) {
      for (final row in rawInvoices) {
        if (row is Map) {
          invoices.add(SubscriptionInvoice.fromJson(Map<String, dynamic>.from(row)));
        }
      }
    }

    return SubscriptionInvoiceList(
      readable: true,
      invoices: invoices,
      total: _int(data['total']),
    );
  }

  /// True when the account has no issued invoices — a real, readable empty list.
  bool get isEmpty => readable && invoices.isEmpty;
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

import 'dart:convert';

import 'package:get/get.dart';

import 'order_detail_model.dart';

/// `PRD-003` / `PRD-004` / `PRICE-003` — WHAT THE SHOPPER ASKED THE STORE TO MAKE, AND WHAT IT COST.
/// =================================================================================================
///
///     PRD-003  متغيرات وخيارات وتخصيصات نصية وملفات وألوان.
///     PRD-004  حفظ خيارات التخصيص والسعر في سجل الطلب.
///
/// A Laravel lane added a `customisation` key to each `product_json` line on 2026-12-05 and taught
/// `Order::order_detail()` to carry it through that method's rebuild — so **the key has been on this
/// app's `order-detail` payload ever since and this app has never read it**. Measured before this
/// file was written: `customisation` and `customization` occurred ZERO times anywhere in `lib/`. A
/// merchant opening an engraved order on the phone saw the product name and nothing else, while the
/// web order screen showed the engraving — which is exactly the parity gap this repository's own
/// notes say a shipped key without a client reader produces.
///
/// -------------------------------------------------------------------------------------------------
///  THE SURCHARGE IS READ, NOT COMPUTED, AND THAT IS THE WHOLE RULE
/// -------------------------------------------------------------------------------------------------
///
/// Each entry may carry a `surcharge`: the per-UNIT amount recorded when the shopper answered, which
/// `App\Support\Catalogue\CustomisationSurcharge` had already added into the line's `final_price`
/// before the order was written. **So this client never adds it to anything.** It prints the figure
/// beside the answer that caused it, because a merchant looking at "+12.00" wants to know WHICH
/// choice cost that, and the line total above it already contains it.
///
/// A client that summed these and added them to `final_price` would double-charge the display on
/// every personalised order — the second-answer-to-one-question hazard the server's `J62` note
/// forbids, arriving on the read side. There is no arithmetic in this file beyond formatting.
///
/// -------------------------------------------------------------------------------------------------
///  THE SAME REFUSAL RULES AS THE SERVER'S READER, FOR THE SAME REASON
/// -------------------------------------------------------------------------------------------------
///
/// `CustomisationOrderLine::on()` answers `[]` for a line with no key, a value that does not parse,
/// and an entry that is not a `{label, value}` pair — *"an absence is never rendered as a claim"*.
/// This client refuses the same shapes, so a merchant does not see a personalisation on the phone
/// that the web screen declines to show, or the reverse.
///
/// A FILE ANSWER IS NAMED AND ITS PATH IS NOT PRINTED, which is the server's rule too: the path is
/// an internal storage key, the merchant opens the file from the web order screen's own link, and
/// nothing merchant-facing on this app has ever printed a stored path.
class OrderCustomisationLine {
  const OrderCustomisationLine._();

  /// The key both cart readers write on each basket line. `CustomisationOrderLine::KEY`.
  static const String key = 'customisation';

  /// The per-entry amount key. `CustomisationSurcharge::KEY`.
  static const String surchargeKey = 'surcharge';

  /// `CustomisationFieldType::FILE` — the one type whose answer is a path rather than a value.
  static const String fileType = 'file';

  /// The answers recorded on one line, in the order they were answered.
  ///
  /// Accepts a decoded list AND a JSON string, because `product_json` is encoded and decoded as a
  /// whole and a nested value can survive the round trip as a string. The server's own reader
  /// accepts both for the same reason.
  static List<CustomisationAnswer> on(Product? line) {
    dynamic raw = line?.customisation;

    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return const <CustomisationAnswer>[];
      }
    }

    if (raw is! List) return const <CustomisationAnswer>[];

    final List<CustomisationAnswer> answers = <CustomisationAnswer>[];

    for (final dynamic entry in raw) {
      if (entry is! Map) continue;

      final String label = _text(entry['label']);
      final String value = _text(entry['value']);
      final String path = _text(entry['file_path']);

      // A label with neither a value nor a file is a field the shopper left blank. Printing the
      // label alone would read as "they chose nothing for this" — the server's own words.
      if (label.isEmpty || (value.isEmpty && path.isEmpty)) continue;

      answers.add(CustomisationAnswer(
        label: label,
        type: _text(entry['type']),
        value: value,
        hasFile: path.isNotEmpty,
        surcharge: _amount(entry[surchargeKey]),
      ));
    }

    return answers;
  }

  /// Does this line record any personalisation at all?
  static bool has(Product? line) => on(line).isNotEmpty;

  /// What the merchant reads for one answer: `Engraving: For Dad`, or the file placeholder.
  ///
  /// The FRAME is translated and the merchant's own words are not, which is the rule
  /// `OrderBundleLine.sentenceOf` follows: a label a merchant typed must appear as they typed it.
  static String describe(CustomisationAnswer answer) {
    final String shown = answer.value.isNotEmpty
        ? answer.value
        : 'customisation_uploaded_file'.tr;

    return 'customisation_answer'.trParams(<String, String>{
      'label': answer.label,
      'value': shown,
    });
  }

  /// The per-unit amount this answer added, formatted with the merchant's currency symbol, or `''`.
  ///
  /// `''` AND NOT `'0.00'` for an answer that cost nothing, so a free choice renders no badge at all
  /// and an order placed before `PRICE-003` is byte-identical on this screen to what it was.
  static String priceOf(CustomisationAnswer answer, String currencySymbol) {
    if (!answer.isCharged) return '';

    return 'customisation_surcharge'.trParams(<String, String>{
      'amount': '${answer.surcharge.toStringAsFixed(2)} $currencySymbol',
    });
  }

  /// The per-unit total of every answer on this line, for a surface that wants one figure.
  ///
  /// INFORMATIONAL ONLY. It is NOT added to anything: the line's `final_price` already contains it.
  static double perUnitTotal(Product? line) {
    double sum = 0;

    for (final CustomisationAnswer answer in on(line)) {
      sum += answer.surcharge;
    }

    return sum;
  }

  // ---------------------------------------------------------------------------------------------

  static String _text(Object? value) =>
      value == null ? '' : value.toString().trim();

  /// A recorded amount, as a non-negative double. `0` for absent, unparseable or negative.
  ///
  /// NEGATIVE IS FLOORED HERE AND REFUSED ON THE SERVER. `CustomisationSurcharge::cleanAmount()`
  /// cannot store one, so a negative on the wire is a corrupt or hand-edited record rather than a
  /// discount; showing it as a reduction would let a tampered `product_json` print a refund that
  /// never happened.
  static double _amount(Object? value) {
    if (value == null || value is bool) return 0;

    final double? parsed = value is num
        ? value.toDouble()
        : double.tryParse(value.toString().trim());

    return (parsed == null || parsed <= 0) ? 0 : parsed;
  }
}

/// One recorded answer on one order line. `CustomisationOrderLine::on()`'s entry shape.
class CustomisationAnswer {
  const CustomisationAnswer({
    required this.label,
    required this.type,
    required this.value,
    required this.hasFile,
    required this.surcharge,
  });

  /// What the field was called WHEN IT WAS ANSWERED — `label_snapshot`, not today's wording.
  final String label;

  /// `text`, `textarea`, `select`, `colour` or `file`, as snapshotted.
  final String type;

  /// The answer itself. Empty for a file answer.
  final String value;

  /// Whether a file was uploaded. The PATH is deliberately not carried into this object.
  final bool hasFile;

  /// The per-UNIT amount this answer added to the line, already inside its `final_price`.
  final double surcharge;

  bool get isCharged => surcharge > 0;

  bool get isFile => type == OrderCustomisationLine.fileType || (value.isEmpty && hasFile);
}

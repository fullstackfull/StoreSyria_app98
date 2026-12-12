import 'dart:convert';

import 'package:get/get.dart';

import 'order_detail_model.dart';

/// `J62` / `PRD-005` clause (ii) — WHAT AN ORDER LINE WAS BOUGHT AS.
/// =================================================================================================
///
/// A Laravel lane added a `bundle` key to each `product_json` line and fixed `Order::order_detail()`
/// so the key survives that method's rebuild — both of its branches replace the line with a fixed
/// list of keys, so every key the list does not name was being dropped and both web order screens
/// printed nothing for every bundle ever bought. The key is set ONLY when the line has one, so an
/// order written before the feature comes out of that method byte-identical, this app's payload
/// included. That is what makes this a graceful seam and not a version check: a line with no
/// `bundle` key renders exactly as it always has.
///
/// -------------------------------------------------------------------------------------------------
///  WHY THE CLIENT RE-DERIVES INSTEAD OF READING A SENTENCE
/// -------------------------------------------------------------------------------------------------
///
/// The server has `BundleOrderLine::sentence()` and deliberately does not put it on the wire. What
/// arrives is the stored DOCUMENT — `{parent, group, kind, selection}` — which is what the checkout
/// wrote. The member names and quantities are not in it: they come from the order's own sibling
/// lines, because the quantities that matter are the ones that were BOUGHT and a shopper can change
/// a line's quantity with the ordinary stepper after adding the bundle. So this app does what both
/// web views do — join the document to the order's other lines — by the same rules.
///
/// Asking for the rendered sentence instead would need a new response key AND would arrive in the
/// application default language rather than the merchant's: the admin API never runs `SetLocate`,
/// which is the defect `F154` records for `order_status_text`. A document is language-free.
///
/// -------------------------------------------------------------------------------------------------
///  THE REFUSAL RULES ARE THE SERVER'S, NOT THIS CLIENT'S
/// -------------------------------------------------------------------------------------------------
///
/// `CartBundleSelection::decode()` answers `[]` — not an error — unless `parent` is a positive
/// integer, `selection` is a non-empty map of positive id to positive quantity, `kind` is `fixed` or
/// `flexible`, and `group` is exactly 16 hexadecimal characters. This client refuses the same
/// shapes. A client that accepted a document the server rejects would show a bundle on one surface
/// and not on the other, which is the drift the shared reader exists to prevent.
class OrderBundleLine {
  const OrderBundleLine._();

  /// The key both cart readers write on each basket line, and therefore on each order line.
  /// `BundleOrderLine::KEY`.
  static const String key = 'bundle';

  /// `CartBundleSelection::GROUP_LENGTH`.
  static const int groupLength = 16;

  /// `ProductBundle::FIXED` and `::FLEXIBLE`, the only two kinds `decode()` admits.
  static const String fixed = 'fixed';
  static const String flexible = 'flexible';

  /// The validated document on one line, or `null`.
  ///
  /// Accepts a decoded map AND a JSON string, because the stored value is an array on an order line
  /// and a JSON string on a `carts` row — `product_json` is encoded and decoded as a whole. The
  /// server's own reader accepts both for the same reason.
  static BundleDocument? documentOn(Product? line) {
    dynamic raw = line?.bundle;

    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } catch (_) {
        return null;
      }
    }

    if (raw is! Map) return null;

    final int? parent = _identifier(raw['parent']);
    final Object? group = raw['group'];
    final Object? kind = raw['kind'];
    final Map<int, int> selection =
        raw['selection'] is Map ? _selectionMap(raw['selection'] as Map) : <int, int>{};

    if (parent == null ||
        selection.isEmpty ||
        !_isKind(kind) ||
        !_isGroup(group)) {
      return null;
    }

    return BundleDocument(
      parent: parent,
      group: group! as String,
      kind: kind! as String,
      selection: selection,
    );
  }

  /// The group token on a line, or `''` — the question most callers have.
  static String groupOn(Product? line) => documentOn(line)?.group ?? '';

  /// WHAT WAS BOUGHT: the document joined to the order's own lines, or `null` for a line that is
  /// not part of a bundle.
  ///
  /// The members are walked in the SELECTION's order — it is the statement of what the bundle is —
  /// and anything bought in the group that the selection does not name is appended rather than
  /// dropped, because dropping it would under-report what the customer received.
  static DescribedBundle? describe(Product? line, Iterable<Product> allLines) {
    final BundleDocument? document = documentOn(line);
    if (document == null) return null;

    final Map<int, int> bought = <int, int>{};
    final Map<int, String> names = <int, String>{};

    for (final Product sibling in allLines) {
      if (groupOn(sibling) != document.group) continue;

      final int? productId = _identifier(sibling.productId);
      if (productId == null) continue;

      final int? quantity = _identifier(sibling.qty);
      if (quantity == null) continue;

      bought[productId] = (bought[productId] ?? 0) + quantity;

      final String name = (sibling.name ?? '').trim();
      if (name.isNotEmpty) names[productId] = name;
    }

    final List<BundleMember> members = <BundleMember>[];

    for (final int productId in document.selection.keys) {
      final int? quantity = bought.remove(productId);
      if (quantity == null) continue;

      members.add(BundleMember(
        productId: productId,
        quantity: quantity,
        name: names[productId] ?? '',
      ));
    }

    for (final MapEntry<int, int> entry in bought.entries) {
      members.add(BundleMember(
        productId: entry.key,
        quantity: entry.value,
        name: names[entry.key] ?? '',
      ));
    }

    return DescribedBundle(
      kind: document.kind,
      parent: document.parent,
      group: document.group,
      members: members,
    );
  }

  /// One sentence naming the members and quantities, or `''`.
  ///
  /// A member with no recorded name is written as `item #<id>` rather than omitted — the server's
  /// own rule, and the reason is the same as for the unnamed member in [describe]: a silently
  /// shorter list under-reports what was bought.
  static String sentenceFor(Product? line, Iterable<Product> allLines) {
    final DescribedBundle? described = describe(line, allLines);

    return described == null ? '' : sentenceOf(described);
  }

  /// The same sentence for a bundle that has ALREADY been described.
  ///
  /// THE ONLY IMPLEMENTATION; [sentenceFor] describes and then calls this. A screen that holds the
  /// description already — the order detail builds one per row — must not re-derive it per frame,
  /// because `describe` walks every line of the order for every line of the order. The first draft
  /// of that screen copied these five lines into a private widget helper instead, which is the
  /// second-copy hazard this repository records eleven instances of: two copies of one copy rule,
  /// certain to drift the first time a separator or a frame changes.
  static String sentenceOf(DescribedBundle described) {
    if (described.members.isEmpty) return '';

    final List<String> parts = <String>[
      for (final BundleMember member in described.members)
        'bundle_member_count_name'.trParams(<String, String>{
          'count': member.quantity.toString(),
          'name': member.name.isNotEmpty
              ? member.name
              : 'bundle_member_unnamed'
                  .trParams(<String, String>{'id': member.productId.toString()}),
        }),
    ];

    // `join(', ')` and NOT a localised list join -- the server's own note: Arabic places the
    // separators through the bidirectional algorithm rather than through the string, and an Arabic
    // comma would need a translation key per list length. The sentence FRAME is translated, which
    // is the part that carries the meaning.
    return 'bundle_part_of'.trParams(<String, String>{'items': parts.join(', ')});
  }

  /// The short badge beside the sentence. `BundleOrderLine::label()`.
  static String labelFor(String kind) =>
      kind == flexible ? 'bundle_label_choice'.tr : 'bundle_label'.tr;

  // ---------------------------------------------------------------------------------------------

  static bool _isKind(Object? kind) => kind == fixed || kind == flexible;

  /// Exactly 16 hexadecimal characters — `CartBundleSelection::isGroup()`.
  static bool _isGroup(Object? group) =>
      group is String &&
      group.length == groupLength &&
      RegExp(r'^[0-9a-fA-F]+$').hasMatch(group);

  /// `CartBundleSelection::identifier()`: a positive integer, and a bool is never one.
  ///
  /// `int.tryParse` over the string form rather than a cast, because every one of these values
  /// reaches this client as a string on some path — `Product.productId` and `.qty` are both
  /// `String?` after `fromJson`, and a JSON number arrives as `num`.
  static int? _identifier(Object? value) {
    if (value == null || value is bool) return null;

    final int? parsed =
        value is num ? value.toInt() : int.tryParse(value.toString().trim());

    return (parsed == null || parsed < 1) ? null : parsed;
  }

  /// `product id => quantity`, strictly, with repeats SUMMED and the keys sorted.
  ///
  /// Summed rather than overwritten because `ProductBundle::refusalForSelection()` sums them too: a
  /// document that recorded two where the validator counted three would describe a basket that is
  /// not the one that was checked. Sorted because `selectionMap()` `ksort`s, and the selection's
  /// order is what decides the order the members are read in.
  static Map<int, int> _selectionMap(Map<dynamic, dynamic> selection) {
    final Map<int, int> out = <int, int>{};

    selection.forEach((dynamic id, dynamic quantity) {
      final int? productId = _identifier(id);
      final int? want = _identifier(quantity);
      if (productId == null || want == null) return;

      out[productId] = (out[productId] ?? 0) + want;
    });

    final List<int> keys = out.keys.toList()..sort();

    return <int, int>{for (final int k in keys) k: out[k]!};
  }
}

/// The stored document, validated. `CartBundleSelection::decode()`'s return shape.
class BundleDocument {
  const BundleDocument({
    required this.parent,
    required this.group,
    required this.kind,
    required this.selection,
  });

  final int parent;
  final String group;
  final String kind;

  /// `product id => chosen quantity`, sorted by id.
  final Map<int, int> selection;
}

/// The document joined to the order's own lines. `BundleOrderLine::describe()`'s return shape.
class DescribedBundle {
  const DescribedBundle({
    required this.kind,
    required this.parent,
    required this.group,
    required this.members,
  });

  final String kind;
  final int parent;
  final String group;
  final List<BundleMember> members;
}

/// One member of a bundle, as it was BOUGHT.
class BundleMember {
  const BundleMember({
    required this.productId,
    required this.quantity,
    required this.name,
  });

  final int productId;
  final int quantity;

  /// `''` when the order line recorded no name; rendered as `item #<id>`.
  final String name;
}

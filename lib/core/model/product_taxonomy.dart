/// `N-C2` -- THE BRAND AND LABEL A PRODUCT CARRIES, AND THE THREE-STATE FIELD THAT WRITES IT.
/// =================================================================================================
///
/// `products.brand_id` and `products.label_id` have existed since 2024 and the web panel writes
/// both. The API's two product writers accept them as of `LANE N ITEM 3`, two list doors publish
/// the choosable rows (`GET productbrandlist`, `GET productlabellist`), and this app had no way to
/// read either list -- so a merchant could create, rename, delete and toggle a brand in the app and
/// never put one on a product. This file is the client half's vocabulary.
///
/// -------------------------------------------------------------------------------------------------
/// WHY A SELECTION IS NOT AN `int?`
/// -------------------------------------------------------------------------------------------------
///
/// The server's rule, from `ProductTaxonomyOwnership::wasPosted()` and measured on its own update
/// handler rather than taken from a description:
///
///     absent                       -> KEEP whatever is stored. The column is not touched.
///     present and empty            -> CLEAR it.
///     present and owned            -> store it.
///     present and foreign/unparsed -> REFUSE the whole save; nothing is written, no file stored.
///
/// So "leave this alone" and "remove the brand" are DIFFERENT REQUESTS, and an `int?` cannot hold
/// both: `null` would have to mean one of them. A naive dropdown bound to `int?` therefore gets one
/// of the two wrong, and which one it gets wrong decides whether a merchant cannot clear a brand or
/// cannot save a price without losing one. The web form has already shipped the first of those --
/// `ProductController::update()` guarded its write with `if ($request->brand_id)`, so choosing
/// *Select Brand* to remove a brand was silently dropped and the merchant was told the product
/// saved. [ProductTaxonomySelection] makes both expressible and neither the default.
///
/// -------------------------------------------------------------------------------------------------
/// AND THE DEFAULT ON AN EDIT IS `untouched`, NEVER THE STORED ID
/// -------------------------------------------------------------------------------------------------
///
/// Seeding the field with the product's own `brand_id` would look equivalent -- post 7, the server
/// stores 7 -- and is not. The server VOUCHES a posted id against the tenant's store set, so a row
/// that already holds a brand id this tenant does not own (the web twin assigns `$request->brand_id`
/// with no ownership filter at all, which is the pre-existing defect the API door was written to
/// avoid reproducing) would be refused on every save. The product would become uneditable in this
/// app, on a field the merchant never touched, and the refusal would name a brand they cannot see.
/// Omitting the key leaves that row exactly as it is and keeps every other edit possible.
library;

import 'package:store_go_app/network/result.dart';

/// One choosable row from `productbrandlist` or `productlabellist`.
///
/// THE TWO DOORS ANSWER DIFFERENT ROWS AND THIS MODEL READS THE INTERSECTION. A brand row carries
/// `logo` and `is_popular`; a label row has neither column -- checked against `product_labels` by
/// the lane that wrote the doors, not inferred from the brand row -- so rendering a logo slot for a
/// label would be a placeholder for a column that does not exist. `logo`, `is_popular` and `slug`
/// are therefore DELIBERATELY UNREAD: the picker shows a name and whether the row is still active,
/// which is all a dropdown needs, and `test/contract/client-endpoints.json` publishes only the keys
/// this app really depends on so the server side is not pinned by a key nothing renders.
class ProductTaxonomyTerm {
  const ProductTaxonomyTerm({
    required this.id,
    required this.name,
    required this.isActive,
  });

  /// The sentinel the picker offers as its "no brand" / "no label" row.
  ///
  /// `id` 0 cannot collide with a real row: `product_brands.id` and `product_labels.id` are
  /// auto-increment primary keys, and the server's own parse refuses `$id <= 0` before it looks
  /// anything up, so even a posted 0 could never resolve to a term. It is never posted -- choosing
  /// it produces [ProductTaxonomySelection.cleared], whose posted value is the empty string.
  static const ProductTaxonomyTerm none =
      ProductTaxonomyTerm(id: 0, name: '', isActive: true);

  final int id;
  final String name;

  /// `status` -- whether the merchant still has this row enabled on the storefront.
  ///
  /// A DISABLED ROW IS LISTED RATHER THAN HIDDEN, which is the door's own decision and matters
  /// here: a product whose brand has since been disabled must still show that brand in the picker,
  /// or an edit to its price would silently offer "no brand" as the current state. The picker marks
  /// it instead of dropping it.
  final bool isActive;

  /// One row, or null when it could not be a choice.
  ///
  /// THE SAFE SET IS ENUMERATED: a usable row is one with a POSITIVE INTEGER id and a non-blank
  /// name. Everything else -- a null id, an id of 0, a blank name, a scalar where an object was
  /// expected -- is dropped, because a dropdown item with no label and an id the server will refuse
  /// is worse than a row the merchant never sees: they would choose it, lose the whole save to
  /// `Brand not found.`, and have nothing to correct.
  ///
  /// `status` IS PARSED TOLERANTLY FOR BOTH SPELLINGS and `product_brands.status` carries NO
  /// Eloquent cast, so what arrives depends on the driver rather than on the application: PDO with
  /// emulated prepares answers the `tinyInteger` as the string `"1"` and without them as the number
  /// `1`. Reading one spelling would have made every brand read as disabled on half the possible
  /// server configurations. Absent is ACTIVE, because the column defaults to 1 and a missing key
  /// must not mark a working brand as unavailable.
  static ProductTaxonomyTerm? fromJson(dynamic row) {
    if (row is! Map) return null;

    final int? id = _asPositiveInt(row['id']);
    if (id == null) return null;

    final String name = (row['name'] ?? '').toString().trim();
    if (name.isEmpty) return null;

    return ProductTaxonomyTerm(id: id, name: name, isActive: _asActive(row['status']));
  }

  /// Every usable row of a list-door body, in the order the server sent them.
  ///
  /// THE ORDER IS THE SERVER'S (`orderBy('name')`) AND IS NOT RE-SORTED HERE. Two sorts of the same
  /// set is a disagreement waiting to happen: Dart's `compareTo` is UTF-16 code-unit order, which
  /// puts every Arabic name after every Latin one and does not match MySQL's collation, so a
  /// merchant with a bilingual catalogue would see a different order in the app than on the web for
  /// no reason either screen could explain.
  ///
  /// AN EMPTY LIST IS NOT A FAILURE. The door answers `{status: 1, data: []}` for a merchant who
  /// has created no brands yet -- deliberately, rather than `error()`, which is HTTP 200 with
  /// `{status: 0}` and would have arrived here as a refusal. [jsonList] also absorbs the shape
  /// Laravel produces for an empty Eloquent collection, so `data: {}` and `data: []` both read as
  /// no rows rather than throwing.
  static List<ProductTaxonomyTerm> listFrom(dynamic body) {
    final List<dynamic> rows = jsonList(body is Map ? body['data'] : body);

    return rows
        .map(ProductTaxonomyTerm.fromJson)
        .whereType<ProductTaxonomyTerm>()
        .toList(growable: false);
  }

  static int? _asPositiveInt(dynamic value) {
    if (value is int) return value > 0 ? value : null;
    if (value is num) return value > 0 ? value.toInt() : null;

    final int? parsed = int.tryParse((value ?? '').toString().trim());

    return (parsed != null && parsed > 0) ? parsed : null;
  }

  static bool _asActive(dynamic value) {
    if (value == null) return true;
    if (value is bool) return value;
    if (value is num) return value != 0;

    switch (value.toString().trim().toLowerCase()) {
      case '0':
      case 'false':
      case 'inactive':
      case 'disable':
      case 'disabled':
        return false;
      default:
        return true;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ProductTaxonomyTerm &&
      other.id == id &&
      other.name == name &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(id, name, isActive);
}

/// What the merchant did to a taxonomy field on this form -- NOTHING, CLEARED IT, or CHOSE a row.
enum ProductTaxonomyIntent { untouched, cleared, chosen }

/// A brand or label field's state, and the one place its posted value is spelled.
class ProductTaxonomySelection {
  const ProductTaxonomySelection._(this.intent, this.termId);

  /// The merchant has not touched this field. The key is NOT POSTED and the stored value stands.
  const ProductTaxonomySelection.untouched()
      : this._(ProductTaxonomyIntent.untouched, null);

  /// The merchant chose the "no brand" row. The key is posted EMPTY and the server clears it.
  const ProductTaxonomySelection.cleared()
      : this._(ProductTaxonomyIntent.cleared, null);

  /// The merchant chose a row. The key is posted with its id.
  const ProductTaxonomySelection.term(int id)
      : this._(ProductTaxonomyIntent.chosen, id);

  final ProductTaxonomyIntent intent;
  final int? termId;

  /// What to send, or null to send NOTHING.
  ///
  /// `null` and `''` are the two answers a `Map<String, String>` cannot both hold for one key,
  /// which is why this returns a nullable String and the caller omits rather than assigns.
  String? get postedValue {
    switch (intent) {
      case ProductTaxonomyIntent.untouched:
        return null;
      case ProductTaxonomyIntent.cleared:
        return '';
      case ProductTaxonomyIntent.chosen:
        return termId == null ? null : '$termId';
    }
  }

  /// Write this field into a multipart field map under [key], or leave the key out entirely.
  ///
  /// ONE CALLER, ONE RULE. `AddProductController.addProductData` assembles every other column with
  /// `fields['x'] = value` unconditionally, which is the shape that would blank a brand; the whole
  /// point of this method is that the omission decision is not retyped at the call site.
  void writeTo(Map<String, String> fields, String key) {
    final String? value = postedValue;

    if (value == null) {
      fields.remove(key);

      return;
    }

    fields[key] = value;
  }

  /// The row a picker should show as selected, given what is stored on the product.
  ///
  /// `null` MEANS "SHOW THE HINT, SELECT NOTHING", and it is a real state rather than a fallback:
  /// an untouched field whose stored id is not in the list (the brand was deleted, or belongs to a
  /// store this list does not cover, or the list itself was refused) must not render as
  /// [ProductTaxonomyTerm.none]. "No brand" is a claim about the product; the honest answer here is
  /// that this app does not know, and saving leaves the column alone either way.
  ///
  /// It is also why `DropdownButtonFormField` can be fed this directly: it asserts that its value
  /// matches at most one item, and a stored id with no matching row would otherwise crash the form.
  static ProductTaxonomyTerm? displayTerm({
    required ProductTaxonomySelection selection,
    required int? storedId,
    required List<ProductTaxonomyTerm> terms,
  }) {
    switch (selection.intent) {
      case ProductTaxonomyIntent.cleared:
        return ProductTaxonomyTerm.none;
      case ProductTaxonomyIntent.chosen:
        return _find(terms, selection.termId);
      case ProductTaxonomyIntent.untouched:
        if (storedId == null || storedId <= 0) return ProductTaxonomyTerm.none;

        return _find(terms, storedId);
    }
  }

  /// The selection a picker's `onChanged` produces for [term].
  static ProductTaxonomySelection fromPicked(ProductTaxonomyTerm? term) {
    if (term == null || term.id <= 0) return const ProductTaxonomySelection.cleared();

    return ProductTaxonomySelection.term(term.id);
  }

  static ProductTaxonomyTerm? _find(List<ProductTaxonomyTerm> terms, int? id) {
    if (id == null) return null;

    for (final ProductTaxonomyTerm term in terms) {
      if (term.id == id) return term;
    }

    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ProductTaxonomySelection && other.intent == intent && other.termId == termId;

  @override
  int get hashCode => Object.hash(intent, termId);
}

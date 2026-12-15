/// `INV-003` — COUNTING THE SHELF, ON A PHONE.
/// ===========================================================================
///
/// `INV-003` is «حركات مخزنية وجرد وتحويلات وتسويات» — *stock movements,
/// stocktakes, transfers and adjustments*. The web panel has shipped the
/// stocktake screen since 2026-12-06 and `api/admin` declared no stocktake door
/// at all, so a merchant who counted a shelf could record it only by walking
/// back to a desktop browser — while the figure they were reconciling is the one
/// every screen of this app shows them.
///
/// **THESE CLASSES CARRY THE SERVER'S OWN FIGURES THROUGH UNCHANGED, AND THAT IS
/// LOAD-BEARING RATHER THAN TIDY.** Nothing here computes a number. Every figure
/// comes from `InventoryFigures::forLine()`, the one engine the browser's stock
/// screens and this app's reserved-stock screen already read, so the three
/// surfaces cannot come to disagree about what a line holds. A sum computed here
/// would be a second opinion about stock, and stock has exactly one.
///
/// **`recorded` IS THE FIGURE THE COUNT DOOR WANTS BACK AS `shown`.** That round
/// trip is the whole of the optimistic predicate: the server writes only while
/// the column still holds the figure the merchant was looking at, so a count
/// typed against a figure a sale has since moved is refused and handed the new
/// one rather than overwriting the sale. A client that sent its own idea of the
/// current figure would defeat that, which is why [StocktakeLine.recorded] is
/// read from the server and never recomputed.
library;

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse('${value ?? ''}') ?? 0;
}

bool _bool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;

  final String text = '${value ?? ''}'.toLowerCase();

  return text == 'true' || text == '1';
}

String _text(dynamic value) => value == null ? '' : '$value';

String? _textOrNull(dynamic value) {
  if (value == null) return null;

  final String text = '$value'.trim();

  return text.isEmpty ? null : text;
}

List<Map<String, dynamic>> _rows(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];

  return value
      .whereType<Map>()
      .map((row) => row.map((key, v) => MapEntry('$key', v)))
      .toList();
}

List<String> _strings(dynamic value) {
  if (value is! List) return const <String>[];

  return value.map((row) => '$row').where((row) => row.isNotEmpty).toList();
}

/// ONE LINE'S FIGURES — the shared serialiser `StockHoldPayload::line()` emits,
/// which the reserved-stock screen parses too.
///
/// The two agreement flags are published by the server rather than swallowed: a
/// `false` means the figure's two readers disagree, and the honest thing is for
/// the app to be able to say so. Their default is `false` and not `true`,
/// because *"we did not verify"* is not *"they agree"*.
class StocktakeLine {
  const StocktakeLine({
    required this.lineKey,
    required this.productId,
    required this.variantId,
    required this.name,
    required this.recorded,
    required this.available,
    required this.held,
    required this.overCommitted,
    required this.reserved,
    required this.onHand,
    required this.undeterminedOrders,
    required this.tracked,
    required this.exists,
    required this.reservedAgrees,
    required this.heldAgrees,
    required this.overCommittedSentence,
  });

  final String lineKey;
  final int productId;

  /// `0` means the product itself, which is every simple product.
  final int variantId;
  final String name;

  /// WHAT THE COLUMN HOLDS. This is the figure a count is typed against and the
  /// one that travels back as `shown`.
  final int recorded;

  /// What may still be sold: `max(0, recorded - held)`. DIFFERENT FROM
  /// [recorded], and the difference is the whole reason both are published.
  final int available;
  final int held;
  final int overCommitted;
  final int reserved;
  final int onHand;
  final int undeterminedOrders;
  final bool tracked;
  final bool exists;
  final bool reservedAgrees;
  final bool heldAgrees;

  /// The sentence the clamp cannot say, in the merchant's own language and in
  /// the SAME words the web screen uses. Null when nothing is over-committed —
  /// an empty string would make a view print an empty banner.
  final String? overCommittedSentence;

  static const StocktakeLine empty = StocktakeLine(
    lineKey: '',
    productId: 0,
    variantId: 0,
    name: '',
    recorded: 0,
    available: 0,
    held: 0,
    overCommitted: 0,
    reserved: 0,
    onHand: 0,
    undeterminedOrders: 0,
    tracked: false,
    exists: false,
    reservedAgrees: false,
    heldAgrees: false,
    overCommittedSentence: null,
  );

  factory StocktakeLine.fromJson(Map<String, dynamic> json) => StocktakeLine(
    lineKey: _text(json['line_key']),
    productId: _int(json['product_id']),
    variantId: _int(json['variant_id']),
    name: _text(json['name']),
    recorded: _int(json['recorded']),
    available: _int(json['available']),
    held: _int(json['held']),
    overCommitted: _int(json['over_committed']),
    reserved: _int(json['reserved']),
    onHand: _int(json['on_hand']),
    undeterminedOrders: _int(json['undetermined_orders']),
    tracked: _bool(json['tracked']),
    exists: _bool(json['exists']),
    reservedAgrees: _bool(json['reserved_agrees']),
    heldAgrees: _bool(json['held_agrees']),
    overCommittedSentence: _textOrNull(json['over_committed_sentence']),
  );
}

/// One variant of a matrix product, with its own figures.
///
/// A matrix product sells from `product_variants.stock`, so a screen that could
/// count only the parent would be unable to correct the figure the merchant
/// actually sells from.
class StocktakeVariant {
  const StocktakeVariant({
    required this.variantId,
    required this.label,
    required this.line,
  });

  final int variantId;
  final String label;
  final StocktakeLine line;

  factory StocktakeVariant.fromJson(Map<String, dynamic> json) =>
      StocktakeVariant(
        variantId: _int(json['variant_id']),
        label: _text(json['label']),
        line: StocktakeLine.fromJson(
          json['line'] is Map
              ? (json['line'] as Map).map((k, v) => MapEntry('$k', v))
              : const <String, dynamic>{},
        ),
      );
}

/// One product of the catalogue, with its own figures and its variants'.
class StocktakeProduct {
  const StocktakeProduct({
    required this.productId,
    required this.name,
    required this.variantProduct,
    required this.line,
    required this.variants,
  });

  final int productId;
  final String name;

  /// Whether the product sells from its variants rather than from its own
  /// column. When true the parent's figure is NOT what a shopper buys against,
  /// and the screen says so rather than showing a figure that means nothing.
  final bool variantProduct;
  final StocktakeLine line;
  final List<StocktakeVariant> variants;

  factory StocktakeProduct.fromJson(Map<String, dynamic> json) =>
      StocktakeProduct(
        productId: _int(json['product_id']),
        name: _text(json['name']),
        variantProduct: _bool(json['variant_product']),
        line: StocktakeLine.fromJson(
          json['line'] is Map
              ? (json['line'] as Map).map((k, v) => MapEntry('$k', v))
              : const <String, dynamic>{},
        ),
        variants: _rows(
          json['variants'],
        ).map(StocktakeVariant.fromJson).toList(),
      );
}

/// One page of `GET api/admin/stocktake`.
class StocktakePage {
  const StocktakePage({
    required this.storeId,
    required this.mayWrite,
    required this.adjustmentReasons,
    required this.recordInstalled,
    required this.products,
    required this.page,
    required this.perPage,
    required this.total,
    required this.lastPage,
  });

  final int storeId;

  /// **WHETHER TO OFFER THE FORMS AT ALL, ANSWERED BY THE SERVER.**
  ///
  /// The read door asks `Manage Products` and both writes ask `Edit Products`,
  /// so a merchant's employee who may LOOK at the figures is not thereby
  /// allowed to MOVE them. This flag is answered by the same three gate limbs
  /// the write handlers use — which is why the app must not re-derive it from
  /// its own permission list: that list is a cache of role names and does not
  /// know about the platform operator or a tenant owner holding no role, both
  /// of whom the server admits.
  final bool mayWrite;

  /// The reasons the adjust door will accept, in the server's own order, so the
  /// picker cannot offer one the write will refuse.
  final List<String> adjustmentReasons;

  /// Whether `stock_corrections` exists on this installation. False is a
  /// legitimate answer on a healthy server whose migration has not been run,
  /// and it means the history link will show nothing — not that the write
  /// failed.
  final bool recordInstalled;

  final List<StocktakeProduct> products;
  final int page;
  final int perPage;
  final int total;
  final int lastPage;

  static const StocktakePage empty = StocktakePage(
    storeId: 0,
    mayWrite: false,
    adjustmentReasons: <String>[],
    recordInstalled: false,
    products: <StocktakeProduct>[],
    page: 1,
    perPage: 20,
    total: 0,
    lastPage: 1,
  );

  bool get hasMore => page < lastPage;

  /// The next page appended to this one.
  ///
  /// The INCOMING page's own flags win, which is the deliberate half: a server
  /// that has since had its history migration run, or a principal whose
  /// permission has been revoked between two pages, is described by the later
  /// answer and not by the first one the screen happened to receive.
  StocktakePage followedBy(StocktakePage next) => StocktakePage(
    storeId: next.storeId,
    mayWrite: next.mayWrite,
    adjustmentReasons: next.adjustmentReasons,
    recordInstalled: next.recordInstalled,
    products: <StocktakeProduct>[...products, ...next.products],
    page: next.page,
    perPage: next.perPage,
    total: next.total,
    lastPage: next.lastPage,
  );

  /// The page with one line replaced by what a write just answered.
  ///
  /// **REPAINTED FROM THE WRITE'S OWN ANSWER RATHER THAN BY REFETCHING**, which
  /// is the warehouse screen's arrangement and for its reason: the server sends
  /// the post-write figures precisely so the app need not ask again, and asking
  /// would spend a request and could answer a page that has since moved.
  ///
  /// A write whose line is not on this page changes nothing, which is the right
  /// answer rather than an oversight: a merchant who paged on while a write was
  /// in flight must not have a row inserted into a page it does not belong to.
  StocktakePage withWrite(StocktakeWriteResult result) {
    if (result.productId <= 0) return this;

    return StocktakePage(
      storeId: storeId,
      mayWrite: mayWrite,
      adjustmentReasons: adjustmentReasons,
      recordInstalled: recordInstalled,
      products: products.map((product) {
        if (product.productId != result.productId) return product;

        if (result.variantId > 0) {
          return StocktakeProduct(
            productId: product.productId,
            name: product.name,
            variantProduct: product.variantProduct,
            line: product.line,
            variants: product.variants
                .map(
                  (variant) => variant.variantId == result.variantId
                      ? StocktakeVariant(
                          variantId: variant.variantId,
                          label: variant.label,
                          line: result.line,
                        )
                      : variant,
                )
                .toList(),
          );
        }

        return StocktakeProduct(
          productId: product.productId,
          name: product.name,
          variantProduct: product.variantProduct,
          line: result.line,
          variants: product.variants,
        );
      }).toList(),
      page: page,
      perPage: perPage,
      total: total,
      lastPage: lastPage,
    );
  }

  factory StocktakePage.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = json['data'] is Map
        ? (json['data'] as Map).map((key, value) => MapEntry('$key', value))
        : const <String, dynamic>{};

    final int page = _int(data['page']);
    final int lastPage = _int(data['last_page']);

    return StocktakePage(
      storeId: _int(data['store_id']),
      mayWrite: _bool(data['may_write']),
      adjustmentReasons: _strings(data['adjustment_reasons']),
      recordInstalled: _bool(data['record_installed']),
      products: _rows(data['products']).map(StocktakeProduct.fromJson).toList(),
      /* A SERVER THAT SENDS NO PAGE IS PAGE ONE AND NOT PAGE ZERO: `hasMore`
         compares the two, and a zero would make a one-page answer look as
         though a second page were waiting. */
      page: page < 1 ? 1 : page,
      perPage: _int(data['per_page']),
      total: _int(data['total']),
      lastPage: lastPage < 1 ? 1 : lastPage,
    );
  }
}

/// What a count or an adjustment answered.
///
/// **`outcome` TRAVELS ON A SUCCESS TOO, AND TWO OF THE THREE SUCCESSES WROTE
/// NOTHING.** `counted` and `adjusted` moved the column; `unchanged` is a count
/// that agreed with the record. A screen branching on `status` alone would tell
/// a merchant their figure had been updated when it had not needed to be —
/// true-sounding, and the opposite of what the screen should say.
class StocktakeWriteResult {
  const StocktakeWriteResult({
    required this.storeId,
    required this.outcome,
    required this.message,
    required this.productId,
    required this.variantId,
    required this.line,
  });

  /// A count that agreed with the record. A success that wrote nothing.
  static const String unchanged = 'unchanged';

  /// The figure moved between the read and the submission. NOT a success: the
  /// merchant's next action is to count again against [line].
  static const String figureMoved = 'figure_moved';

  final int storeId;
  final String outcome;

  /// The server's own sentence, already in the merchant's language. Printed
  /// rather than replaced: the browser prints the same words for the same
  /// outcome, and a second spelling here would mean a merchant reading one of
  /// two different sentences depending on which surface they used.
  final String message;

  final int productId;
  final int variantId;
  final StocktakeLine line;

  static const StocktakeWriteResult empty = StocktakeWriteResult(
    storeId: 0,
    outcome: '',
    message: '',
    productId: 0,
    variantId: 0,
    line: StocktakeLine.empty,
  );

  factory StocktakeWriteResult.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> data = json['data'] is Map
        ? (json['data'] as Map).map((key, value) => MapEntry('$key', value))
        : const <String, dynamic>{};

    return StocktakeWriteResult(
      storeId: _int(data['store_id']),
      outcome: _text(data['outcome']),
      message: _text(data['message']),
      productId: _int(data['product_id']),
      variantId: _int(data['variant_id']),
      line: StocktakeLine.fromJson(
        data['line'] is Map
            ? (data['line'] as Map).map((k, v) => MapEntry('$k', v))
            : const <String, dynamic>{},
      ),
    );
  }
}

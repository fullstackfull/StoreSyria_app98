/// `INV-002` — RESERVED STOCK, AS `api/admin/stock-holds` HANDS IT OVER.
///
/// WHY THIS FILE EXISTS. The server published three admin doors for reserved stock —
/// `GET stock-holds`, `POST stock-holds`, `POST stock-holds/{hold}/release` — and its own route
/// comment records that *"no installed copy of the app calls it yet"*. The merchant's browser has
/// had the whole screen since `INV-002` (`routes/web.php`'s `stock-hold` block); a merchant holding
/// only a phone could not see what was reserved, could not reserve anything, and could not release
/// a reservation that was freezing stock they wanted to sell.
///
/// -----------------------------------------------------------------------------------------------
/// `available` CLAMPS AT ZERO, SO `over_committed` IS NOT OPTIONAL
/// -----------------------------------------------------------------------------------------------
///
/// The server's `StockHoldPayload` states it: `availableUnits()` answers `max(0, recorded - held)`,
/// so *"nothing is free"* and *"nothing is promised"* are the SAME number. The app prints
/// `product_stock` elsewhere, so a merchant comparing a smaller figure here against the bigger one
/// there needs [StockHoldLine.overCommitted] and [StockHoldLine.overCommittedSentence] to explain
/// the difference — which is why every line carries all nine figures and the sentence travels with
/// them rather than being composed here.
///
/// -----------------------------------------------------------------------------------------------
/// THE TWO AGREEMENT BOOLEANS DEFAULT TO **FALSE**, AND THAT MIRRORS A MEASURED SERVER DECISION
/// -----------------------------------------------------------------------------------------------
///
/// `reserved_agrees` and `held_agrees` say that a figure's two readers agree. The server's payload
/// defaulted them to `true` until a mutation that published `true` having checked nothing SURVIVED
/// its roster; it now defaults to `false`, with the reason written out: *"We did not verify" is not
/// "they agree"*. A client that defaulted the other way would restore exactly that lie on the
/// phone, so an absent or non-boolean value is read here as `false`.
///
/// -----------------------------------------------------------------------------------------------
/// `ledger_installed` IS A DIFFERENT FACT FROM AN EMPTY LIST, AND THE SCREEN MUST SAY WHICH
/// -----------------------------------------------------------------------------------------------
///
/// The reservation ledger's migration is development-and-test only. On an installation without it
/// every held figure is honestly zero — so *"nothing is reserved"* and *"this installation cannot
/// reserve anything"* arrive as the same empty table. The server publishes the distinction for that
/// reason and the web screen prints it; `StockHoldSnapshot.ledgerInstalled` is how this app prints
/// it too, in the web's own words.
///
/// -----------------------------------------------------------------------------------------------
/// `holder_type` IS THE STABLE MACHINE VALUE AND IS NEVER TRANSLATED
/// -----------------------------------------------------------------------------------------------
///
/// `OrderStatusContract` established the split this payload follows: a `*_type` value is the stable
/// string a write must send back, and a `*_label` is the display string in the merchant's own
/// language. A client that round-tripped the LABEL would post a holder type that exists in no
/// vocabulary and be refused with *"Choose what the units are being held for."* So
/// [StockHoldEntry.holderType] is what goes on the wire and [StockHoldEntry.holderTypeLabel] is
/// what goes on the screen.
library;

/// The two holder types a merchant places by hand, spelled exactly as
/// `StockHolds::MERCHANT_HOLDER_TYPES` spells them.
///
/// `cart_line` and `unpaid_order` are in the server's vocabulary and are deliberately NOT here: the
/// API refuses either from this door, because they describe something the platform places on the
/// merchant's behalf rather than a choice a merchant makes.
class StockHolderType {
  const StockHolderType._();

  static const String merchantCommitment = 'merchant_commitment';
  static const String orderFulfilment = 'order_fulfilment';

  /// In the order the web screen's own select lists them.
  static const List<String> merchantPlaceable = <String>[
    orderFulfilment,
    merchantCommitment,
  ];

  // THE DISPLAY NAMES ARE NOT HERE, AND THAT IS A CENSUS CONSTRAINT RATHER THAN TASTE.
  //
  // THE SERVER'S LABEL WINS WHEREVER THERE IS ONE: it is composed with the merchant's own locale
  // from the same `StockHolds::holderPhrase()` vocabulary the browser reads, so the phone and the
  // browser describe one reservation identically. Only the PLACE FORM has to name the two choices
  // before any reservation exists to carry a label, and it does so with a `.tr` on a STRING
  // LITERAL per branch -- see `stock_hold_place_dialog.dart`. A helper returning a key for `.tr`
  // to be called on would be a `.tr` on a non-literal, which `every_tr_key_resolves_test` counts
  // as UNRESOLVABLE and pins the number of: such a key cannot be verified by reading the source,
  // which is exactly the check this app's translation census exists to keep.
}

/// ONE PRODUCT LINE'S STOCK ARITHMETIC: the nine figures, as the engine computed them.
///
/// NOTHING IS COMPUTED HERE. `INV-002` asks for a single source for the three quantities and the
/// server's own census asserts that the one subtraction in the codebase has no second copy. A
/// subtraction in this class would be that second copy, written against whichever shape the
/// developer happened to read.
class StockHoldLine {
  const StockHoldLine({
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
    this.overCommittedSentence,
  });

  final String lineKey;
  final int productId;
  final int variantId;
  final String name;

  /// What the catalogue says is in stock.
  final int recorded;

  /// `max(0, recorded - held)`. CLAMPED, therefore silent — see the library note.
  final int available;

  /// Units live reservations are holding.
  final int held;

  /// How far past the shelf the promises go. Zero whenever nothing is over-promised.
  final int overCommitted;

  final int reserved;
  final int onHand;
  final int undeterminedOrders;

  /// False when the product does not track stock at all, in which case the figures describe
  /// nothing the merchant has to act on.
  final bool tracked;

  /// False when the catalogue row behind this line has gone.
  final bool exists;

  /// `false` ALSO MEANS "NOT CHECKED" — see the library note. Never rendered as agreement.
  final bool reservedAgrees;
  final bool heldAgrees;

  /// The server's sentence for [overCommitted], in the merchant's language, or null when there is
  /// nothing to explain. Null rather than empty so a client cannot print a blank banner.
  final String? overCommittedSentence;

  bool get isOverCommitted => overCommitted > 0;

  /// True when the two readers of a figure disagree and the merchant is entitled to be told.
  ///
  /// Asked as one question because the screen says one thing about it: a figure whose readers
  /// disagree is a figure to check in the browser, whichever of the two it was.
  bool get figuresDisagree => !reservedAgrees || !heldAgrees;

  factory StockHoldLine.fromJson(Map<String, dynamic> json) {
    return StockHoldLine(
      lineKey: _text(json['line_key']) ?? '',
      productId: _int(json['product_id']),
      variantId: _int(json['variant_id']),
      name: _text(json['name']) ?? '',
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
      overCommittedSentence: _text(json['over_committed_sentence']),
    );
  }
}

/// ONE LIVE RESERVATION, as the merchant's screen lists it: what, how many, for whom, until when.
class StockHoldEntry {
  const StockHoldEntry({
    required this.id,
    required this.lineKey,
    required this.productId,
    required this.variantId,
    required this.name,
    required this.quantity,
    required this.holderType,
    required this.holderTypeLabel,
    required this.holderId,
    this.expiresAt,
    this.note,
  });

  /// The row id, and the only thing a release needs. It goes in the PATH, never in a body.
  final int id;

  final String lineKey;
  final int productId;
  final int variantId;

  /// The product's name, or the line key when the product has been deleted.
  ///
  /// THE LEDGER JOINS NOTHING BY DESIGN, so a reservation whose product is gone keeps its row —
  /// and a merchant must still be able to see it and release it. The server makes the same
  /// substitution in the same place; this client must not hide such a row for want of a name.
  final String name;

  final int quantity;

  /// The STABLE machine value. See the library note before putting it on a screen.
  final String holderType;

  /// The display string, already in the merchant's language.
  final String holderTypeLabel;

  /// The merchant's own reference — an order number, a customer's name. Required by the write
  /// door: an empty one is refused as malformed.
  final String holderId;

  /// Already formatted by the server. Null when the row carries none.
  final String? expiresAt;

  final String? note;

  factory StockHoldEntry.fromJson(Map<String, dynamic> json) {
    return StockHoldEntry(
      id: _int(json['id']),
      lineKey: _text(json['line_key']) ?? '',
      productId: _int(json['product_id']),
      variantId: _int(json['variant_id']),
      name: _text(json['name']) ?? '',
      quantity: _int(json['quantity']),
      holderType: _text(json['holder_type']) ?? '',
      holderTypeLabel: _text(json['holder_type_label']) ?? '',
      holderId: _text(json['holder_id']) ?? '',
      expiresAt: _text(json['expires_at']),
      note: _text(json['note']),
    );
  }
}

/// THE WHOLE ANSWER OF `GET api/admin/stock-holds`.
class StockHoldSnapshot {
  const StockHoldSnapshot({
    required this.ledgerInstalled,
    required this.holds,
    required this.lines,
    required this.holdsCount,
    required this.overCommittedLines,
    required this.overCommittedUnits,
    required this.linesTruncated,
  });

  /// False means this installation cannot reserve anything — NOT that nothing is reserved.
  final bool ledgerInstalled;

  final List<StockHoldEntry> holds;
  final List<StockHoldLine> lines;
  final int holdsCount;

  /// TWO AGGREGATES OVER THE LINES IN *THIS* ANSWER, and the server names them that way on purpose:
  /// neither is a store total and a client paging through products must not add them up across
  /// requests. They exist so a screen can badge itself without re-deriving anything.
  final int overCommittedLines;
  final int overCommittedUnits;

  /// True when the server stopped at its line ceiling, so the figures below describe a prefix.
  final bool linesTruncated;

  /// What a client holds before any answer has arrived, and after one it could not read.
  ///
  /// `ledgerInstalled` STARTS TRUE so the "this installation cannot reserve anything" message is
  /// shown only once an answer has actually said so — the same direction `helpSurfaceKnown` takes
  /// in `AnnouncementController` and for the same reason.
  static const StockHoldSnapshot empty = StockHoldSnapshot(
    ledgerInstalled: true,
    holds: <StockHoldEntry>[],
    lines: <StockHoldLine>[],
    holdsCount: 0,
    overCommittedLines: 0,
    overCommittedUnits: 0,
    linesTruncated: false,
  );

  /// Read the envelope's `data`, wherever the transport put it.
  ///
  /// `ApiResponser::success()` wraps the handler's array in `{status, message, data}`, and this
  /// app's network layer sometimes hands a caller the whole envelope and sometimes the inner map.
  /// Both are accepted, in that order, rather than assuming one — the shape a test stubs and the
  /// shape production answers with must not be allowed to differ here.
  factory StockHoldSnapshot.fromJson(Map<String, dynamic> json) {
    final Object? inner = json['data'];
    final Map<String, dynamic> body =
        inner is Map<String, dynamic> ? inner : json;

    return StockHoldSnapshot(
      // STRICT, AND TRUE ONLY ON A REAL BOOLEAN `true`: an older server that omits the key is read
      // as installed, because the alternative is telling a merchant with live reservations that
      // their installation cannot hold any.
      ledgerInstalled: body['ledger_installed'] == null
          ? true
          : _bool(body['ledger_installed']),
      holds: _list(body['holds'])
          .map(StockHoldEntry.fromJson)
          .toList(growable: false),
      lines: _list(body['lines'])
          .map(StockHoldLine.fromJson)
          .toList(growable: false),
      holdsCount: _int(body['holds_count']),
      overCommittedLines: _int(body['over_committed_lines']),
      overCommittedUnits: _int(body['over_committed_units']),
      linesTruncated: _bool(body['lines_truncated']),
    );
  }

  /// The hold the write door echoes back, in the same shape the read door lists one in.
  ///
  /// Null when the answer carried none — which is not an error on its own: the caller already knows
  /// whether the envelope refused, and a missing echo only means the list has to be re-read.
  static StockHoldEntry? holdFrom(Map<String, dynamic> json) {
    final Object? inner = json['data'];
    final Map<String, dynamic> body =
        inner is Map<String, dynamic> ? inner : json;

    final Object? hold = body['hold'];

    return hold is Map<String, dynamic> ? StockHoldEntry.fromJson(hold) : null;
  }

  /// `released` and `already_released` are EXACTLY ONE EACH, by the row's unique key, and BOTH are
  /// a success. A retried release is the ordinary case — a double tap on a phone — so this asks
  /// only which sentence to show, never whether to show an error.
  static bool releasedNow(Map<String, dynamic> json) {
    final Object? inner = json['data'];
    final Map<String, dynamic> body =
        inner is Map<String, dynamic> ? inner : json;

    return _bool(body['released']);
  }
}

/// THE BODY OF A PLACE CALL, built in one place so a test can assert it without a widget.
///
/// `store_id` IS NOT IN HERE, AND THAT IS THE WHOLE REASON THIS CLASS CARRIES A NOTE.
/// `StockHoldApiController::store()` reads `$request->query('store_id')` — the QUERY STRING — while
/// most of this app's writes put `store_id` in the posted body. A body `store_id` therefore selects
/// NOTHING at this door (the server's route comment says so in those words), and the handler falls
/// back to the principal's `current_store`, or refuses with *"No store is selected."* when the
/// merchant has several stores and no current one. So every call in `StockHoldRepository` appends
/// `?store_id=` to the PATH, and this body carries only the hold's own content.
class StockHoldPlacement {
  const StockHoldPlacement._();

  /// `expires_at`, `holder_id` and `quantity` ARE ALL REQUIRED BY THE SERVICE, not merely by the
  /// form. `StockHolds::place()` answers `MALFORMED` for an empty `holder_id` — rendered as *"Give
  /// a product, a quantity and what the units are for."* — and `NO_EXPIRY` for a missing date,
  /// rendered as *"Say when the reservation ends."* Both are refusals a merchant cannot act on
  /// without being asked for the field first, so the form asks for all three.
  static Map<String, dynamic> body({
    required int productId,
    required int variantId,
    required int quantity,
    required String holderType,
    required String holderId,
    required String expiresAt,
    String? note,
  }) {
    final Map<String, dynamic> body = <String, dynamic>{
      'product_id': productId.toString(),
      'quantity': quantity.toString(),
      'holder_type': holderType,
      'holder_id': holderId.trim(),
      'expires_at': expiresAt,
    };

    // VARIANT 0 IS "NO VARIANT" AND IS SENT AS NOTHING AT ALL. `StockHolds::place()` reads
    // `self::id($hold['variant_id']) ?? self::NO_VARIANT`, so a zero would travel as a variant id
    // the catalogue does not have and be refused as *"That option does not belong to that
    // product."* rather than treated as the plain product.
    if (variantId > 0) {
      body['variant_id'] = variantId.toString();
    }

    final String trimmed = (note ?? '').trim();

    if (trimmed.isNotEmpty) {
      body['note'] = trimmed;
    }

    return body;
  }
}

String? _text(Object? value) {
  if (value == null) return null;

  final String text = value.toString().trim();

  return text.isEmpty ? null : text;
}

/// NO SILENT COERCION OF A SENTENCE INTO A FIGURE. A non-numeric value reads as zero rather than
/// throwing, because one unreadable figure must not empty a merchant's whole reservation list.
int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

/// STRICT. Only a real `true`, or the two strings a PHP boolean can arrive as through a lax
/// encoder, count as true — see the library note on why the safe direction matters here.
bool _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value == 1;

  final String text = value?.toString().trim().toLowerCase() ?? '';

  return text == 'true' || text == '1';
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];

  return value
      .whereType<Map<String, dynamic>>()
      .toList(growable: false);
}

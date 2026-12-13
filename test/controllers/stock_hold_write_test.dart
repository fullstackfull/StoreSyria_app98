import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/controller/stock_controller/stock_hold_controller.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/utils/prefer.dart';

import '../support/screen_harness.dart';

/// `INV-002` — THE RESERVED-STOCK CLIENT, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// WHY THE REAL REPOSITORY AND A STUBBED SERVER. The whole of this slice is a contract with three
/// doors nothing in this app had ever called, and the two properties that can break it are
/// invisible to a fake repository:
///
///   1. **`store_id` MUST BE IN THE QUERY STRING, INCLUDING ON THE POSTS.**
///      `StockHoldApiController::store()` reads `$request->query('store_id')`, so a body
///      `store_id` — which is how most of this app's writes send it — selects NOTHING here. The
///      handler then falls back to the principal's `current_store`, or refuses with *"No store is
///      selected."* for a merchant with several stores. A fake repository would prove the
///      controller called a method; `ApiStub.calls` records the URL and `onRequest` hands back the
///      raw body, which is where this is actually decidable.
///   2. **THE HOLD ID GOES IN THE PATH AND NOWHERE ELSE.** The server reads `{hold}` as a method
///      argument precisely because `Request::__get` reads `all()` BEFORE route parameters, so a
///      posted key of the same name would win and authorise one row while releasing another. The
///      only way to assert this client gives it no chance to is to read the body it sent.
///
/// THE STUB'S RULES ARE ORDERED, AND THE ORDER IS LOAD-BEARING. `ApiStub.on()` matches the first
/// rule whose fragment the path or URL CONTAINS, and `/stock-holds/41/release` contains
/// `stock-holds` — so the release rule is registered FIRST in every case below. The same trap as
/// `addproductbrand` containing `addproduct`, which cost a red run in `P02-K8`.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// One line as the server's `StockHoldPayload::line()` composes it: all nine figures, both
  /// agreement booleans, and the sentence only when something is over-promised.
  Map<String, Object?> line({
    int over = 0,
    bool reservedAgrees = true,
    bool heldAgrees = true,
    String? sentence,
  }) {
    return <String, Object?>{
      'line_key': '31:0',
      'product_id': 31,
      'variant_id': 0,
      'name': 'Aleppo Soap',
      'recorded': 12,
      'available': 4,
      'held': 8,
      'over_committed': over,
      'reserved': 2,
      'on_hand': 10,
      'undetermined_orders': 1,
      'tracked': true,
      'exists': true,
      'reserved_agrees': reservedAgrees,
      'held_agrees': heldAgrees,
      'over_committed_sentence': sentence,
    };
  }

  Map<String, Object?> hold({int id = 41}) {
    return <String, Object?>{
      'id': id,
      'line_key': '31:0',
      'product_id': 31,
      'variant_id': 0,
      'name': 'Aleppo Soap',
      'quantity': 8,
      'holder_type': 'order_fulfilment',
      'holder_type_label': 'An order waiting to be fulfilled',
      'holder_id': 'SO-1042',
      'expires_at': '2026-12-31 00:00:00',
      'note': 'Collected Friday',
    };
  }

  Map<String, Object?> listBody({
    bool ledgerInstalled = true,
    List<Object?>? holds,
    List<Object?>? lines,
    int overUnits = 0,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'stock holds',
      'data': <String, Object?>{
        'ledger_installed': ledgerInstalled,
        'store_id': 7,
        'locale': 'en',
        'holds': holds ?? <Object?>[hold()],
        'holds_count': (holds ?? <Object?>[hold()]).length,
        'lines': lines ?? <Object?>[line()],
        'over_committed_lines': overUnits > 0 ? 1 : 0,
        'over_committed_units': overUnits,
        'lines_truncated': false,
      },
    };
  }

  /// A controller in front of a stub, with the write doors answering what a case asks for.
  ({StockHoldController controller, ApiStub api, List<({String path, String body})> writes})
      open({
    Object? releaseBody,
    Object? placeBody,
    Object? readBody,
    int? productId,
  }) {
    final ApiStub api = ApiStub();
    final List<({String path, String body})> writes =
        <({String path, String body})>[];

    // THE RELEASE RULE FIRST — see the file note. `/stock-holds/41/release` contains `stock-holds`.
    api
        .on(
          '/release',
          releaseBody ??
              <String, Object?>{
                'status': 1,
                'message': 'Stock released.',
                'data': <String, Object?>{
                  'ledger_installed': true,
                  'store_id': 7,
                  'locale': 'en',
                  'hold': hold(),
                  'released': true,
                  'already_released': false,
                  'released_at': '2026-12-13 10:00:00',
                },
              },
        )
        // THE PLACE DOOR AND THE READ DOOR SHARE `api/admin/stock-holds` AND DIFFER ONLY BY VERB
        // — the server's route comment records that they do not collide, because the
        // later-declaration-replaces rule is per method+URI. A stub keyed on the path alone
        // answers the POST with the LIST, which made this file's refusal case pass while
        // asserting nothing: measured, 2 red. `ApiStub.on(..., method:)` exists for this.
        .on('stock-holds', placeBody ?? listBody(), method: 'POST')
        .on('stock-holds', readBody ?? listBody(), method: 'GET');

    api.onRequest = (path, body) {
      if (path.contains('stock-holds')) {
        writes.add((path: path, body: body));
      }
    };

    return (
      controller: StockHoldController(productId: productId),
      api: api,
      writes: writes,
    );
  }

  group('reading what is reserved', () {
    test('the store and the language travel in the QUERY STRING, not in a body', () async {
      final o = open();

      await runWithApi(o.api, o.controller.load);

      expect(
        o.api.calls.any((c) => c.contains('store_id=7')),
        isTrue,
        reason: 'store_id must be in the query: the handler reads it with '
            "\$request->query('store_id') and a body value selects nothing.\n${o.api.calls}",
      );
      expect(o.api.calls.any((c) => c.contains('lang=')), isTrue,
          reason: 'the admin API never runs SetLocate, so the locale has to be asked for');
      expect(o.api.calls.first, startsWith('GET '));
    });

    test('a product id is sent only when one was asked for', () async {
      final withProduct = open(productId: 31);
      await runWithApi(withProduct.api, withProduct.controller.load);
      expect(withProduct.api.calls.any((c) => c.contains('product_id=31')), isTrue);

      final storeWide = open();
      await runWithApi(storeWide.api, storeWide.controller.load);
      expect(
        storeWide.api.calls.any((c) => c.contains('product_id')),
        isFalse,
        reason: 'a store-wide read must not invent a product id; the server treats a '
            'non-positive one as absent and this client must not send one at all',
      );
    });

    test('all nine figures and the reservation are parsed', () async {
      final o = open();

      await runWithApi(o.api, o.controller.load);

      final StockHoldSnapshot snap = o.controller.snapshot.value;

      expect(snap.lines, hasLength(1));
      expect(snap.holds, hasLength(1));

      final StockHoldLine l = snap.lines.first;

      expect(l.recorded, 12);
      expect(l.available, 4);
      expect(l.held, 8);
      expect(l.overCommitted, 0);
      expect(l.reserved, 2);
      expect(l.onHand, 10);
      expect(l.undeterminedOrders, 1);
      expect(l.tracked, isTrue);
      expect(l.exists, isTrue);

      final StockHoldEntry h = snap.holds.first;

      expect(h.id, 41);
      expect(h.quantity, 8);
      // THE STABLE VALUE AND THE LABEL ARE BOTH KEPT, and the label is the server's sentence. A
      // client that stored only the label would have nothing to send back to a write door.
      expect(h.holderType, 'order_fulfilment');
      expect(h.holderTypeLabel, 'An order waiting to be fulfilled');
      expect(h.holderId, 'SO-1042');
    });

    test('an installation with no ledger is not read as an empty store', () async {
      final o = open(
        readBody: listBody(
          ledgerInstalled: false,
          holds: <Object?>[],
          lines: <Object?>[],
        ),
      );

      await runWithApi(o.api, o.controller.load);

      expect(o.controller.snapshot.value.ledgerInstalled, isFalse);
      expect(o.controller.errorMessage.value, isEmpty,
          reason: 'an absent ledger is a fact about the deployment, not a failed request');
    });

    test('a refusal keeps the server sentence and fabricates no figures', () async {
      final o = open(
        readBody: <String, Object?>{
          'status': 0,
          'message': 'You do not have permission to perform this action.',
          'data': <String, Object?>{},
        },
      );

      await runWithApi(o.api, o.controller.load);

      expect(
        o.controller.errorMessage.value,
        'You do not have permission to perform this action.',
        reason: 'the refusal arrives as HTTP 200 with status 0, so it has to be read from the '
            'envelope rather than from the transport',
      );
      expect(o.controller.snapshot.value.holds, isEmpty);
      expect(o.controller.snapshot.value.lines, isEmpty);
    });

    test('an absent agreement flag reads as FALSE, never as agreement', () async {
      final Map<String, Object?> bare = line();
      bare.remove('reserved_agrees');
      bare.remove('held_agrees');

      final o = open(readBody: listBody(lines: <Object?>[bare]));

      await runWithApi(o.api, o.controller.load);

      final StockHoldLine l = o.controller.snapshot.value.lines.first;

      expect(l.reservedAgrees, isFalse);
      expect(l.heldAgrees, isFalse);
      expect(
        l.figuresDisagree,
        isTrue,
        reason: 'the server defaulted these to true until a mutation that published agreement '
            'having checked nothing SURVIVED; "we did not verify" is not "they agree", and a '
            'client defaulting the other way would restore that on the phone',
      );
    });
  });

  group('releasing a reservation', () {
    test('the id is in the PATH and the body carries nothing', () async {
      final o = open();

      final StockHoldOutcome outcome =
          await runWithApi(o.api, () => o.controller.release(41));

      expect(outcome.ok, isTrue);
      expect(outcome.message, 'Stock released.');

      final write = o.writes.firstWhere((w) => w.path.contains('/release'));

      expect(write.path, contains('/stock-holds/41/release'));
      expect(
        write.body,
        anyOf(isEmpty, '{}'),
        reason: 'Request::__get reads all() BEFORE route parameters, so a posted key named like '
            'the route parameter would win; this client sends none',
      );
    });

    test('a reservation that had already ended is a SUCCESS with its own sentence', () async {
      final o = open(
        releaseBody: <String, Object?>{
          'status': 1,
          'message': 'That reservation had already ended.',
          'data': <String, Object?>{
            'hold': hold(),
            'released': false,
            'already_released': true,
            'released_at': '2026-12-01 09:00:00',
          },
        },
      );

      final StockHoldOutcome outcome =
          await runWithApi(o.api, () => o.controller.release(41));

      expect(
        outcome.ok,
        isTrue,
        reason: 'a double tap on a phone is the ordinary case; the idempotence key is the row own '
            'released_at and both outcomes answer status 1',
      );
      expect(outcome.message, 'That reservation had already ended.');
    });

    test('a refused release is not dressed as a success', () async {
      final o = open(
        releaseBody: <String, Object?>{
          'status': 0,
          'message': 'That reservation is not in your store.',
          'data': <String, Object?>{},
        },
      );

      final StockHoldOutcome outcome =
          await runWithApi(o.api, () => o.controller.release(41));

      expect(outcome.ok, isFalse);
      expect(outcome.message, 'That reservation is not in your store.');
    });

    test('a successful release re-reads the figures instead of computing them', () async {
      final o = open();

      await runWithApi(o.api, () => o.controller.release(41));

      expect(
        o.api.calls.where((c) => c.startsWith('GET ')).length,
        1,
        reason: 'releasing moves held, available and over_committed at once; this client computes '
            'none of them, so the list is re-read',
      );
    });
  });

  group('reserving units', () {
    Map<String, Object?> placedBody() => <String, Object?>{
          'status': 1,
          'message': 'Stock reserved.',
          'data': <String, Object?>{
            'ledger_installed': true,
            'store_id': 7,
            'locale': 'en',
            'hold': hold(id: 52),
            'line': line(),
          },
        };

    test('the body carries the hold and the store stays in the query', () async {
      final o = open(placeBody: placedBody());

      final StockHoldOutcome outcome = await runWithApi(
        o.api,
        () => o.controller.place(
          productId: 31,
          variantId: 0,
          quantity: 3,
          holderType: StockHolderType.merchantCommitment,
          holderId: 'SO-1042',
          expiresAt: '2026-12-31',
          note: '  ',
        ),
      );

      expect(outcome.ok, isTrue);
      expect(outcome.message, 'Stock reserved.');

      final write = o.writes.firstWhere((w) => w.body.isNotEmpty);
      final Map<String, dynamic> sent =
          jsonDecode(write.body) as Map<String, dynamic>;

      expect(sent['product_id'], '31');
      expect(sent['quantity'], '3');
      expect(sent['holder_type'], 'merchant_commitment');
      expect(sent['holder_id'], 'SO-1042');
      expect(sent['expires_at'], '2026-12-31');

      // VARIANT 0 IS "NO VARIANT" AND IS SENT AS NOTHING. A zero would be read as a variant id the
      // catalogue does not have and refused as "That option does not belong to that product."
      expect(sent.containsKey('variant_id'), isFalse);

      // A BLANK NOTE IS NOT A NOTE.
      expect(sent.containsKey('note'), isFalse);

      expect(
        sent.containsKey('store_id'),
        isFalse,
        reason: 'the handler reads store_id from the query; a body copy would be dead weight that '
            'a later reader could mistake for the thing being authorised',
      );
      expect(o.api.calls.any((c) => c.contains('store_id=7')), isTrue);
    });

    test('a variant is sent when there is one', () async {
      final o = open(placeBody: placedBody());

      await runWithApi(
        o.api,
        () => o.controller.place(
          productId: 31,
          variantId: 6,
          quantity: 1,
          holderType: StockHolderType.orderFulfilment,
          holderId: 'SO-9',
          expiresAt: '2026-12-31',
        ),
      );

      final write = o.writes.firstWhere((w) => w.body.isNotEmpty);

      expect(
        (jsonDecode(write.body) as Map<String, dynamic>)['variant_id'],
        '6',
      );
    });

    test('a refusal is returned for the form to show, and nothing is re-read', () async {
      final o = open(
        placeBody: <String, Object?>{
          'status': 0,
          'message': 'You do not have that many units free to reserve.',
          'data': <String, Object?>{},
        },
      );

      final int before = o.api.calls.length;

      final StockHoldOutcome outcome = await runWithApi(
        o.api,
        () => o.controller.place(
          productId: 31,
          variantId: 0,
          quantity: 9999,
          holderType: StockHolderType.orderFulfilment,
          holderId: 'SO-1042',
          expiresAt: '2026-12-31',
        ),
      );

      expect(outcome.ok, isFalse);
      expect(outcome.message, 'You do not have that many units free to reserve.');

      // COUNTED, NOT MERELY CHECKED FOR PRESENCE. A refusal must not trigger the reload, and
      // `sawRequestFor` would be true from the write itself in both directions.
      expect(
        o.api.calls.where((c) => c.startsWith('GET ')).length,
        0,
        reason: 'nothing changed, so nothing is re-read',
      );
      expect(o.api.calls.length, greaterThan(before));
    });

    test('only the two merchant holder types exist in this client', () {
      expect(
        StockHolderType.merchantPlaceable,
        <String>['order_fulfilment', 'merchant_commitment'],
        reason: "`cart_line` and `unpaid_order` are in the server's vocabulary and are refused "
            'from this door, so offering either would be a refusal the merchant cannot act on',
      );
    });
  });
}

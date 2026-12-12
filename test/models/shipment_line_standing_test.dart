import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_shipment.dart';
import 'package:store_go_app/translations/en.dart';

/// `INV-008` — WHERE EACH PRODUCT LINE STANDS, WHICH THE ORDER DETAIL COULD NOT SAY.
/// =================================================================================================
///
/// `ShipmentPayload::forOrder()` has sent `shipment_lines` since INV-008 landed, and this app has
/// parsed every field of it since the same day. **It was read in exactly one place: the
/// record-a-parcel sheet, filtered to `remaining > 0`** — i.e. only to decide what a new parcel may
/// still take. So a merchant looking at a part-shipped order was told at the ORDER level that three
/// units were left, and nothing at all about WHICH products they were. The answer was on the wire
/// and on the device.
///
/// ── WHY THE DENOMINATOR IS `shippable` AND NOT `ordered` ─────────────────────────────────────────
///
/// `ordered` is what the customer bought BEFORE anything was withdrawn, and `withdrawn` counts units
/// cancelled, returned or exchanged. A line of three with one returned can only ever ship two, so
/// "1 of 3 shipped" would read as a line a third done when it is in fact half done, and the missing
/// third would look like the merchant's outstanding work. The base is `ordered - withdrawn`.
///
/// ── WHY A MISMATCH RENDERS NOTHING ──────────────────────────────────────────────────────────────
///
/// `line_key` is the stored `product_json` array KEY (`OrderShipments`' own `$slot`), and the app's
/// product list is built from the same decoded array in the same order, so position matching is
/// what the server's own contract offers. It is still a positional coupling between two
/// independently built lists, so the product id is checked as well and a disagreement renders
/// NOTHING. Mis-attributing "2 shipped" to the wrong product line is how a merchant ships the same
/// units twice, which is the one outcome worse than saying nothing.
void main() {
  setUpAll(() {
    Get.addTranslations(<String, Map<String, String>>{'en_US': en});
    Get.updateLocale(const Locale('en', 'US'));
  });

  ShipmentPosition position({
    List<Map<String, dynamic>>? lines,
    List<Map<String, dynamic>>? shipments,
    String fulfilment = 'partially_shipped',
  }) =>
      ShipmentPosition.fromJson(<String, dynamic>{
        'shipment_fulfilment': fulfilment,
        'shipment_remaining': 2,
        'shipment_reconciliation': 'agrees',
        'shipment_reconciliation_label': 'They agree.',
        'shipments': shipments ??
            <Map<String, dynamic>>[
              <String, dynamic>{'id': 7, 'reference': 'SH-1', 'state': 'dispatched'},
            ],
        'shipment_lines': lines ?? <Map<String, dynamic>>[],
      });

  Map<String, dynamic> line({
    String lineKey = '0',
    int productId = 31,
    int ordered = 3,
    int withdrawn = 0,
    int shipped = 1,
    int remaining = 2,
  }) =>
      <String, dynamic>{
        'line_key': lineKey,
        'product_id': productId,
        'variant_id': 0,
        'name': 'Olive oil 1L',
        'ordered': ordered,
        'withdrawn': withdrawn,
        'shipped': shipped,
        'remaining': remaining,
      };

  group('the four standings', () {
    test('part of a line has gone', () {
      final standing = position(lines: <Map<String, dynamic>>[line()])
          .standingFor(index: 0, productId: '31');

      expect(standing, isNotNull);
      expect(standing!.label, '1 of 3 shipped');
      expect(standing.tone, ShipmentLineTone.partial);
    });

    test('all of a line has gone', () {
      final standing = position(
        lines: <Map<String, dynamic>>[line(shipped: 3, remaining: 0)],
      ).standingFor(index: 0, productId: '31');

      expect(standing!.label, 'All 3 shipped');
      expect(standing.tone, ShipmentLineTone.shipped);
    });

    test('none of a line has gone, which is the point of saying anything', () {
      final standing = position(
        lines: <Map<String, dynamic>>[line(shipped: 0, remaining: 3)],
      ).standingFor(index: 0, productId: '31');

      expect(standing!.label, 'Not shipped yet');
      expect(standing.tone, ShipmentLineTone.pending);
    });

    test('a line that can never ship says so, and does not read as outstanding work', () {
      final standing = position(
        lines: <Map<String, dynamic>>[line(ordered: 3, withdrawn: 3, shipped: 0, remaining: 0)],
      ).standingFor(index: 0, productId: '31');

      expect(standing!.label, 'All 3 withdrawn');
      expect(standing.tone, ShipmentLineTone.withdrawn);
    });

    /// THE DENOMINATOR, WHICH IS THE ARITHMETIC MOST WORTH PINNING. Three ordered, one returned,
    /// one shipped: the line is HALF done, not a third done, and it is fully done at two.
    test('withdrawn units leave the denominator', () {
      final partial = position(
        lines: <Map<String, dynamic>>[line(ordered: 3, withdrawn: 1, shipped: 1, remaining: 1)],
      ).standingFor(index: 0, productId: '31');

      expect(partial!.label, '1 of 2 shipped',
          reason: 'a returned unit is not outstanding work for the merchant');

      final done = position(
        lines: <Map<String, dynamic>>[line(ordered: 3, withdrawn: 1, shipped: 2, remaining: 0)],
      ).standingFor(index: 0, productId: '31');

      expect(done!.label, 'All 2 shipped');
      expect(done.tone, ShipmentLineTone.shipped);
    });
  });

  group('when it says nothing at all', () {
    test('an order with no shipment record is untouched', () {
      expect(
        ShipmentPosition.empty().standingFor(index: 0, productId: '31'),
        isNull,
      );
    });

    /// THE SEAM. A readable record with no parcel and nothing withdrawn is the commonest order in
    /// the system, and every one of its lines would otherwise read "Not shipped yet" — a column of
    /// identical captions saying what the order-level tile already says. The screen must look
    /// exactly as it did before INV-008 for those orders.
    /// AND THE VOCABULARY IS THE SERVER'S. The first draft of these two cases wrote
    /// `not_shipped`, which `ShipmentState` does not define — `ShipmentPosition.fromJson` maps an
    /// unknown value to `unreadable`, so THIS case was green because the record read as unreadable
    /// and not because of the parcels gate it is named after, while the next case was red. One
    /// invented string, one false pass and one false failure.
    test('a readable record with no parcels and nothing withdrawn is untouched', () {
      expect(
        position(
          fulfilment: 'unshipped',
          shipments: <Map<String, dynamic>>[],
          lines: <Map<String, dynamic>>[line(shipped: 0, remaining: 3)],
        ).standingFor(index: 0, productId: '31'),
        isNull,
      );
    });

    test('but a withdrawal with no parcel IS worth saying', () {
      final standing = position(
        fulfilment: 'unshipped',
        shipments: <Map<String, dynamic>>[],
        lines: <Map<String, dynamic>>[
          line(ordered: 3, withdrawn: 1, shipped: 0, remaining: 2),
        ],
      ).standingFor(index: 0, productId: '31');

      expect(standing!.label, 'Not shipped yet');
    });

    test('a row with no line of its own', () {
      expect(
        position(lines: <Map<String, dynamic>>[line()])
            .standingFor(index: 4, productId: '31'),
        isNull,
      );
    });

    /// FAIL CLOSED. The positional match found a line and the product ids disagree, so the two
    /// lists are not aligned and nothing may be attributed to this row.
    test('a positional match whose product disagrees renders nothing', () {
      expect(
        position(lines: <Map<String, dynamic>>[line(productId: 31)])
            .standingFor(index: 0, productId: '99'),
        isNull,
        reason: 'attributing shipped units to the wrong product is how a merchant ships twice',
      );
    });

    test('a row whose own product id is missing or unparseable renders nothing', () {
      for (final id in <String?>[null, '', 'abc', '0']) {
        expect(
          position(lines: <Map<String, dynamic>>[line()])
              .standingFor(index: 0, productId: id),
          isNull,
          reason: 'product id $id cannot be checked against the line, so it must not be trusted',
        );
      }
    });

    /// A line the server reports as entirely empty is not a standing. `ordered` 0 happens on a
    /// POS line the shipment service skipped, and `0 of 0 shipped` is not a sentence.
    test('a line with nothing ordered renders nothing', () {
      expect(
        position(
          lines: <Map<String, dynamic>>[line(ordered: 0, withdrawn: 0, shipped: 0, remaining: 0)],
        ).standingFor(index: 0, productId: '31'),
        isNull,
      );
    });
  });
}

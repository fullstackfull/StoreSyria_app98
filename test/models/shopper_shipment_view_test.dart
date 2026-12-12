// `INV-008` -- WHAT THE SHOPPER IS TOLD, ON THE MERCHANT'S OWN PHONE.
// =================================================================================================
//
// The owner's ruling of 2026-12-05 approves *"proper recorded shipments with an independent shipment
// data model"* with *"order-line quantities and partial fulfilment"*, and asks for *"the intended
// merchant-facing workflow and Flutter parity where applicable"*.
//
// `App\Support\Orders\ShopperShipments` is the server's answer to a DIFFERENT question from the one
// `App\Support\Api\ShipmentPayload` answers, and its own header says so: the merchant's card counts
// the states that COMMIT units (`draft` + `dispatched` + `delivered`) while the shopper is told only
// what has DEPARTED (`dispatched` + `delivered`). Both arrive on `api/admin/vieworder` -- the
// shopper's seven keys through `Order::order_detail()`, every one prefixed `customer_shipment` so
// that `ViewOrder`'s `array_merge` cannot overwrite them with the merchant's figure.
//
// MEASURED on the integration head before this file existed: `customer_shipment` occurred ZERO times
// in `StoreSyria_app98`. So the two counts could differ on a merchant's screen and their customer's
// page -- "1 of 3 shipped" against "nothing has shipped yet" -- and the merchant taking the phone
// call had no way to see the second one.
//
// ── THE ONE TRAP THE SERVER NAMES, AND THE CASE THAT PINS IT ────────────────────────────────────
//
// `ShopperShipments::payloadFor()`: *"`customer_shipment_remaining` IS NOT ZERO ON AN ORDER NOBODY
// HAS PACKED, and a client must branch on the EMPTINESS rather than on the remainder."* Every unit
// really is still to come, so zeroing it would be a false statement about the order. A client that
// decided "is there anything to show" from the remainder would therefore print a shipping section on
// every order ever placed. `the section is hidden on an order nobody has packed` asserts the hiding
// WHILE the remainder is non-zero, which is the only shape in which that mistake is visible.
//
// ── AND THE LABELS COME FROM THE KEYS ──────────────────────────────────────────────────────────
//
// The rule `order_shipment.dart` and `cod_collection.dart` already hold: the admin API resolves its
// labels from `OrderStatusContract::localeForRequest()`, which reads `users.language` -- the
// merchant's language AS STORED ON THE SERVER, not the language the phone is set to. The two differ
// the moment a merchant switches the app to Arabic, so the server's sentence is read and kept and
// the printed string is resolved from the stable key. `a parcel's label is the phone's language and
// not the server's` drives exactly that disagreement.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_shipment.dart';
import 'package:store_go_app/core/model/shopper_shipment_view.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// The server's own payload, transcribed from `ShopperShipments::payloadFor()` and
/// `::parcel()`: two departed parcels on a three-unit order, one of them cancelled after it had
/// already gone out.
Map<String, dynamic> _payload() => <String, dynamic>{
      'customer_shipments': <dynamic>[
        <String, dynamic>{
          'reference': 'SH-1',
          'carrier': 'Aramex',
          'tracking_number': 'TRK-99',
          'state': 'dispatched',
          'state_label': 'Dispatched',
          'cancelled_in_flight': false,
          'dispatched_at': '2026-12-01 10:00:00',
          'delivered_at': null,
          'cancelled_at': null,
          'items': <dynamic>[
            <String, dynamic>{
              'line_key': '0',
              'product_id': 7,
              'variant_id': 0,
              'quantity': 1,
            },
          ],
        },
        <String, dynamic>{
          'reference': 'SH-2',
          'carrier': null,
          'tracking_number': null,
          'state': 'cancelled',
          'state_label': 'Cancelled',
          'cancelled_in_flight': true,
          'dispatched_at': '2026-12-02 09:00:00',
          'delivered_at': null,
          'cancelled_at': '2026-12-03 09:00:00',
          'items': <dynamic>[
            <String, dynamic>{
              'line_key': '0',
              'product_id': 7,
              'variant_id': 0,
              'quantity': 2,
            },
          ],
        },
      ],
      'customer_shipment_count': 2,
      'customer_shipment_fulfilment': 'partially_shipped',
      'customer_shipment_fulfilment_label': 'Partially shipped',
      'customer_shipment_shipped': 1,
      'customer_shipment_remaining': 2,
      'customer_shipment_lines': <dynamic>[
        <String, dynamic>{
          'line_key': '0',
          'name': 'Zaatar 500g',
          'ordered': 3,
          'shippable': 3,
          'shipped': 1,
          'remaining': 2,
        },
      ],
    };

/// `ShopperShipments::NOTHING` reached through `payloadFor()`: the migrations are absent, or nobody
/// has packed anything. **The remainder is NOT zero** -- `forOrder()` returns `shippable - shipped`
/// over the order's own lines, so an untouched three-unit order reports three still to come.
Map<String, dynamic> _nothingPacked() => <String, dynamic>{
      'customer_shipments': <dynamic>[],
      'customer_shipment_count': 0,
      'customer_shipment_fulfilment': 'unshipped',
      'customer_shipment_fulfilment_label': 'Not shipped',
      'customer_shipment_shipped': 0,
      'customer_shipment_remaining': 3,
      'customer_shipment_lines': <dynamic>[
        <String, dynamic>{
          'line_key': '0',
          'name': 'Zaatar 500g',
          'ordered': 3,
          'shippable': 3,
          'shipped': 0,
          'remaining': 3,
        },
      ],
    };

void main() {
  setUp(() {
    Get.locale = _en;
    Get.addTranslations(TranslationService().keys);
  });

  tearDown(() {
    Get.locale = _en;
  });

  group('the seven keys', () {
    test('the whole payload parses', () {
      final ShopperShipmentView view = ShopperShipmentView.fromJson(_payload());

      expect(view.visible, isTrue);
      expect(view.count, 2);
      expect(view.fulfilment, ShipmentFulfilment.partiallyShipped);
      expect(view.shipped, 1);
      expect(view.remaining, 2);
      expect(view.shippable, 3);
      expect(view.parcels.length, 2);
      expect(view.lines.length, 1);
    });

    test('the parcels keep the server order', () {
      final ShopperShipmentView view = ShopperShipmentView.fromJson(_payload());

      expect(
        view.parcels.map((ShopperParcel p) => p.reference).toList(),
        <String>['SH-1', 'SH-2'],
      );
    });

    test('a parcel carries its units, its carrier and its tracking number', () {
      final ShopperParcel first = ShopperShipmentView.fromJson(_payload()).parcels.first;

      expect(first.state, ShipmentStates.dispatched);
      expect(first.carrier, 'Aramex');
      expect(first.trackingNumber, 'TRK-99');
      expect(first.units, 1);
      expect(first.dispatchedAt, '2026-12-01 10:00:00');
      expect(first.cancelledInFlight, isFalse);
    });

    test('a parcel cancelled after it had departed says so', () {
      final ShopperParcel second = ShopperShipmentView.fromJson(_payload()).parcels[1];

      expect(second.state, ShipmentStates.cancelled);
      expect(second.cancelledInFlight, isTrue);
      expect(second.cancelledAt, '2026-12-03 09:00:00');
      expect(second.units, 2);
    });

    test('a line carries the four figures and they agree', () {
      final ShopperShipmentLine line = ShopperShipmentView.fromJson(_payload()).lines.first;

      expect(line.lineKey, '0');
      expect(line.name, 'Zaatar 500g');
      expect(line.ordered, 3);
      expect(line.shippable, 3);
      expect(line.shipped, 1);
      expect(line.remaining, 2);
    });
  });

  group('it fails quiet, and on the right key', () {
    test('the section is hidden on an order nobody has packed', () {
      final ShopperShipmentView view = ShopperShipmentView.fromJson(_nothingPacked());

      // PREMISE, and the whole point of this case: the remainder is NOT zero, so a client that
      // branched on `remaining == 0` would print the section here -- on every order ever placed.
      expect(view.remaining, 3);
      expect(view.visible, isFalse);
    });

    test('an absent payload shows nothing and claims nothing', () {
      final ShopperShipmentView view = ShopperShipmentView.fromJson(<String, dynamic>{});

      expect(view.visible, isFalse);
      expect(view.count, 0);
      expect(view.shipped, 0);
      expect(view.parcels, isEmpty);
      expect(view.lines, isEmpty);
    });

    test('a null payload is the same answer', () {
      expect(ShopperShipmentView.fromJson(null).visible, isFalse);
    });

    test('a scalar where a list belongs is not a crash', () {
      final ShopperShipmentView view = ShopperShipmentView.fromJson(<String, dynamic>{
        'customer_shipments': 'nope',
        'customer_shipment_lines': 7,
        'customer_shipment_shipped': '2',
        'customer_shipment_remaining': 1.0,
      });

      expect(view.parcels, isEmpty);
      expect(view.lines, isEmpty);
      expect(view.shipped, 2);
      expect(view.remaining, 1);
    });
  });

  group('the labels are the phone language, not the stored one', () {
    test("a parcel's label is the phone's language and not the server's", () {
      // The server resolved ITS label through `users.language`, which is English on this account.
      // The phone is in Arabic. The merchant reads Arabic.
      Get.locale = _ar;

      final ShopperParcel first = ShopperShipmentView.fromJson(_payload()).parcels.first;

      expect(first.serverStateLabel, 'Dispatched');
      expect(first.stateLabel, ShipmentStates.labelFor(ShipmentStates.dispatched));
      expect(first.stateLabel, isNot('Dispatched'));
    });

    test('the fulfilment label is resolved from the key too', () {
      Get.locale = _ar;

      final ShopperShipmentView view = ShopperShipmentView.fromJson(_payload());

      expect(view.serverFulfilmentLabel, 'Partially shipped');
      expect(view.fulfilmentLabel, ShipmentFulfilment.labelFor(ShipmentFulfilment.partiallyShipped));
      expect(view.fulfilmentLabel, isNot('Partially shipped'));
    });

    test('a state this app has never heard of echoes the SERVER sentence', () {
      // The direction `OrderSource` established: a value the client cannot name is still shown,
      // because the server is the authority on its own vocabulary and a blank cell is a lie.
      final Map<String, dynamic> payload = _payload();
      (payload['customer_shipments'] as List<dynamic>)[0] = <String, dynamic>{
        'reference': 'SH-1',
        'state': 'held_at_customs',
        'state_label': 'Held at customs',
        'items': <dynamic>[],
      };

      final ShopperParcel first = ShopperShipmentView.fromJson(payload).parcels.first;

      expect(first.state, '');
      expect(first.stateLabel, 'Held at customs');
    });

    test('an unknown state with no server sentence names itself unreadable', () {
      final Map<String, dynamic> payload = _payload();
      (payload['customer_shipments'] as List<dynamic>)[0] = <String, dynamic>{
        'reference': 'SH-1',
        'state': 'held_at_customs',
        'items': <dynamic>[],
      };

      final ShopperParcel first = ShopperShipmentView.fromJson(payload).parcels.first;

      expect(first.stateLabel, ShipmentStates.labelFor(''));
    });

    test('an unknown fulfilment reads as unreadable rather than as shipped', () {
      final Map<String, dynamic> payload = _payload();
      payload['customer_shipment_fulfilment'] = 'half_way';

      expect(
        ShopperShipmentView.fromJson(payload).fulfilment,
        ShipmentFulfilment.unreadable,
      );
    });
  });

  group('the two counts, and why they differ', () {
    test('the merchant position can name the parcels the customer cannot see', () {
      // `ShipmentState::commitsUnits()` vs `::DEPARTED`: a draft holds its units for the merchant's
      // bound and has not departed, so it is invisible to the shopper by design. The merchant on a
      // phone call needs to know that is WHY the two screens differ -- so the merchant payload's
      // own draft parcels are nameable.
      final ShipmentPosition position = ShipmentPosition.fromJson(<String, dynamic>{
        'shipment_fulfilment': 'partially_shipped',
        'shipment_remaining': 1,
        'shipments': <dynamic>[
          <String, dynamic>{'id': 1, 'reference': 'SH-1', 'state': 'dispatched'},
          <String, dynamic>{'id': 2, 'reference': 'SH-3', 'state': 'draft'},
          <String, dynamic>{'id': 3, 'reference': 'SH-4', 'state': 'draft'},
        ],
      });

      expect(position.draftParcels, 2);
    });

    test('an order with nothing packed has no drafts to explain', () {
      expect(ShipmentPosition.empty().draftParcels, 0);
    });
  });
}

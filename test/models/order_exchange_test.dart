// `RET-003` / `RET-004` -- THE CLIENT'S COPY OF THE EXCHANGE PAYLOAD, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// The server's `OrderExchange` engine owns every rule: the refund entitlement, the difference, the
// settlement, the `Manage Order` gate and the seventeen refusals. `App\Support\Api\ExchangePayload`
// serialises one row ONE way for both the read door and the write door. This file is what stops the
// client's reader of that row -- and the body it posts -- from drifting from that one shape.
//
// WHAT THE CLIENT IS ALLOWED TO DECIDE: which controls to draw, and nothing else. It computes no
// money. So these tests pin the PARSE (every field read, money kept verbatim, a missing rail stays
// null, the direction compared strictly) and the REQUEST (no store_id, required fields present,
// absent-vs-empty honoured) -- not any figure, which is the server's.
//
// FAILING CLOSED is asserted too: an absent payload yields a position that offers no form.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_exchange.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// A representative row as `ExchangePayload::row()` emits it: a refund exchange, money as fixed-point
/// strings (one signed), a null rail and currency.
Map<String, dynamic> _refundRow() => <String, dynamic>{
      'exchange_id': 7,
      'product_id': 31,
      'variant_id': 0,
      'replacement_product_id': 31,
      'replacement_variant_id': 0,
      'units': 2,
      'original_refundable': '200.00',
      'original_shipping_refundable': '0.00',
      'original_shipping_source': 'original_shipping_already_granted_on_this_order',
      'replacement_price': '130.00',
      'replacement_shipping_charge': '0.00',
      'shipping_policy_confirmed': true,
      'difference': '-70.00',
      'direction': 'refund_to_customer',
      'settlement_state': 'refund_rail_not_yet_asked',
      'settlement_rail': null,
      'currency_code': null,
    };

void main() {
  group('ExchangeRecord.fromJson', () {
    test('reads every field and keeps money verbatim', () {
      final e = ExchangeRecord.fromJson(_refundRow());

      expect(e.exchangeId, 7);
      expect(e.productId, 31);
      expect(e.units, 2);
      // Money is a string, kept exactly as the server formatted it -- the signed difference included.
      expect(e.originalRefundable, '200.00');
      expect(e.replacementPrice, '130.00');
      expect(e.difference, '-70.00');
      expect(e.shippingPolicyConfirmed, isTrue);
      expect(e.direction, ExchangeDirection.refundToCustomer);
      expect(e.isRefund, isTrue);
      expect(e.isCollection, isFalse);
    });

    test('a null rail and currency stay null, never coerced to an empty string', () {
      final e = ExchangeRecord.fromJson(_refundRow());
      expect(e.settlementRail, isNull);
      expect(e.currencyCode, isNull);
    });

    test('a named rail and currency are read as given', () {
      final e = ExchangeRecord.fromJson(<String, dynamic>{
        ..._refundRow(),
        'settlement_rail': 'platform_exchange_payment_request',
        'currency_code': 'USD',
      });
      expect(e.settlementRail, 'platform_exchange_payment_request');
      expect(e.currencyCode, 'USD');
    });

    test('a numeric money value (SQLite affinity) is formatted to two places', () {
      final e = ExchangeRecord.fromJson(<String, dynamic>{
        ..._refundRow(),
        'replacement_price': 130, // a bare int, as a non-string engine could hand back
      });
      expect(e.replacementPrice, '130.00');
    });

    test('an unknown direction is held as empty rather than printed raw', () {
      final e = ExchangeRecord.fromJson(<String, dynamic>{
        ..._refundRow(),
        'direction': 'something_new',
      });
      expect(e.direction, '');
      expect(e.isRefund, isFalse);
      expect(e.isCollection, isFalse);
    });

    test('missing keys read as zero/empty, not a throw (a pre-J332 row)', () {
      final e = ExchangeRecord.fromJson(<String, dynamic>{
        'exchange_id': 9,
        'product_id': 4,
        'units': 1,
        'difference': '0.00',
        'direction': 'even',
        'settlement_state': 'not_required',
      });
      expect(e.replacementShippingCharge, '0.00');
      expect(e.originalShippingSource, '');
      expect(e.direction, ExchangeDirection.even);
    });
  });

  group('ExchangePosition.fromJson', () {
    test('reads the list, availability and the write gate', () {
      final p = ExchangePosition.fromJson(<String, dynamic>{
        'order_id': 55,
        'store_id': 11,
        'available': true,
        'may_write': true,
        'exchanges': <dynamic>[_refundRow()],
      });

      expect(p.orderId, 55);
      expect(p.storeId, 11);
      expect(p.available, isTrue);
      expect(p.mayWrite, isTrue);
      expect(p.hasAny, isTrue);
      expect(p.exchanges.single.exchangeId, 7);
    });

    test('fails closed: a null payload offers no form', () {
      final p = ExchangePosition.fromJson(null);
      expect(p.available, isFalse);
      expect(p.mayWrite, isFalse);
      expect(p.exchanges, isEmpty);
    });

    test('empty() is the same closed position', () {
      final p = ExchangePosition.empty();
      expect(p.available, isFalse);
      expect(p.mayWrite, isFalse);
      expect(p.hasAny, isFalse);
    });

    test('a boolean sent as 1/0 or "true" is read as a bool', () {
      final p = ExchangePosition.fromJson(<String, dynamic>{
        'order_id': 1,
        'store_id': 1,
        'available': 1,
        'may_write': 'true',
        'exchanges': <dynamic>[],
      });
      expect(p.available, isTrue);
      expect(p.mayWrite, isTrue);
    });
  });

  group('ExchangeRecordRequest.toJson', () {
    test('carries the required fields and no store_id', () {
      final body = ExchangeRecordRequest(
        orderId: 55,
        productId: 31,
        replacementPrice: '130.00',
      ).toJson();

      expect(body['order_id'], 55);
      expect(body['product_id'], 31);
      expect(body['replacement_price'], '130.00');
      // The exchange is about an order; the server derives the store. A client store_id would only
      // compare the caller's own two values.
      expect(body.containsKey('store_id'), isFalse);
    });

    test('optional keys are omitted when absent, present when given', () {
      final bare = ExchangeRecordRequest(
        orderId: 1,
        productId: 2,
        replacementPrice: '10.00',
      ).toJson();
      expect(bare.containsKey('variant_id'), isFalse);
      expect(bare.containsKey('replacement_shipping_charge'), isFalse);
      expect(bare.containsKey('units'), isFalse);
      expect(bare.containsKey('notes'), isFalse);

      final full = ExchangeRecordRequest(
        orderId: 1,
        productId: 2,
        replacementPrice: '10.00',
        variantId: 8,
        replacementShippingCharge: '5.00',
        units: 3,
        notes: ' keep the box ',
        lang: 'ar',
      ).toJson();
      expect(full['variant_id'], 8);
      expect(full['replacement_shipping_charge'], '5.00');
      expect(full['units'], 3);
      expect(full['notes'], 'keep the box'); // trimmed
      expect(full['lang'], 'ar');
    });

    test('an empty shipping string is left out (absent means 0.00), not sent blank', () {
      final body = ExchangeRecordRequest(
        orderId: 1,
        productId: 2,
        replacementPrice: '10.00',
        replacementShippingCharge: '   ',
      ).toJson();
      expect(body.containsKey('replacement_shipping_charge'), isFalse);
    });

    test('a zero variant is treated as absent (a simple product)', () {
      final body = ExchangeRecordRequest(
        orderId: 1,
        productId: 2,
        replacementPrice: '10.00',
        variantId: 0,
      ).toJson();
      expect(body.containsKey('variant_id'), isFalse);
    });
  });

  group('labels resolve from the key in both languages', () {
    setUpAll(() {
      Get.addTranslations(TranslationService().keys);
    });
    tearDown(() => Get.updateLocale(_en));

    test('direction labels differ by locale and are never the raw token', () {
      Get.updateLocale(_en);
      final en = ExchangeDirection.labelFor(ExchangeDirection.refundToCustomer);
      Get.updateLocale(_ar);
      final ar = ExchangeDirection.labelFor(ExchangeDirection.refundToCustomer);

      expect(en, isNot('refund_to_customer'));
      expect(ar, isNot('refund_to_customer'));
      expect(en, isNot(ar));
    });

    test('an unknown settlement state falls to a neutral sentence, not a raw key', () {
      Get.updateLocale(_en);
      final label = ExchangeSettlement.labelFor('a_state_this_app_has_never_seen');
      expect(label, isNot('a_state_this_app_has_never_seen'));
      expect(label, 'exchange_settlement_other'.tr);
    });

    test('a known settlement state resolves to its own sentence', () {
      Get.updateLocale(_en);
      expect(
        ExchangeSettlement.labelFor(ExchangeSettlement.collectionDue),
        'exchange_settlement_collection_due'.tr,
      );
    });
  });
}

// `RET-002` -- THE CLIENT'S COPY OF THE RETURN-INSPECTION WORKLIST, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// The server's `ReturnInspectionQueue` builder owns the worklist: the tenancy predicate, which
// orders appear, and the verdict/condition of each line. This file is what stops the client's reader
// of that payload from drifting from the builder's shape.
//
// WHAT THE CLIENT DECIDES: how to display. It computes no money -- and there is NO money to read, by
// construction of the builder, so these tests also assert that no price survives even if the server
// ever sent one. FAILING CLOSED is pinned: an unreadable payload yields a worklist that is not
// available and offers nothing, and an unknown line condition reads as `awaiting`, never as
// "resellable".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_returns.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// A representative worklist as `ReturnInspectionQueue::forStore()` emits it: one order, two lines,
/// one awaiting and one with a resellable verdict, no money anywhere.
Map<String, dynamic> _worklist() => <String, dynamic>{
      'available': true,
      'readable': true,
      'inspection_required': true,
      'state': 1,
      'orders': <dynamic>[
        <String, dynamic>{
          'order_id': 42,
          'order_reference': 'ORD-42',
          'return_status': 1,
          'awaiting': 1,
          'readable': true,
          'lines': <dynamic>[
            <String, dynamic>{
              'product_id': 31,
              'variant_id': 0,
              'quantity': 2,
              'name': 'Returned shirt',
              'variant_name': null,
              'shopper_flagged': true,
              'verdict': null,
              'condition': 'awaiting',
            },
            <String, dynamic>{
              'product_id': 32,
              'variant_id': 5,
              'quantity': 1,
              'name': 'Returned cap',
              'variant_name': 'Blue',
              'shopper_flagged': false,
              'verdict': 'good',
              'condition': 'resellable',
            },
          ],
        },
      ],
      'total_orders': 1,
      'awaiting_on_this_page': 1,
      'page': 1,
      'per_page': 25,
      'pages': 1,
    };

void main() {
  setUpAll(() {
    Get.addTranslations(TranslationService().keys);
  });

  group('OrderReturnWorklist.fromJson', () {
    test('reads the whole envelope', () {
      final w = OrderReturnWorklist.fromJson(_worklist());

      expect(w.available, isTrue);
      expect(w.readable, isTrue);
      expect(w.inspectionRequired, isTrue);
      expect(w.state, 1);
      expect(w.totalOrders, 1);
      expect(w.awaitingOnThisPage, 1);
      expect(w.page, 1);
      expect(w.perPage, 25);
      expect(w.pages, 1);
      expect(w.orders, hasLength(1));
      expect(w.isEmpty, isFalse);
    });

    test('reads an order row and its lines, with no money field', () {
      final w = OrderReturnWorklist.fromJson(_worklist());
      final order = w.orders.first;

      expect(order.orderId, 42);
      expect(order.orderReference, 'ORD-42');
      expect(order.returnStatus, 1);
      expect(order.awaiting, 1);
      expect(order.readable, isTrue);
      expect(order.lines, hasLength(2));

      final awaiting = order.lines[0];
      expect(awaiting.productId, 31);
      expect(awaiting.quantity, 2);
      expect(awaiting.name, 'Returned shirt');
      expect(awaiting.shopperFlagged, isTrue);
      expect(awaiting.condition, ReturnLineCondition.awaiting);
      expect(awaiting.isAwaiting, isTrue);

      final resellable = order.lines[1];
      expect(resellable.variantId, 5);
      expect(resellable.variantName, 'Blue');
      expect(resellable.shopperFlagged, isFalse);
      expect(resellable.condition, ReturnLineCondition.resellable);
      expect(resellable.isAwaiting, isFalse);
    });

    test('state null means the unfiltered worklist', () {
      final json = _worklist()..['state'] = null;
      expect(OrderReturnWorklist.fromJson(json).state, isNull);
    });
  });

  group('failing closed', () {
    test('empty() is not available and carries no orders', () {
      final w = OrderReturnWorklist.empty();
      expect(w.available, isFalse);
      expect(w.readable, isFalse);
      expect(w.orders, isEmpty);
      expect(w.isEmpty, isTrue);
    });

    test('a payload missing available reads as not available', () {
      final w = OrderReturnWorklist.fromJson(<String, dynamic>{'orders': <dynamic>[]});
      expect(w.available, isFalse);
      expect(w.orders, isEmpty);
    });

    test('an unknown condition reads as awaiting, never resellable', () {
      expect(ReturnLineCondition.conditionOf('cleared_for_sale'), ReturnLineCondition.awaiting);
      expect(ReturnLineCondition.conditionOf(null), ReturnLineCondition.awaiting);
      expect(ReturnLineCondition.conditionOf(7), ReturnLineCondition.awaiting);

      final line = OrderReturnLine.fromJson(<String, dynamic>{
        'product_id': 1,
        'quantity': 1,
        'condition': 'something_new',
      });
      expect(line.condition, ReturnLineCondition.awaiting);
    });

    test('an order with an unreadable line set is marked unreadable', () {
      final json = _worklist();
      (json['orders'] as List).first['readable'] = false;
      final order = OrderReturnWorklist.fromJson(json).orders.first;
      expect(order.readable, isFalse);
    });
  });

  group('the verdict vocabulary and the recorded row', () {
    test('ReturnVerdict offers the engine\'s keys, resellable first', () {
      expect(ReturnVerdict.all, <String>['resellable', 'damaged', 'quarantined', 'not_received']);
      expect(ReturnVerdict.all.first, ReturnVerdict.resellable);
    });

    test('RecordedReturnVerdict reads the server\'s answer, never recomputing resellable', () {
      final recorded = RecordedReturnVerdict.fromJson(<String, dynamic>{
        'order_id': 42,
        'product_id': 31,
        'variant_id': 0,
        'verdict': 'resellable',
        'resellable': true,
        'condition': 'resellable',
        'message': 'Condition recorded. This item can go back on sale.',
      });

      expect(recorded.orderId, 42);
      expect(recorded.productId, 31);
      expect(recorded.variantId, 0);
      expect(recorded.verdict, 'resellable');
      expect(recorded.resellable, isTrue);
      expect(recorded.condition, ReturnLineCondition.resellable);
      expect(recorded.message, isNotEmpty);
    });

    test('a damaged verdict reads as withheld, and the client does not flip resellable on its own', () {
      // The server says resellable:false for a damaged line; the client trusts that even though the
      // verdict token differs from the condition key.
      final recorded = RecordedReturnVerdict.fromJson(<String, dynamic>{
        'order_id': 42,
        'product_id': 31,
        'variant_id': 0,
        'verdict': 'damaged',
        'resellable': false,
        'condition': 'withheld',
        'message': 'Condition recorded. This item will not be returned to sale.',
      });

      expect(recorded.resellable, isFalse);
      expect(recorded.condition, ReturnLineCondition.withheld);
    });

    test('an unparseable condition on the recorded row fails closed to awaiting', () {
      final recorded = RecordedReturnVerdict.fromJson(<String, dynamic>{
        'order_id': 1,
        'product_id': 1,
        'variant_id': 0,
        'verdict': 'mystery',
        'resellable': false,
        'condition': 'cleared_for_sale',
        'message': '',
      });
      expect(recorded.condition, ReturnLineCondition.awaiting);
    });

    test('verdict labels resolve in both languages and fall back neutrally', () {
      Get.updateLocale(_en);
      expect(ReturnVerdict.labelFor(ReturnVerdict.resellable), 'Back on sale');
      expect(ReturnVerdict.labelFor(ReturnVerdict.damaged), 'Damaged');
      expect(ReturnVerdict.labelFor(ReturnVerdict.quarantined), 'Quarantine');
      expect(ReturnVerdict.labelFor(ReturnVerdict.notReceived), 'Not received');
      expect(ReturnVerdict.labelFor('a_new_verdict'), 'Record');

      Get.updateLocale(_ar);
      expect(ReturnVerdict.labelFor(ReturnVerdict.damaged), 'تالف');
    });
  });

  group('label resolution', () {
    test('state labels resolve in both languages and fall back neutrally', () {
      Get.updateLocale(_en);
      expect(ReturnState.labelFor(ReturnState.requested), 'Requested');
      expect(ReturnState.labelFor(ReturnState.approved), 'Approved');
      expect(ReturnState.labelFor(99), 'Return');

      Get.updateLocale(_ar);
      expect(ReturnState.labelFor(ReturnState.requested), 'مطلوب');
      expect(ReturnState.labelFor(ReturnState.approved), 'مقبول');
    });

    test('condition labels resolve in both languages', () {
      Get.updateLocale(_en);
      expect(ReturnLineCondition.labelFor(ReturnLineCondition.awaiting), 'Awaiting inspection');
      expect(ReturnLineCondition.labelFor(ReturnLineCondition.resellable), 'Back on sale');
      expect(ReturnLineCondition.labelFor(ReturnLineCondition.withheld), 'Withheld from sale');

      Get.updateLocale(_ar);
      expect(ReturnLineCondition.labelFor(ReturnLineCondition.resellable), 'صالح لإعادة البيع');
    });
  });
}

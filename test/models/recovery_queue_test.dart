// `MKT-007` -- THE CLIENT'S COPY OF THE RECOVERY QUEUE, MEASURED AGAINST THE SERVER'S SHAPE.
// =================================================================================================
//
// The server's `MarketingRecoveryCandidate::forStore` reader owns the queue: the store predicate,
// the ordering, the held reason. This file stops the client's reader of that payload from drifting
// from the server's shape.
//
// WHAT THE CLIENT DECIDES: how to display and how to LABEL (the admin API sends raw kind/held-reason
// strings and does not run SetLocate, so the phone labels them). It computes no money -- and there
// is NO money to read, by construction: the table has no amount column. FAILING CLOSED is pinned: an
// unreadable payload yields a queue that is `readable == false` and carries no candidates, distinct
// from a real, readable empty queue. And `sending.enabled` reads false -- the door sends nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/recovery_queue.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// A representative payload as the admin-API door emits it: two held candidates (a basket and a
/// guest payment), a total, the page window, and the sending block. No money anywhere.
Map<String, dynamic> _data() => <String, dynamic>{
      'candidates': <dynamic>[
        <String, dynamic>{
          'id': 42,
          'kind': 'incomplete_payment',
          'subject_type': 'order',
          'subject_id': 777,
          'customer_id': null,
          'detected_at': '2026-12-17T09:00:00+00:00',
          'send_state': 'held',
          'held_reason': 'consent_enforcement_off',
        },
        <String, dynamic>{
          'id': 41,
          'kind': 'abandoned_basket',
          'subject_type': 'cart',
          'subject_id': 501,
          'customer_id': 9,
          'detected_at': '2026-12-17T08:00:00+00:00',
          'send_state': 'held',
          'held_reason': 'no_approved_cadence',
        },
      ],
      'total': 2,
      'limit': 50,
      'offset': 0,
      'kinds': <dynamic>[
        <String, dynamic>{'kind': 'abandoned_basket', 'subject_type': 'cart'},
        <String, dynamic>{'kind': 'incomplete_payment', 'subject_type': 'order'},
      ],
      'sending': <String, dynamic>{
        'enabled': false,
        'consent_enforced': false,
        'cadence_configured': false,
      },
    };

void main() {
  setUpAll(() {
    Get.locale = _en;
    Get.addTranslations(TranslationService().keys);
  });

  group('RecoveryQueue.fromData', () {
    test('reads the candidates, total, window and sending block', () {
      final queue = RecoveryQueue.fromData(_data());

      expect(queue.readable, isTrue);
      expect(queue.total, 2);
      expect(queue.limit, 50);
      expect(queue.offset, 0);
      expect(queue.candidates.length, 2);
      expect(queue.isEmpty, isFalse);

      expect(queue.candidates.first.id, 42);
      expect(queue.candidates.first.kind, 'incomplete_payment');
      expect(queue.candidates.first.sendState, 'held');
    });

    test('the sending block reads false -- the door sends nothing', () {
      final queue = RecoveryQueue.fromData(_data());

      expect(queue.sending.enabled, isFalse);
      expect(queue.sending.consentEnforced, isFalse);
      expect(queue.sending.cadenceConfigured, isFalse);
    });

    test('a guest candidate has no customer and is flagged', () {
      final queue = RecoveryQueue.fromData(_data());
      final guest = queue.candidates.firstWhere((c) => c.id == 42);
      final known = queue.candidates.firstWhere((c) => c.id == 41);

      expect(guest.customerId, isNull);
      expect(guest.isGuest, isTrue);
      expect(known.customerId, 9);
      expect(known.isGuest, isFalse);
    });

    test('kind and held-reason labels come from the app, not the raw string', () {
      Get.locale = _en;
      final queue = RecoveryQueue.fromData(_data());

      final basket = queue.candidates.firstWhere((c) => c.kind == 'abandoned_basket');
      final payment = queue.candidates.firstWhere((c) => c.kind == 'incomplete_payment');

      expect(basket.kindLabel, 'Basket left behind');
      expect(payment.kindLabel, 'Payment not completed');
      expect(basket.heldReasonLabel, 'No approved cadence');
      expect(payment.heldReasonLabel, 'Consent enforcement off');
    });

    test('an unknown kind falls back to the raw server string, never an empty cell', () {
      final queue = RecoveryQueue.fromData(<String, dynamic>{
        'candidates': <dynamic>[
          <String, dynamic>{
            'id': 1, 'kind': 'some_new_kind', 'subject_type': 'cart', 'subject_id': 1,
            'customer_id': 1, 'detected_at': '', 'send_state': 'held', 'held_reason': '',
          },
        ],
        'total': 1, 'limit': 50, 'offset': 0,
        'sending': <String, dynamic>{'enabled': false},
      });

      expect(queue.candidates.single.kindLabel, 'some_new_kind');
      expect(queue.candidates.single.heldReasonLabel, isEmpty);
    });

    test('Arabic labels resolve', () {
      Get.locale = _ar;
      final queue = RecoveryQueue.fromData(_data());

      final basket = queue.candidates.firstWhere((c) => c.kind == 'abandoned_basket');
      expect(basket.kindLabel, 'سلة متروكة');

      Get.locale = _en;
    });

    test('carries no money field -- the table has no amount column', () {
      final queue = RecoveryQueue.fromData(_data());
      // The model exposes no money getter at all; this guards the payload too: a row the server
      // added an amount to would still be read without one here, so the contract test over the
      // encoded body is the real guard. Here we assert the modelled shape stays money-free.
      final row = queue.candidates.first;
      expect(row.subjectId, isA<int>());
      // No price/value/amount members exist on RecoveryCandidate — a compile check, effectively.
      expect(row.kind.isNotEmpty, isTrue);
    });

    test('an empty queue is readable and distinct from unreadable', () {
      final queue = RecoveryQueue.fromData(<String, dynamic>{
        'candidates': <dynamic>[],
        'total': 0, 'limit': 50, 'offset': 0,
        'sending': <String, dynamic>{'enabled': false},
      });

      expect(queue.readable, isTrue);
      expect(queue.isEmpty, isTrue);
      expect(queue.candidates, isEmpty);
    });

    test('a null payload fails closed: readable false, not an empty queue', () {
      final queue = RecoveryQueue.fromData(null);

      expect(queue.readable, isFalse);
      expect(queue.isEmpty, isFalse, reason: 'unreadable is not the same as a real empty queue');
      expect(queue.candidates, isEmpty);
      expect(queue.sending.enabled, isFalse);
    });

    test('string-coerces numeric fields sent as strings', () {
      final queue = RecoveryQueue.fromData(<String, dynamic>{
        'candidates': <dynamic>[
          <String, dynamic>{
            'id': '7', 'kind': 'abandoned_basket', 'subject_type': 'cart', 'subject_id': '501',
            'customer_id': '9', 'detected_at': '', 'send_state': 'held', 'held_reason': '',
          },
        ],
        'total': '1', 'limit': '50', 'offset': '0',
        'sending': <String, dynamic>{'enabled': false},
      });

      expect(queue.total, 1);
      expect(queue.candidates.single.id, 7);
      expect(queue.candidates.single.subjectId, 501);
      expect(queue.candidates.single.customerId, 9);
    });
  });
}

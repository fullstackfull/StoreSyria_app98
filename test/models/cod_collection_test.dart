// `P04-FL-03` / `J57` -- THE COD CASH-COLLECTION REQUEST BODY AND ITS OUTCOME.
//
// WHY THE BODY IS TESTED AT ALL, when it is six keys. Two reasons, and the second is the one that
// earns a file:
//
//   * THE SHAPE IS PROVISIONAL. Repo A's `Api\CodCollectionRecordingController` is under review and
//     `collector_id` / `collector_type` are specifically what the reviewer is examining (`J410`
//     option D). `CodCollectionRequest.toJson()` is the single place this app spells the body, so a
//     contract change is one edit -- and these tests are what say whether that edit was complete.
//   * **THERE MUST BE NO `store_id`.** The server derives the store from the ORDER row after
//     `OrderPolicy::recordCashCollection` has authorised the caller, and CLAUDE.md records four
//     separate defects produced by a tenant predicate built from a caller-supplied `store_id`.
//     Sending one would be ignored at best and would invite the server to trust it at worst, so its
//     ABSENCE is asserted rather than left to a reader to notice.
//
// AND THE OUTCOME FAILS CLOSED ON `settles`, which is owner ruling `J270` verbatim: *"An
// unconfirmed collection may remain pending, but must not be represented as settled."* A response
// whose `settles` cannot be read must therefore read as PENDING, never as settled -- so the default
// is the restrictive one and both directions are asserted.

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/cod_collection.dart';

void main() {
  group('the request body', () {
    CodCollectionRequest request({
      int orderId = 41,
      String collectorType = CodCollector.merchant,
      int collectorId = 7,
      String amount = '150.00',
      String evidence = 'Receipt 88213',
    }) {
      return CodCollectionRequest(
        orderId: orderId,
        collectorType: collectorType,
        collectorId: collectorId,
        amount: amount,
        collectedAt: DateTime.parse('2026-12-05T14:30:00Z').toUtc(),
        evidence: evidence,
      );
    }

    test('it carries exactly the six keys the endpoint accepts', () {
      expect(
        request().toJson().keys.toSet(),
        <String>{
          'order_id',
          'collector_type',
          'collector_id',
          'amount',
          'collected_at',
          'evidence',
        },
      );
    });

    test('and NOT store_id -- the server derives the store from the order', () {
      expect(request().toJson().containsKey('store_id'), isFalse);
      expect(request().toJson().containsKey('recorded_by'), isFalse);
      expect(request().toJson().containsKey('recorded_by_type'), isFalse);
    });

    test('order_id goes on the wire as a number, because the server casts it', () {
      // `order_id => required|integer|min:1`, then `(int) $request->input(...)`.
      expect(request().toJson()['order_id'], isA<int>());
      expect(request().toJson()['order_id'], 41);
    });

    test('collector_id goes as a number too, and is never pre-cast text', () {
      // The server leaves it UNCAST and judges it with FILTER_VALIDATE_INT, which
      // rejects `7abc` and an array. A JSON integer cannot be either.
      expect(request(collectorId: 12).toJson()['collector_id'], 12);
      expect(request().toJson()['collector_id'], isA<int>());
    });

    test('the amount is sent as the merchant typed it, not reformatted', () {
      // `is_numeric()` then `(float)`, compared against the order total with a
      // tolerance. Re-rounding money in the client would be this app inventing a
      // figure; the server is the one that decides whether it settles.
      expect(request(amount: '150.00').toJson()['amount'], '150.00');
      expect(request(amount: '150.5').toJson()['amount'], '150.5');
    });

    test('collected_at carries its UTC offset, so the server cannot guess wrong',
        () {
      // The server normalises with `strtotime()` and writes
      // `date('Y-m-d H:i:s', ...)` in the APPLICATION timezone, which defaults to
      // UTC. A bare local wall clock would therefore be read as UTC and a Damascus
      // collection would be stored three hours late. An offset removes the guess.
      final String sent = request().toJson()['collected_at'] as String;

      expect(sent, startsWith('2026-12-05T14:30:00'));
      expect(
        sent,
        matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(Z|[+-]\d{2}:\d{2})$')),
        reason: 'strtotime() honours an ISO-8601 offset; it cannot honour one '
            'that is not there.',
      );
    });

    test('a local time keeps its own offset rather than being shifted', () {
      final DateTime local = DateTime.parse('2026-12-05T14:30:00Z').toLocal();
      final String sent = CodCollectionRequest(
        orderId: 1,
        collectorType: CodCollector.courier,
        collectorId: 3,
        amount: '1',
        collectedAt: local,
        evidence: '1',
      ).toJson()['collected_at'] as String;

      expect(DateTime.parse(sent).toUtc(), local.toUtc());
    });

    test('evidence is trimmed but otherwise untouched', () {
      // The server's floor is a run of digits whose LENGTH is store configuration,
      // so the client must not second-guess it -- it only avoids posting
      // whitespace that `ConvertEmptyStringsToNull` would turn into a null.
      expect(
        request(evidence: '  Waybill 4471  ').toJson()['evidence'],
        'Waybill 4471',
      );
    });

    test('the collector vocabulary is the server\'s three and no more', () {
      expect(
        CodCollector.all,
        <String>['merchant', 'courier', 'delivery_company'],
        reason: 'CodCollectionService::COLLECTOR_TYPES. A fourth value is a '
            'mistake, not a new kind of collector.',
      );
    });
  });

  // ARABIC-INDIC DIGITS. An Arabic keyboard emits U+0660..U+0669, and `is_numeric`
  // answers FALSE for them -- so a merchant typing the amount in Arabic was refused
  // with a message about a number they can see on their own screen.
  group('the amount a bilingual keyboard really produces', () {
    test('Arabic-Indic digits reach the wire as ASCII', () {
      expect(CodCollectionRequest.asciiDigits('١٥٠'), '150');
      expect(
        CodCollectionRequest.asciiDigits('١٥٠.٥٠'),
        '150.50',
      );
    });

    test('and the whole body is normalised, not just the helper', () {
      final body = CodCollectionRequest(
        orderId: 1,
        collectorType: CodCollector.merchant,
        collectorId: 1,
        amount: '٢٠٠',
        collectedAt: DateTime.utc(2026, 12, 5),
        evidence: 'x1',
      ).toJson();

      expect(body['amount'], '200');
    });

    test('ASCII is left exactly as it is', () {
      expect(CodCollectionRequest.asciiDigits('150.00'), '150.00');
      expect(CodCollectionRequest.asciiDigits(''), '');
    });

    test('and a non-digit character is not silently removed', () {
      // Dropping it would make `is_numeric` pass on a value the merchant did not
      // type. The server refuses and names the field instead.
      expect(CodCollectionRequest.asciiDigits('1,5'), '1,5');
    });
  });

  group('the outcome, and `J270`\'s pending state', () {
    Map<String, dynamic> response({
      Object? settles,
      Object? reason,
      String paymentStatus = 'Unpaid',
    }) {
      return <String, dynamic>{
        'status': 1,
        'message': 'The cash collection has been recorded.',
        'data': <String, dynamic>{
          'order_id': 41,
          'product_order_id': '#1041',
          'payment_status': paymentStatus,
          'settles': settles,
          'settlement_pending_reason': reason,
        },
      };
    }

    test('a merchant collection that settles reads as settled', () {
      final outcome = CodCollectionOutcome.fromResponse(response(settles: true));

      expect(outcome.settles, isTrue);
      expect(outcome.pendingReason, isNull);
      expect(outcome.orderId, 41);
      expect(outcome.productOrderId, '#1041');
      expect(outcome.paymentStatus, 'Unpaid');
    });

    test('a courier collection the courier has not confirmed reads as PENDING',
        () {
      final outcome = CodCollectionOutcome.fromResponse(
        response(
          settles: false,
          reason: 'a courier collection must be confirmed by that courier, and '
              'this event was entered by somebody else',
        ),
      );

      expect(outcome.settles, isFalse);
      expect(outcome.pendingReason, isNotNull);
    });

    test('an absent `settles` reads as PENDING, never as settled', () {
      // `J270`: *"An unconfirmed collection may remain pending, but must not be
      // represented as settled."* So the unreadable case takes the restrictive
      // side. This is the opposite default from `apiRefused`, deliberately: there,
      // absence must not start refusing working screens; here, absence must not
      // claim money has settled.
      expect(
        CodCollectionOutcome.fromResponse(
          <String, dynamic>{'status': 1, 'data': <String, dynamic>{}},
        ).settles,
        isFalse,
      );
      expect(CodCollectionOutcome.fromResponse(null).settles, isFalse);
      expect(CodCollectionOutcome.fromResponse('ok').settles, isFalse);
      expect(CodCollectionOutcome.fromResponse(response()).settles, isFalse);
    });

    test('and so does an unrecognised one', () {
      expect(
        CodCollectionOutcome.fromResponse(response(settles: 'maybe')).settles,
        isFalse,
      );
    });

    test('the string and numeric spellings of true are still true', () {
      // Laravel casts a bool to `true`/`false` in JSON, but a `'1'` from a
      // re-encoded payload must not be read as pending.
      expect(CodCollectionOutcome.fromResponse(response(settles: 1)).settles, isTrue);
      expect(
        CodCollectionOutcome.fromResponse(response(settles: 'true')).settles,
        isTrue,
      );
    });

    test('a blank pending reason is null, not an empty sentence', () {
      expect(
        CodCollectionOutcome.fromResponse(
          response(settles: false, reason: '   '),
        ).pendingReason,
        isNull,
      );
    });
  });
}

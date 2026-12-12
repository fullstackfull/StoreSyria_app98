import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/cod_collection.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';

/// `P04-FL-03` -- THE AUTHORITATIVE COD COLLECTION STATE, READ OFF THE ORDER-DETAIL PAYLOAD.
/// =================================================================================================
///
/// The owner approved the server half on 2026-12-05: *"Expose the authoritative COD collection state
/// through the existing authorized order-detail endpoint. ... A merchant must be able to reopen an
/// order and see its actual recorded collection status. Distinguish pending evidence, verified
/// collection and settlement where applicable."*
///
/// `response_keys_read_test.dart` asserts that the ten keys are PARSED and published as a
/// cross-repository dependency. This file asserts what the parsed values MEAN -- the state
/// vocabulary, the fail-closed directions, and the three derived questions the UI branches on.
/// Separated for the reason `cod_collection_test.dart` is separate from the screen test: a defect in
/// what `settles` defaults to would otherwise be reported as a widget failure.
///
/// THE FAIL-CLOSED DIRECTIONS ARE THE POINT, and they are owner ruling `J270` verbatim: *"An
/// unconfirmed collection may remain pending, but must not be represented as settled."* So every
/// absence here must read as LESS than the truth, never more.
void main() {
  Map<String, dynamic> payload([Map<String, dynamic> overrides = const {}]) => <String, dynamic>{
        'cod_collection_state': 'collection_verified',
        'cod_collection_state_label': 'Recorded and confirmed',
        'cod_collection_recording_available': true,
        'cod_collection_settles': true,
        'cod_collection_settlement_pending_reason': null,
        'cod_collection_amount': '250.00',
        'cod_collection_collected_at': '2026-12-01 09:00:00',
        'cod_collector_type': 'merchant',
        'cod_collector_type_label': 'The store',
        'cod_collector_attribution': 'reported',
        ...overrides,
      };

  group('the state vocabulary is the server\'s', () {
    /// TRANSCRIBED, SO IT IS PINNED. No endpoint publishes the vocabulary, so these six strings are
    /// a copy of the server's `App\Support\Orders\CodCollectionState` constants. A copy nothing
    /// checks is the duplicated-figure hazard both repositories record; this is the check.
    test('six states, exactly, and no more', () {
      expect(CodCollectionStates.all, <String>[
        'not_applicable',
        'unavailable',
        'awaiting_collection',
        'pending_confirmation',
        'collection_verified',
        'settled',
      ]);
    });

    test('every state has a merchant-facing label and none falls through to a raw key', () {
      for (final state in CodCollectionStates.all) {
        final label = CodCollectionStates.labelFor(state);

        expect(label.trim(), isNotEmpty, reason: '$state has no label');
        expect(label, isNot(state),
            reason: '$state printed its own raw key, so a translation key is missing');
      }
    });

    /// A SEVENTH STATE MAKES THIS APP QUIETER, NOT WRONGER. An unrecognised value is read as
    /// `not_applicable`, which claims nothing about cash -- rather than as "awaiting collection",
    /// which would print a cash prompt on an order the server said something else about.
    test('an unrecognised state reads as not applicable, which claims nothing', () {
      final cod = CodCollectionState.fromOrderDetail(
        payload(<String, dynamic>{'cod_collection_state': 'a_state_from_2027'}),
      );

      expect(cod.state, CodCollectionStates.notApplicable);
      expect(cod.isApplicable, isFalse);
      expect(cod.isRecorded, isFalse);
      expect(cod.needsRecording, isFalse);
    });

    test('a payload with no cod keys at all is not applicable rather than awaiting', () {
      final cod = CodCollectionState.fromOrderDetail(<String, dynamic>{'id': 1});

      expect(cod.state, CodCollectionStates.notApplicable,
          reason: 'an older server sends none of these keys, and silence must not be read as '
              '"this order is awaiting a cash collection"');
      expect(cod.settles, isFalse);
      expect(cod.recordingAvailable, isFalse);
      expect(cod.collectorType, isNull);
    });
  });

  group('the three states the owner names are distinguishable', () {
    test('pending evidence: awaiting collection, with the door open', () {
      final cod = CodCollectionState.fromOrderDetail(payload(<String, dynamic>{
        'cod_collection_state': 'awaiting_collection',
        'cod_collection_settles': false,
        'cod_collection_amount': null,
        'cod_collector_type': null,
        'cod_collector_attribution': null,
      }));

      expect(cod.isApplicable, isTrue);
      expect(cod.isRecorded, isFalse);
      expect(cod.needsRecording, isTrue);
    });

    test('verified collection: recorded, settling, and not yet settled', () {
      final cod = CodCollectionState.fromOrderDetail(payload());

      expect(cod.isRecorded, isTrue);
      expect(cod.settles, isTrue);
      expect(cod.state, CodCollectionStates.collectionVerified);
      expect(cod.needsRecording, isFalse,
          reason: 'the merchant would be prompted to record a collection that already exists');
    });

    test('settlement: a distinct state from a verified collection', () {
      final cod = CodCollectionState.fromOrderDetail(
        payload(<String, dynamic>{'cod_collection_state': 'settled'}),
      );

      expect(cod.state, CodCollectionStates.settled);
      expect(cod.isRecorded, isTrue);
      expect(CodCollectionStates.labelFor(CodCollectionStates.settled),
          isNot(CodCollectionStates.labelFor(CodCollectionStates.collectionVerified)),
          reason: 'recording a collection is deliberately not a settlement (owner decision '
              '`D-06`), so the two must not print the same sentence -- the merchant\'s remaining '
              'action differs');
    });

    /// WHERE THE SERVER'S MIGRATION HAS NOT RUN, and that is NOT "awaiting collection": there is no
    /// door to record one, so prompting the merchant would move a closure-by-disablement into the
    /// client. `needsRecording` is the field that carries the difference.
    test('unavailable: recorded nothing, and must not be prompted for', () {
      final cod = CodCollectionState.fromOrderDetail(payload(<String, dynamic>{
        'cod_collection_state': 'unavailable',
        'cod_collection_recording_available': false,
        'cod_collection_settles': false,
      }));

      expect(cod.isApplicable, isTrue, reason: 'it IS a cash-on-delivery order');
      expect(cod.isRecorded, isFalse);
      expect(cod.needsRecording, isFalse,
          reason: 'the merchant was told to record a collection in an app whose server has '
              'nowhere to put one');
    });
  });

  group('it fails closed, which is owner ruling `J270`', () {
    test('an absent `settles` reads as pending, never as settled', () {
      expect(
        CodCollectionState.fromOrderDetail(
          payload(<String, dynamic>{'cod_collection_settles': null}),
        ).settles,
        isFalse,
      );
    });

    test('and an unrecognised one', () {
      expect(
        CodCollectionState.fromOrderDetail(
          payload(<String, dynamic>{'cod_collection_settles': 'perhaps'}),
        ).settles,
        isFalse,
      );
    });

    test('the string and numeric spellings of true are still true', () {
      for (final value in <dynamic>[true, 1, '1', 'true', 'TRUE']) {
        expect(
          CodCollectionState.fromOrderDetail(
            payload(<String, dynamic>{'cod_collection_settles': value}),
          ).settles,
          isTrue,
          reason: '$value was read as pending, so a settled collection reads as unsettled',
        );
      }
    });

    /// AN EMPTY SENTENCE IS WORSE THAN NO SENTENCE: the tile draws the reason row behind this
    /// value, so `""` would paint an empty line a merchant cannot interpret.
    test('a blank pending reason, amount or collector is null rather than an empty string', () {
      final cod = CodCollectionState.fromOrderDetail(payload(<String, dynamic>{
        'cod_collection_settlement_pending_reason': '   ',
        'cod_collection_amount': '',
        'cod_collector_type': '  ',
        'cod_collector_attribution': '',
      }));

      expect(cod.settlementPendingReason, isNull);
      expect(cod.amount, isNull);
      expect(cod.collectorType, isNull);
      expect(cod.collectorAttribution, isNull);
    });
  });

  group('`J410` -- whose word the collector type is', () {
    /// The server's register names the residual this exists for: *"a merchant whose courier took
    /// the cash can still record it as a `merchant` collection ... so the cost is the accuracy of
    /// the collector-liability trail."* Nothing can detect the mislabelling; the PROVENANCE of the
    /// label is a fact the platform holds, and these two labels are how a merchant sees it.
    test('a derived type and a claimed one get different sentences', () {
      final confirmed =
          CodCollectionAttribution.labelFor(CodCollectionAttribution.confirmed);
      final reported =
          CodCollectionAttribution.labelFor(CodCollectionAttribution.reported);

      expect(confirmed, isNotNull);
      expect(reported, isNotNull);
      expect(confirmed, isNot(reported),
          reason: 'a self-attested courier collection would read as a courier confirmation');
    });

    test('an absent or unrecognised attribution has no sentence at all', () {
      expect(CodCollectionAttribution.labelFor(null), isNull);
      expect(CodCollectionAttribution.labelFor('derived_somehow'), isNull,
          reason: 'an unknown provenance must claim nothing rather than claim confirmation');
    });

    test('the parsed value is carried through verbatim in both directions', () {
      for (final value in <String>['confirmed', 'reported']) {
        final cod = CodCollectionState.fromOrderDetail(
          payload(<String, dynamic>{'cod_collector_attribution': value}),
        );

        expect(cod.collectorAttribution, value);
        expect(cod.toJson()['cod_collector_attribution'], value);
      }
    });
  });

  group('the order-detail model carries it, and nothing else moves', () {
    /// NEVER NULL AFTER `fromJson`, so no caller has to null-check a state object whose whole
    /// purpose is to answer "what does the server say". `isApplicable` is the question to ask.
    test('the state is always built, even for an order with no cod keys', () {
      final detail = OrderDetailData.fromJson(<String, dynamic>{'id': 7});

      expect(detail.codCollection, isNotNull);
      expect(detail.codCollection!.isApplicable, isFalse);
    });

    /// THE COMPATIBILITY HALF, IN THIS REPOSITORY. The server's contract test asserts that no
    /// existing key of the payload moves; this asserts the mirror -- that parsing the ten new keys
    /// disturbs none of the fields the screen already reads.
    test('the fields a shipped screen already reads are untouched by the new block', () {
      final base = <String, dynamic>{
        'id': 7,
        'order_id': 'SS-1041',
        'order_status': 4,
        'order_status_text': 'Comfirmed',
        'payment_status': 'Unpaid',
        'paymnet_type': 'cod',
        'final_price': '250.00',
        'currency_symbol': '\u0024',
        'fulfilment_stage': 'packed',
      };

      final without = OrderDetailData.fromJson(Map<String, dynamic>.from(base));
      final with_ = OrderDetailData.fromJson(<String, dynamic>{...base, ...payload()});

      expect(with_.orderId, without.orderId);
      expect(with_.orderStatus, without.orderStatus);
      expect(with_.orderStatusText, without.orderStatusText);
      expect(with_.paymentStatus, without.paymentStatus);
      expect(with_.finalPrice, without.finalPrice);
      expect(with_.fulfilmentStage, without.fulfilmentStage);

      /// AND THE NEW BLOCK REALLY ARRIVED, so the equality above is a control and not a pair of
      /// identically empty models.
      expect(with_.codCollection!.state, CodCollectionStates.collectionVerified);
      expect(without.codCollection!.state, CodCollectionStates.notApplicable);
    });
  });
}

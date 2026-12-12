// ORD-008 -- THE CLIENT'S COPY OF THE FULFILMENT-STAGE VOCABULARY, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// The owner authorised an additive admin API endpoint for the picked and packed stages on
// 2026-11-30, with *"complete the Flutter-side workflow, not merely the endpoint"*. The server owns
// the rules (`app/Support/Orders/FulfilmentStage.php` in repo A: `not_started <-> picked <-> packed`,
// single steps both ways, nothing out of a delivered, cancelled or returned order) and refuses
// anything else by name.
//
// SO WHY DOES THE CLIENT HAVE A COPY AT ALL, AND WHAT IS IT ALLOWED TO DECIDE?
//
// It decides WHICH BUTTONS TO DRAW, and nothing else. The server remains the authority: every
// control posts to the endpoint, and a refusal is shown with the SERVER's own sentence rather than a
// client-side guess. The reason the screen cannot simply be handed a list of targets is measured:
// repo A's `vieworder` payload carries exactly four fulfilment keys and
// `Ord008StagedOrderIsUnchangedForOldClientsContractTest::test_the_added_keys_are_exactly_the_
// declared_four_and_carry_the_stage` asserts that it carries no fifth one, so a `fulfilment_stage_
// targets` key would redden a contract ratchet that exists to keep the detail payload byte-stable
// for installed clients. Deriving three adjacency facts here is the cheaper half of that trade, and
// this file is what stops the derivation drifting: every rule below is asserted against the
// SERVER's own, quoted.
//
// THE DRIFT RISK IS NAMED RATHER THAN HAND-WAVED. If repo A ever adds a fourth stage, this file
// keeps passing and the app simply will not offer it -- which is the safe direction (the server
// refuses what the app should not send, and the app under-offers rather than posting something that
// will be refused). What it must never do is OFFER a step the server refuses, and that is what
// `the targets a screen may offer are the ones the server permits` measures, exhaustively, over all
// three stages x every delivered_status value the column holds.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/fulfilment_stage.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// The server's own machine, transcribed from `App\Support\Orders\FulfilmentStage::refusalFor()`
/// and `FulfilmentStateMachine::FORWARD_ONLY`, so the expectations below are not this file's
/// opinion of the rules.
///
///     1. the target is one of the three            -> refused, unknown stage
///     2. the stored stage is one of the three      -> refused, unknown stage
///     3. the ORDER is not settled (1, 2, 3)        -> refused, order closed
///     4. the move is a move                        -> refused, already at stage
///     5. the move is one step                      -> refused, not adjacent
bool _serverPermits(String from, String to, int orderStatus) {
  const sequence = <String>['not_started', 'picked', 'packed'];

  if (!sequence.contains(to) || !sequence.contains(from)) return false;
  if (const <int>[1, 2, 3].contains(orderStatus)) return false;
  if (from == to) return false;

  return (sequence.indexOf(to) - sequence.indexOf(from)).abs() == 1;
}

void main() {
  group('the vocabulary is the server\'s', () {
    test('the three stage keys are the server\'s literals', () {
      // Byte-for-byte: these strings go on the wire as `stage`, and the server compares them
      // STRICTLY -- `'Picked'`, `'picked '` and `5` are all refused rather than coerced.
      expect(FulfilmentStage.notStarted, 'not_started');
      expect(FulfilmentStage.picked, 'picked');
      expect(FulfilmentStage.packed, 'packed');
      expect(FulfilmentStage.sequence, <String>['not_started', 'picked', 'packed']);
    });

    test('the settled statuses are delivered, cancelled and returned', () {
      // `FulfilmentStateMachine::FORWARD_ONLY` -- the three the server will not move a stage out
      // of. 7 (Partially Paid) and 8 (Pre Order) are deliberately NOT here: they share the column
      // but are not fulfilment states, and the server still accepts a stage change on them.
      expect(FulfilmentStage.settledOrderStatuses, <int>[1, 2, 3]);
    });

    test('a stored value outside the vocabulary reads as unrecognised, not as not_started', () {
      // Default-deny, the same direction the server takes: a row holding something else was
      // written by hand, and guessing which stage a human meant is how a workflow invents a state
      // nobody declared.
      expect(FulfilmentStage.stageOf(null), FulfilmentStage.notStarted);
      expect(FulfilmentStage.stageOf(''), FulfilmentStage.notStarted);
      expect(FulfilmentStage.stageOf('   '), FulfilmentStage.notStarted);
      expect(FulfilmentStage.stageOf('picked'), FulfilmentStage.picked);
      expect(FulfilmentStage.stageOf('packed'), FulfilmentStage.packed);

      for (final junk in <Object?>['Picked', 'picked ', 'picking', 5, true, <String>['picked']]) {
        expect(FulfilmentStage.stageOf(junk), '',
            reason: '$junk must read as unrecognised rather than be coerced to a stage');
      }
    });
  });

  group('the targets a screen may offer are the ones the server permits', () {
    test('exhaustively, over every stage and every delivered_status the column holds', () {
      // 3 stages x 9 statuses = 27 cells, each compared against the transcribed server machine.
      // A sample would not do: the settled set is three values out of nine, so a spot check that
      // happened to pick 0 and 4 would have found nothing.
      for (final from in FulfilmentStage.sequence) {
        for (var status = 0; status <= 8; status++) {
          final offered = FulfilmentStage.targetsFrom(from, status).toSet();

          for (final to in FulfilmentStage.sequence) {
            expect(
              offered.contains(to),
              _serverPermits(from, to, status),
              reason: 'from "$from" with delivered_status $status the screen '
                  '${offered.contains(to) ? 'offers' : 'does not offer'} "$to", and the server '
                  '${_serverPermits(from, to, status) ? 'permits' : 'refuses'} it',
            );
          }
        }
      }
    });

    test('an unrecognised stored stage offers nothing at all', () {
      // The server refuses every move out of a value it cannot read, so a screen that drew a
      // control there would draw one that can only ever answer with a refusal -- which is the
      // `P4-F033` defect (five hand-written status lists, four of whose controls were dead).
      expect(FulfilmentStage.targetsFrom('', 0), isEmpty);
      expect(FulfilmentStage.targetsFrom('Picked', 0), isEmpty);
    });

    test('an absent delivered_status is treated as movable, not as settled', () {
      // `orderStatus` is nullable on `OrderDetailData`. Treating null as settled would hide the
      // whole card on any order whose status did not parse; treating it as movable lets the
      // merchant press the button and the SERVER decide, which is the authority anyway.
      expect(FulfilmentStage.targetsFrom(FulfilmentStage.notStarted, null),
          <String>[FulfilmentStage.picked]);
    });

    test('the forward step comes first, because that is the one a merchant came to press', () {
      // Out of `picked` the sequence order is [not_started, packed], which would draw "Undo
      // picking" ahead of the primary "Mark as packed". Repo A's own card takes this presentation
      // decision for the same reason (`order/partials/fulfilment-stage.blade.php`).
      expect(FulfilmentStage.targetsFrom(FulfilmentStage.picked, 0),
          <String>[FulfilmentStage.packed, FulfilmentStage.notStarted]);
    });
  });

  group('the copy is translated client-side from the KEY', () {
    setUp(() {
      Get.clearTranslations();
      Get.addTranslations(TranslationService().keys);
    });

    tearDown(() => Get.updateLocale(_en));

    test('every stage label resolves in both languages, and they differ', () {
      // WHY CLIENT-SIDE AT ALL, when the server sends `fulfilment_stage_label`: the admin API does
      // not run `SetLocate`, so that string arrives in the APPLICATION default language rather
      // than the merchant's -- the same reason `order_detail_screen` translates `order_status`
      // through `getOrderLabel` instead of printing `order_status_text`. The KEY is stable and
      // locale-independent, so it is the thing to branch on.
      for (final stage in FulfilmentStage.sequence) {
        Get.updateLocale(_en);
        final english = FulfilmentStage.labelFor(stage);

        Get.updateLocale(_ar);
        final arabic = FulfilmentStage.labelFor(stage);

        expect(english, isNot(stage),
            reason: 'GetX returns the KEY when a lookup misses, so "$stage" rendering as itself '
                'means en.dart has no copy for it');
        expect(arabic, isNot(stage), reason: 'ar.dart has no copy for "$stage"');
        expect(arabic, isNot(english),
            reason: '"$stage" renders identically in both languages, which means one map is '
                'falling back to the other');
      }
    });

    test('an unrecognised stage says so rather than rendering a raw key', () {
      Get.updateLocale(_en);
      expect(FulfilmentStage.labelFor('Picked'), isNot('Picked'));
      expect(FulfilmentStage.labelFor('Picked'), isNot(contains('_')));

      Get.updateLocale(_ar);
      expect(FulfilmentStage.labelFor('Picked'), isNot(contains('_')));
    });

    test('each control says what the merchant is doing, in both directions', () {
      // FOUR LABELS FOR THREE TARGETS, matching repo A's card: the direction is what a merchant is
      // doing, so `picked` reads "Mark as picked" going forward and "Reopen the parcel" coming
      // back from `packed`.
      Get.updateLocale(_en);

      final forwardToPicked =
          FulfilmentStage.controlLabelFor(FulfilmentStage.notStarted, FulfilmentStage.picked);
      final backwardToPicked =
          FulfilmentStage.controlLabelFor(FulfilmentStage.packed, FulfilmentStage.picked);

      expect(forwardToPicked, isNot(backwardToPicked),
          reason: 'the same target in opposite directions must not read the same');

      for (final label in <String>[
        forwardToPicked,
        backwardToPicked,
        FulfilmentStage.controlLabelFor(FulfilmentStage.picked, FulfilmentStage.packed),
        FulfilmentStage.controlLabelFor(FulfilmentStage.picked, FulfilmentStage.notStarted),
      ]) {
        expect(label, isNot(contains('_')),
            reason: 'a control label rendered a raw key: "$label"');
      }

      Get.updateLocale(_ar);
      expect(
        FulfilmentStage.controlLabelFor(FulfilmentStage.notStarted, FulfilmentStage.picked),
        isNot(forwardToPicked),
        reason: 'the control label is not translated',
      );
    });
  });
}

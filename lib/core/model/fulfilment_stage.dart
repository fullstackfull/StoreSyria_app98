import 'package:get/get.dart';

/// ORD-008 -- THE PICKED AND PACKED FULFILMENT STAGE, CLIENT SIDE.
/// =================================================================================================
///
/// The owner authorised an additive admin API endpoint for these stages on 2026-11-30, with
/// *"complete the Flutter-side workflow, not merely the endpoint"*. The stage is a SEPARATE
/// dimension from `orders.delivered_status`, not two more values of it: the server never writes
/// `orders` for a stage change, so every installed copy of this app sees the order status it always
/// saw. That is why `statusIds` in `payment_status_bottom_sheet.dart` is deliberately NOT extended
/// with these -- that list writes `delivered_status`, and these are not values of that column.
///
/// WHAT THIS CLASS IS, AND WHAT IT IS NOT
/// --------------------------------------
///
/// It is a PREDICATE over three strings. It touches no network and no state, and it decides exactly
/// one thing: WHICH CONTROLS A SCREEN MAY DRAW. The server is the authority on every actual move --
/// `api/admin/orders/fulfilment-stage` applies `App\Support\Orders\FulfilmentStage::refusalFor()`
/// and answers with one of four sentences saying which rule refused, and the screen prints the
/// server's sentence rather than a guess of its own.
///
/// WHY A CLIENT COPY EXISTS AT ALL. The detail payload (`api/admin/vieworder`) carries exactly four
/// fulfilment keys -- stage, label and the two timestamps -- and repo A's contract ratchet
/// (`Ord008StagedOrderIsUnchangedForOldClientsContractTest`) asserts there is no fifth, because that
/// payload must stay byte-stable for clients already on merchants' phones. So a server-supplied
/// `targets` list is not available, and three adjacency facts are derived here instead.
/// `test/models/fulfilment_stage_test.dart` asserts every one of them against the server's own
/// machine, transcribed, over all three stages x all nine `delivered_status` values.
///
/// THE LABELS ARE RESOLVED FROM THE KEY AND NEVER FROM THE SERVER'S STRING. The admin API does not
/// run `SetLocate`, so `fulfilment_stage_label` arrives in the APPLICATION default language rather
/// than the merchant's -- exactly the reason `order_detail_screen.dart` translates the integer
/// `order_status` through `StatusBadgeHelper.getOrderLabel` instead of printing `order_status_text`.
class FulfilmentStage {
  const FulfilmentStage._();

  /// No stage recorded. The absence of a row, and the default for every order.
  static const String notStarted = 'not_started';

  /// The items have been collected from the shelves against the picking list.
  static const String picked = 'picked';

  /// The parcel is packed and ready for the courier to collect.
  static const String packed = 'packed';

  /// The whole sequence, in order. Position in this list IS the ordering.
  static const List<String> sequence = <String>[notStarted, picked, packed];

  /// The `orders.delivered_status` values the server will not move a stage out of.
  ///
  /// `FulfilmentStateMachine::FORWARD_ONLY` -- 1 Delivered, 2 Cancel, 3 Return. 7 (Partially Paid)
  /// and 8 (Pre Order) are deliberately absent: they share that column but are not fulfilment
  /// states, and an order carrying either is still a parcel somebody has to pick.
  static const List<int> settledOrderStatuses = <int>[1, 2, 3];

  /// The stage a stored value names, `notStarted` for an absence, or `''` when it names none.
  ///
  /// Compared STRICTLY, which is the server's own posture: `'Picked'`, `'picked '` and `5` are all
  /// unrecognised rather than coerced, because the only writer of that column accepts the three
  /// literals and nothing else -- so a value that is not one of them was not written by this
  /// product, and guessing which stage a human meant is how a workflow invents a state nobody
  /// declared.
  static String stageOf(Object? raw) {
    if (raw == null) return notStarted;
    if (raw is! String) return '';
    if (raw.trim().isEmpty) return notStarted;

    return sequence.contains(raw) ? raw : '';
  }

  /// The stage's position in [sequence], or `-1` for a value that is not one.
  static int positionOf(String stage) => sequence.indexOf(stage);

  /// The stages a screen may offer out of [from], FORWARD STEP FIRST.
  ///
  /// The forward step leads because it is the one a merchant came to press: out of `picked` the
  /// sequence order would put "Undo picking" ahead of the primary "Mark as packed". Repo A's own
  /// card takes the same presentation decision for the same reason.
  ///
  /// [orderStatus] is `orders.delivered_status`. A null reads as MOVABLE rather than settled: it is
  /// nullable on `OrderDetailData`, and treating it as settled would hide the card on any order
  /// whose status did not parse, where letting the merchant press the button and the server decide
  /// is both honest and safe.
  static List<String> targetsFrom(String from, int? orderStatus) {
    if (!sequence.contains(from)) return const <String>[];
    if (orderStatus != null && settledOrderStatuses.contains(orderStatus)) {
      return const <String>[];
    }

    final here = positionOf(from);
    final forward = <String>[];
    final backward = <String>[];

    for (final candidate in sequence) {
      final step = positionOf(candidate) - here;

      if (step == 1) {
        forward.add(candidate);
      } else if (step == -1) {
        backward.add(candidate);
      }
    }

    return <String>[...forward, ...backward];
  }

  /// The display name of a stage, in the merchant's language.
  static String labelFor(String stage) {
    switch (stage) {
      case notStarted:
        return 'not_started'.tr;
      case picked:
        return 'picked'.tr;
      case packed:
        return 'packed'.tr;
      default:
        // NOT `stage.tr`. GetX returns the KEY when a lookup misses, so an unrecognised value
        // would be printed to the merchant verbatim -- the defect `getOrderLabel`'s `default:`
        // records, where `'unknown'` had no entry and rendered the raw lowercase word.
        return 'fulfilment_stage_unrecognised'.tr;
    }
  }

  /// What the control that moves [from] to [target] should say.
  ///
  /// FOUR LABELS FOR THREE TARGETS, matching repo A's card, because the direction is what the
  /// merchant is doing: `picked` is "Mark as picked" going forward and "Reopen the parcel" coming
  /// back out of `packed`.
  static String controlLabelFor(String from, String target) {
    final isForward = positionOf(target) > positionOf(from);

    switch (target) {
      case picked:
        return isForward ? 'mark_as_picked'.tr : 'reopen_the_parcel'.tr;
      case packed:
        return 'mark_as_packed'.tr;
      case notStarted:
        return 'undo_picking'.tr;
      default:
        return 'fulfilment_stage_unrecognised'.tr;
    }
  }

  /// Why a screen is drawing no controls: the order is closed, or nothing is known.
  ///
  /// NAMED RATHER THAN LEFT BLANK, and the two facts really are different: a settled order
  /// genuinely has nowhere to go, while an unrecognised stored stage is a record nobody can read.
  /// Repo A's card says the same thing for the same reason -- "a blank card would make them look
  /// like one".
  static String noTargetsReasonFor(String from, int? orderStatus) {
    if (orderStatus != null && settledOrderStatuses.contains(orderStatus)) {
      return 'fulfilment_stage_closed'.tr;
    }

    return 'fulfilment_stage_unrecognised'.tr;
  }
}

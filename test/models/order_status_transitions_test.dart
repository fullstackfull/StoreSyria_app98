// P04-FL-02 / P04-P4-03 -- THE CLIENT'S COPY OF THE ORDER-LIFECYCLE TRANSITION RULES.
// =================================================================================================
//
// WHAT WAS WRONG. `payment_status_bottom_sheet.dart` offered `const statusIds = [0, 1, 2, 3, 4, 5,
// 6]` -- all seven, unconditionally, with no reference to the status the order is already in. The
// server refuses most of those moves, so a merchant on their phone picked a status, pressed
// Confirm, and got an error toast. That is the SAME defect repo A fixed on the web under
// `P04-P4-03`, whose own record reads: *"the board and the order detail page offered 15 moves the
// server refuses -- a Cancelled or Returned card kept all four forward moves ... Both surfaces now
// intersect their own affordances with `FulfilmentStateMachine::permits()`: 15 refused controls
// removed, 0 permitted controls lost or added."* The app was never given the same treatment, and
// `P04-FL-02`'s next action is *"Covered by `P04-P4-03`"* -- i.e. this.
//
// AND ONE OF THE RULES IS TWO DAYS OLD. `FulfilmentStateMachine::UNWRITABLE_TARGETS` (owner
// decision `H4`, 2026-12-02) refuses `delivered_status` **0** as a TARGET out of every other
// recognised state. So the app offered "Pending" on every order in the product and the server
// refused it every single time.
//
// WHAT THIS CLASS IS ALLOWED TO DECIDE, and it is the same answer `fulfilment_stage_test.dart`
// gives for ORD-008: WHICH CONTROLS A SCREEN MAY DRAW, and nothing else. The server stays the
// authority -- every control still posts to `api/admin/status-change`, and a refusal is shown with
// the SERVER's own sentence (`order_controller.dart` -> `apiRefused` -> `apiMessage`) rather than a
// client-side guess. A server-supplied list of permitted targets is not available: the order
// payloads carry `delivered_status` and nothing about adjacency, and adding a key to them is a
// public API contract change, which CLAUDE.md puts in the escalate-to-owner set.
//
// THE DRIFT RISK IS NAMED RATHER THAN HAND-WAVED. This file is what stops the transcription
// drifting: `_serverPermits` below is read off the server's own code, quoted, and every one of the
// 81 (from x to) pairs is asserted against it. If repo A changes a rule, this file goes red and
// says which pair moved. What the app must never do is OFFER a move the server refuses; the
// opposite direction (offering fewer) is safe but is still asserted, because a predicate that
// quietly hides a legitimate move is how a merchant loses a workflow -- the web's standard was
// "0 permitted controls lost or added" and this holds the app to it.

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/order_status_transitions.dart';

/// The server's composition, transcribed from `Api\DashboardController::updateStatus`:
///
///     FulfilmentStateMachine::refusalForLeaving($order->delivered_status)
///         ?? FulfilmentStateMachine::refusalForTargetState($order->delivered_status, $raw)
///         ?? FulfilmentStateMachine::refusalFor(
///                $order->delivered_status,
///                self::FULFILMENT_WORD_FOR_STATUS[$newDeliveredStatus] ?? null
///            )
///
/// asked ONLY when `$deliveredStatusChanges` is true, which is
/// `$hasDeliveredStatus && $oldDeliveredStatus !== (int) $newDeliveredStatus` -- so an echo is
/// never judged at all.
bool _serverPermits(int from, int to) {
  /// `FulfilmentStateMachine::TERMINAL`.
  const terminal = <int>[2, 3];

  /// `FulfilmentStateMachine::FORWARD_ONLY` -- owner decision `H2`, option A.
  const forwardOnly = <int>[1, 2, 3];

  /// `FulfilmentStateMachine::UNWRITABLE_TARGETS` -- owner decision `H4`.
  const unwritableTargets = <int>[0];

  /// `DashboardController::FULFILMENT_WORD_FOR_STATUS`. 0, 7 and 8 map to no word, which is the
  /// bypass `refusalForTargetState()` and the `governs()` arm of `refusalFor()` exist to close.
  const word = <int, String>{
    1: 'delivered',
    2: 'cancel',
    3: 'return',
    4: 'confirmed',
    5: 'pickedup',
    6: 'shipped',
  };

  /// `FulfilmentStateMachine::PERMITTED`. The keys ARE the nine values `stateOf()` recognises.
  const permitted = <int, List<String>>{
    0: <String>['cancel', 'confirmed', 'pickedup', 'shipped', 'delivered'],
    1: <String>['delivered', 'return'],
    2: <String>[],
    3: <String>[],
    4: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    5: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    6: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    7: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    8: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
  };

  // An echo is not a transition. Both doors drop one before consulting the machine.
  if (from == to) return true;

  // `stateOf()`: null for anything outside the nine the column names.
  final int? fromState = permitted.containsKey(from) ? from : null;
  final int? toState = permitted.containsKey(to) ? to : null;

  // `refusalForLeaving()`.
  if (fromState != null && terminal.contains(fromState)) return false;

  // `refusalForTargetState()`.
  if (toState != null &&
      unwritableTargets.contains(toState) &&
      fromState != null &&
      fromState != toState) {
    return false;
  }

  // `refusalFor()`.
  final String? target = word[to];

  if (target == null) {
    // "A WORD THIS MACHINE DOES NOT GOVERN IS NOT THEREFORE PERMITTED": refused out of a
    // forward-only state, and nothing to say anywhere else.
    return !(fromState != null && forwardOnly.contains(fromState));
  }

  // The two ESTABLISHED rules, which are total and never reach the matrix.
  if (target == 'cancel') return from == 0;
  if (target == 'return' && from == 0) return false;

  // An unrecognised from-state is left as movable as it is today.
  if (fromState == null) return true;

  return permitted[fromState]!.contains(target);
}

/// Every value `orders.delivered_status` names, plus two it does not, so the unrecognised arm is
/// driven rather than assumed. `-1` and `99` stand in for the literal `'-'` one shipped handler
/// writes (`Api\ApiController`), which reaches this client as an int or not at all.
const _columnValues = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8];
const _offColumnValues = <int>[-1, 99];

void main() {
  group('the predicate is the server\'s', () {
    test('every from x to pair agrees with the server, all 81 of them', () {
      final disagreements = <String>[];

      for (final from in _columnValues) {
        for (final to in _columnValues) {
          final expected = _serverPermits(from, to);
          final actual = OrderStatusTransitions.permits(from, to);

          if (expected != actual) {
            disagreements.add(
              '$from -> $to: server ${expected ? 'permits' : 'refuses'}, '
              'client ${actual ? 'permits' : 'refuses'}',
            );
          }
        }
      }

      expect(disagreements, isEmpty,
          reason: 'the client predicate must answer exactly what the server does');
    });

    test('an unrecognised from-state stays as movable as the server leaves it', () {
      for (final from in _offColumnValues) {
        for (final to in _columnValues) {
          expect(OrderStatusTransitions.permits(from, to), _serverPermits(from, to),
              reason: '$from -> $to');
        }
      }
    });

    test('a null from-state reads as PENDING, which is what the three call sites already do',
        () {
      // All three `OrderStatusBottomSheet.show` call sites pass `model.<status> ?? 0`, so a null
      // has always arrived here as 0. Asserted so that a future call site dropping the `?? 0`
      // cannot silently change which controls are drawn.
      for (final to in _columnValues) {
        expect(OrderStatusTransitions.permits(null, to),
            OrderStatusTransitions.permits(0, to),
            reason: 'null -> $to');
      }
    });
  });

  group('the targets a screen may offer are the ones the server permits', () {
    test('targetsFrom never offers a move the server refuses', () {
      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        for (final to in OrderStatusTransitions.targetsFrom(from)) {
          expect(_serverPermits(from, to), isTrue,
              reason: 'the screen would offer $from -> $to and the server refuses it');
        }
      }
    });

    test('targetsFrom offers every move the server permits, out of the seven the sheet draws',
        () {
      // The sheet's own vocabulary is 0..6 -- `StatusBadgeHelper.getOrderConfig` draws a badge for
      // each and `getOrderDescription` a sentence. 7 and 8 are legitimate FROM-states (F29 taught
      // the server to render them) and are deliberately not offered as TARGETS, which is the one
      // narrowing this class makes and the reason it is asserted separately below.
      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        final offered = OrderStatusTransitions.targetsFrom(from).toSet();

        for (final to in OrderStatusTransitions.pickerStatusIds) {
          if (to == from) continue;

          expect(offered.contains(to), _serverPermits(from, to),
              reason: 'out of $from, the sheet ${offered.contains(to) ? 'offers' : 'hides'} '
                  '$to and the server '
                  '${_serverPermits(from, to) ? 'permits' : 'refuses'} it');
        }
      }
    });

    test('the echo is never a target: the current status is not a move', () {
      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        expect(OrderStatusTransitions.targetsFrom(from), isNot(contains(from)),
            reason: 'out of $from');
      }
    });

    test('7 and 8 are never offered as targets, and that is the one deliberate narrowing', () {
      // Neither is a fulfilment state: 7 is Partially Paid (a payment state) and 8 is Pre Order
      // (an order type), both sharing this column -- a schema problem
      // `App\Support\Orders\OrderStateDimensions` records and that the server's own matrix says it
      // "must not pretend to have solved". The server WOULD accept them (`P2-07-12` widened the
      // endpoint to all nine values); the sheet has never offered them and this change does not
      // start. Asserted so that the narrowing is a decision on the record rather than an omission.
      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        expect(OrderStatusTransitions.targetsFrom(from), isNot(contains(7)));
        expect(OrderStatusTransitions.targetsFrom(from), isNot(contains(8)));
      }
    });
  });

  group('the states the sheet must draw as closed', () {
    test('a cancelled or returned order offers nothing at all', () {
      // `TERMINAL`. The whole of the web finding: a Cancelled or Returned card kept all four
      // forward moves. Every one of them is refused at the first predicate.
      expect(OrderStatusTransitions.targetsFrom(2), isEmpty);
      expect(OrderStatusTransitions.targetsFrom(3), isEmpty);
      expect(OrderStatusTransitions.hasTargets(2), isFalse);
      expect(OrderStatusTransitions.hasTargets(3), isFalse);
    });

    test('a delivered order offers the return workflow and nothing else', () {
      // `PERMITTED[STATE_DELIVERED]` is `[delivered, return]` and its comment reads "forward into
      // the return workflow, or re-stamped. Never backwards."
      expect(OrderStatusTransitions.targetsFrom(1), <int>[3]);
    });

    test('cancel is offered out of PENDING and nowhere else', () {
      // The established rule, total: `$rawFrom != 0 ? MESSAGE_CANCEL_REFUSED : null`.
      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        expect(OrderStatusTransitions.targetsFrom(from).contains(2), from == 0,
            reason: 'out of $from');
      }
    });

    test('return is NOT offered out of PENDING', () {
      // The other established rule: "Your order has not been delivered. You can return the order
      // after delivery."
      expect(OrderStatusTransitions.targetsFrom(0), isNot(contains(3)));
    });

    test('PENDING is never offered as a target out of another state -- owner decision H4', () {
      // The rule that is two days old at the time of writing, and the one the app was breaking on
      // every single order.
      for (final from in _columnValues) {
        if (from == 0) continue;

        expect(OrderStatusTransitions.targetsFrom(from), isNot(contains(0)),
            reason: 'out of $from');
      }
    });

    test('the in-flight states keep every move a courier progression needs', () {
      // 4 Confirmed, 5 Picked Up, 6 Shipped. Nothing here may be lost: this is the ordinary
      // forward path and the "0 permitted controls lost" half of the web's standard.
      expect(OrderStatusTransitions.targetsFrom(4).toSet(), <int>{1, 3, 5, 6});
      expect(OrderStatusTransitions.targetsFrom(5).toSet(), <int>{1, 3, 4, 6});
      expect(OrderStatusTransitions.targetsFrom(6).toSet(), <int>{1, 3, 4, 5});
    });

    test('a pending order keeps all five of its moves', () {
      expect(OrderStatusTransitions.targetsFrom(0).toSet(), <int>{1, 2, 4, 5, 6});
    });

    test('partially paid and pre-order rows can still be progressed', () {
      // F29 renders them; `PERMITTED[7]` and `[8]` carry the in-flight row. A merchant must be
      // able to move such an order, which is why they are not treated as closed.
      expect(OrderStatusTransitions.targetsFrom(7).toSet(), <int>{1, 3, 4, 5, 6});
      expect(OrderStatusTransitions.targetsFrom(8).toSet(), <int>{1, 3, 4, 5, 6});
    });
  });

  group('how many controls this removes, and that it removes no legitimate one', () {
    test('28 refused controls across the nine from-states, and 0 permitted ones lost', () {
      // The figure is MEASURED here rather than quoted, which is the repo's rule for a duplicated
      // number. `statusIds` offered all seven ids from every state; this counts what the server
      // would have refused.
      var refusedBefore = 0;
      var lostPermitted = 0;

      for (final from in _columnValues) {
        final offered = OrderStatusTransitions.targetsFrom(from).toSet();

        for (final to in OrderStatusTransitions.pickerStatusIds) {
          if (to == from) continue;

          if (!_serverPermits(from, to)) {
            refusedBefore++;
            expect(offered, isNot(contains(to)),
                reason: 'a refused control survived: $from -> $to');
          } else if (!offered.contains(to)) {
            lostPermitted++;
          }
        }
      }

      expect(refusedBefore, 28);
      expect(lostPermitted, 0);
    });
  });
}

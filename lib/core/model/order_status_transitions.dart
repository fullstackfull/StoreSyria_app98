import 'package:get/get.dart';

/// P04-FL-02 / P04-P4-03 -- WHICH ORDER-STATUS MOVES THIS SCREEN MAY OFFER.
/// =================================================================================================
///
/// WHAT WAS WRONG. `payment_status_bottom_sheet.dart` held `const statusIds = [0, 1, 2, 3, 4, 5, 6]`
/// and drew all seven from every state, with no reference to the status the order was already in.
/// The server refuses most of those moves, so a merchant picked one, pressed Confirm, waited on a
/// network round trip and got an error toast. Measured against the server's own rules: **28 of the
/// offered controls were refusals**, across the nine values `orders.delivered_status` holds.
///
/// It is the same defect repo A fixed on the WEB under `P04-P4-03`, recorded there as *"the board
/// and the order detail page offered 15 moves the server refuses -- a Cancelled or Returned card
/// kept all four forward moves, because the card dropped a move by comparing TRANSLATED LABELS
/// instead of asking the machine ... Both surfaces now intersect their own affordances with
/// `FulfilmentStateMachine::permits()`: 15 refused controls removed, 0 permitted controls lost or
/// added."* `P04-FL-02`'s whole next action is *"Covered by `P04-P4-03`"*, and the app half of it
/// was never done.
///
/// ONE OF THESE RULES IS TWO DAYS OLD AND THE APP BROKE ON EVERY ORDER BECAUSE OF IT.
/// `FulfilmentStateMachine::UNWRITABLE_TARGETS` (owner decision `H4`, 2026-12-02) refuses
/// `delivered_status` **0 Pending** as a TARGET out of every other recognised state. The sheet
/// offered Pending on every order in the product, and the server refused it every time.
///
/// =================================================================================================
/// WHAT THIS CLASS IS, AND WHAT IT IS NOT
/// =================================================================================================
///
/// A PREDICATE OVER TWO INTEGERS. It touches no network and no state, and it decides exactly one
/// thing: WHICH CONTROLS A SCREEN MAY DRAW. The server remains the authority on every actual move --
/// `POST api/admin/status-change` composes three refusals and answers HTTP 200 with
/// `success: false` and its own sentence, which `OrderController.updateOrderStatus` already detects
/// (`apiRefused`) and prints (`apiMessage`). Nothing here invents a refusal message for a move it
/// hides, because a hidden control needs no sentence; the two states that offer NOTHING get one,
/// from [noTargetsReasonFor], for the reason `FulfilmentStage` gives for its own: a blank sheet
/// makes a closed order look like a broken screen.
///
/// WHY A CLIENT COPY EXISTS AT ALL. The order payloads carry `delivered_status` and nothing about
/// adjacency. A `permitted_targets` key would answer this exactly once, on the server, and adding a
/// key to a shipped `api/admin` payload is a public API contract change -- which CLAUDE.md §2 puts
/// in the escalate-to-owner set, and which `ORD-008` has already had refused once on the grounds
/// that `Ord008StagedOrderIsUnchangedForOldClientsContractTest` keeps that payload byte-stable for
/// clients already on merchants' phones. So the rules are transcribed here instead, and
/// `test/models/order_status_transitions_test.dart` is what stops the transcription drifting: it
/// reads the server's matrix off the server's own code and asserts all 81 (from x to) pairs against
/// it, in both directions.
///
/// THE SAFE DIRECTION IS TO UNDER-OFFER, AND IT IS STILL ASSERTED. If repo A widens a rule, this
/// class keeps passing and the app simply will not offer the new move -- the server refuses what the
/// app should not send, so under-offering costs a workflow and never costs money. But a predicate
/// that quietly hides a LEGITIMATE move is how a merchant loses a workflow with nobody noticing, so
/// the test holds this to the web's own standard: 0 permitted controls lost or added.
class OrderStatusTransitions {
  const OrderStatusTransitions._();

  /// `FulfilmentStateMachine::PENDING` .. `STATE_PRE_ORDER`, named rather than typed out at each
  /// site. These are `orders.delivered_status`, NOT the ORD-008 fulfilment stage, which is a
  /// separate dimension and lives in `fulfilment_stage.dart`.
  static const int pending = 0;
  static const int delivered = 1;
  static const int cancelled = 2;
  static const int returned = 3;
  static const int confirmed = 4;
  static const int pickedUp = 5;
  static const int shipped = 6;
  static const int partiallyPaid = 7;
  static const int preOrder = 8;

  /// The ids the sheet draws, in the order it draws them.
  ///
  /// UNCHANGED FROM THE `statusIds` LITERAL IT REPLACES, deliberately: this class narrows WHICH of
  /// them a given order may move to, and does not change the vocabulary. 7 and 8 stay out --
  /// `StatusBadgeHelper` draws no badge or description for them, they are legitimate FROM-states
  /// rather than targets (7 is Partially Paid, a payment state; 8 is Pre Order, an order type), and
  /// offering a merchant the power to declare a payment state is the shape owner policy refuses.
  static const List<int> pickerStatusIds = <int>[0, 1, 2, 3, 4, 5, 6];

  /// `FulfilmentStateMachine::TERMINAL`. Nothing leaves these through the shared writer, and
  /// `refusalForLeaving()` is the first predicate the door asks.
  static const List<int> terminal = <int>[cancelled, returned];

  /// `FulfilmentStateMachine::FORWARD_ONLY` -- owner decision `H2`, option A. A target this
  /// machine has no word for (0, 7, 8) is refused out of one of these.
  static const List<int> forwardOnly = <int>[delivered, cancelled, returned];

  /// `FulfilmentStateMachine::UNWRITABLE_TARGETS` -- owner decision `H4`, 2026-12-02. Nothing may
  /// be moved INTO these. One state, and it is the waypoint that made `6 -> 0 -> 2` land.
  static const List<int> unwritableTargets = <int>[pending];

  /// `DashboardController::FULFILMENT_WORD_FOR_STATUS`: the integer the app puts on the wire, and
  /// the status word the door maps it onto before asking the machine.
  ///
  /// 0, 7 and 8 are ABSENT, which is the fact the other two predicates exist to cover: the machine
  /// `governs()` no word for them, so `refusalFor()` answered null for them out of every state.
  static const Map<int, String> _wordForStatus = <int, String>{
    delivered: 'delivered',
    cancelled: 'cancel',
    returned: 'return',
    confirmed: 'confirmed',
    pickedUp: 'pickedup',
    shipped: 'shipped',
  };

  /// `FulfilmentStateMachine::PERMITTED` -- from `delivered_status` to the words permitted out of
  /// it. The keys are exactly the nine values `stateOf()` recognises, which is what makes
  /// [_stateOf] a `containsKey` rather than a range check.
  ///
  /// The three in-flight states (4, 5, 6) and the two non-fulfilment values sharing the column
  /// (7, 8) carry the same row on purpose -- the server's own note says they are all "in progress"
  /// and that 7 and 8 are a schema problem "that this machine must not pretend to have solved".
  static const Map<int, List<String>> _permitted = <int, List<String>>{
    pending: <String>['cancel', 'confirmed', 'pickedup', 'shipped', 'delivered'],

    /* Delivered: forward into the return workflow, or re-stamped. Never backwards. */
    delivered: <String>['delivered', 'return'],

    /* Terminal. */
    cancelled: <String>[],
    returned: <String>[],

    confirmed: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    pickedUp: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    shipped: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    partiallyPaid: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
    preOrder: <String>['confirmed', 'pickedup', 'shipped', 'delivered', 'return'],
  };

  /// `FulfilmentStateMachine::stateOf()`: the state an int names, or null when it names none.
  ///
  /// `Api\ApiController` writes the literal `-` into this column, so values outside the vocabulary
  /// exist in production. The server leaves such a row AS MOVABLE AS IT IS TODAY rather than
  /// stranding it -- "a new defect in place of a fix" -- and so does this.
  static int? _stateOf(int? raw) {
    if (raw == null) {
      // The three `OrderStatusBottomSheet.show` call sites all pass `?? 0`, so a null has always
      // arrived here as Pending. Reading it the same way keeps this predicate's answer identical
      // to what the screens already do, instead of introducing a fourth reading of an absent
      // status.
      return pending;
    }

    return _permitted.containsKey(raw) ? raw : null;
  }

  /// Whether the server will accept moving [from] to [to]. The inverse of its composed refusal.
  ///
  /// Transcribed from `Api\DashboardController::updateStatus`, which composes, in this order:
  ///
  ///     refusalForLeaving($order->delivered_status)
  ///         ?? refusalForTargetState($order->delivered_status, $raw)
  ///         ?? refusalFor($order->delivered_status, FULFILMENT_WORD_FOR_STATUS[$raw] ?? null)
  ///
  /// and asks none of them unless `$deliveredStatusChanges` -- so an ECHO is permitted here too,
  /// which is not a loophole: the door drops an echo before the write arm as well, specifically so
  /// that a payment-only edit on a settled order is not read as an attempt to re-open it.
  static bool permits(int? from, int to) {
    final int? fromState = _stateOf(from);
    final int? toState = _stateOf(to);
    final int rawFrom = from ?? pending;

    // An echo is not a transition.
    if (rawFrom == to) return true;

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
    final String? word = _wordForStatus[to];

    if (word == null) {
      // "A WORD THIS MACHINE DOES NOT GOVERN IS NOT THEREFORE PERMITTED." Out of a forward-only
      // state it is a refusal; everywhere else the machine has nothing to say.
      return !(fromState != null && forwardOnly.contains(fromState));
    }

    // THE TWO ESTABLISHED RULES, which are total and never reach the matrix. Both are the server's
    // own loose comparisons against the raw column value.
    if (word == 'cancel') return rawFrom == pending;
    if (word == 'return' && rawFrom == pending) return false;

    // An unrecognised from-state is left as movable as it is today.
    if (fromState == null) return true;

    return _permitted[fromState]!.contains(word);
  }

  /// The statuses a screen may offer out of [from], in [pickerStatusIds] order, excluding the echo.
  ///
  /// THE ECHO IS NOT A TARGET. The sheet still DRAWS the order's current status -- a merchant has
  /// to be able to see where the order is -- but it is not a move, so it is not in this list and
  /// the sheet draws it separately and unselectable. Offering it as a choice is what made
  /// "confirm" a no-op request on a settled order.
  static List<int> targetsFrom(int? from) {
    final int rawFrom = from ?? pending;

    return pickerStatusIds
        .where((int to) => to != rawFrom && permits(from, to))
        .toList(growable: false);
  }

  /// Whether this order has anywhere to go at all.
  static bool hasTargets(int? from) => targetsFrom(from).isNotEmpty;

  /// Why a sheet is drawing no moves.
  ///
  /// NAMED RATHER THAN LEFT BLANK, for the reason `FulfilmentStage.noTargetsReasonFor` gives: a
  /// blank list and a closed order look identical, and only one of them is a working screen. The
  /// sentence is the app's own translated string rather than the server's, because no request was
  /// made -- there is no server sentence to print. It says the same thing as
  /// `FulfilmentStateMachine::MESSAGE_SETTLED` ("This order is closed, so its status cannot be
  /// changed.") so that a merchant who hides a control and a merchant who hits the refusal read
  /// the same fact.
  static String noTargetsReasonFor(int? from) => 'order_status_closed'.tr;
}

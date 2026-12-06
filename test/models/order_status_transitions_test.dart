// P04-FL-02 / P04-P4-03 -- THE CLIENT'S PREDICATE, CHECKED AGAINST THE SERVER'S OWN ANSWERS.
// =================================================================================================
//
// A CORRECTION FIRST, BECAUSE THIS FILE USED TO CLAIM SOMETHING IT DID NOT DO.
//
// Until 2026-12-06 this file's header said it asserted every one of the 81 `(from x to)` pairs
// *"against the server's matrix"*, and its first test is still called *"every from x to pair agrees
// with the server, all 81 of them"*. It did not read the server. It carried a SECOND HAND-WRITTEN
// COPY of the five server tables and a hand-written re-implementation of the composition, in a
// local function `_serverPermits`, and compared one transcription against another. What it used to
// assert, in its own words, was:
//
//     "This file is what stops the transcription drifting: `_serverPermits` below is read off the
//      server's own code, quoted, and every one of the 81 (from x to) pairs is asserted against it."
//
// *Read off* is the whole of the problem: it was read off ONCE, by hand, and then frozen. A drift
// that the author of the drift transcribed into both places passed here, and CLAUDE.md's rule is
// flat -- **a duplicated figure is only safe if something checks it.** The Laravel repository's own
// generator for the reverse direction named this file as the weak half in those terms.
//
// A NAMING NOTE, because the two repositories call it two things. The Laravel generator's docblock
// names the offending copy `_ServerRules`; the symbol in THIS file has always been the local
// function `_serverPermits`. One thing, two names, and the grep for either should land here.
//
// `_serverPermits` is therefore GONE as a computation. The name survives as a LOOKUP into
// `test/contract/server-order-transitions.json`, which holds the verdicts the server's own class
// produced -- see below. Nothing in this file re-implements a server rule any more.
//
// -------------------------------------------------------------------------------------------------
// WHERE THE DATA COMES FROM, AND WHY NOT FROM THE MANIFEST THAT ALREADY EXISTED
// -------------------------------------------------------------------------------------------------
//
// `tool/generate_server_order_transitions.php` loads `App\Support\Orders\FulfilmentStateMachine`
// out of a `syriastore98` checkout -- it has zero `use` imports and its only framework dependency
// is `__()` on the refusal sentences, so a four-line stub is the whole bootstrap -- and computes
// every verdict by calling the server's own `refusalForLeaving`, `refusalForTargetState` and
// `refusalFor` in the order `Api\DashboardController::updateStatus` composes them, with the echo
// exemption its `$deliveredStatusChanges` guard gives. The composition order is the one thing that
// cannot be executed without the framework, so the generator pins it against the controller's own
// comment-stripped bytes and exits non-zero if it has moved.
//
// THE OTHER MANIFEST RUNS THE OTHER WAY AND IS DELIBERATELY NOT CONSUMED.
// `tests/Support/ApiContract/manifests/flutter-order-transitions.json` in the Laravel repository
// names its source as `StoreSyria_app98/lib/core/model/order_status_transitions.dart`: it is a
// snapshot of what THIS app transcribes, extracted so the SERVER's CI can compare it with the PHP
// constants. Reading it here would compare this app's predicate against a snapshot of this app's
// own tables -- circular, and green by construction.
//
// -------------------------------------------------------------------------------------------------
// IT FAILS LOUDLY RATHER THAN SKIPPING, IN FOUR WAYS
// -------------------------------------------------------------------------------------------------
//
// A conditionally-skipped test is how an instrument dies quietly, so: a missing artifact, an
// artifact whose `_schema` is not the one this file reads, an artifact missing any pair these tests
// drive, and an artifact whose three public tables disagree with `OrderStatusTransitions` all fail
// with the regeneration command in the message. `php tool/generate_server_order_transitions.php
// <repo> --verify` re-computes and exits non-zero on any difference, which is the cross-repo
// staleness check; the reverse ratchet in the Laravel repository's CI is the other half, and that
// is the repository where `PERMITTED` is actually edited. What neither covers is this app changing
// its predicate and its artifact in one commit -- named here rather than papered over, and strictly
// smaller than the residue of two hand-written copies.
//
// -------------------------------------------------------------------------------------------------
// WHAT THE CLASS UNDER TEST IS ALLOWED TO DECIDE, unchanged
// -------------------------------------------------------------------------------------------------
//
// WHICH CONTROLS A SCREEN MAY DRAW, and nothing else. The server stays the authority -- every
// control still posts to `api/admin/status-change`, and a refusal is shown with the SERVER's own
// sentence (`order_controller.dart` -> `apiRefused` -> `apiMessage`) rather than a client-side
// guess. A server-supplied list of permitted targets is not available: the order payloads carry
// `delivered_status` and nothing about adjacency, and adding a key to them is a public API contract
// change, which CLAUDE.md puts in the escalate-to-owner set.
//
// WHAT WAS WRONG IN THE PRODUCT, for the record. `payment_status_bottom_sheet.dart` offered
// `const statusIds = [0, 1, 2, 3, 4, 5, 6]` -- all seven, unconditionally, with no reference to the
// status the order is already in. The server refuses most of those moves, so a merchant picked a
// status, pressed Confirm, and got an error toast. `FulfilmentStateMachine::UNWRITABLE_TARGETS`
// (owner decision `H4`) refuses target **0** out of every other recognised state, so the app
// offered "Pending" on every order in the product and the server refused it every single time.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/order_status_transitions.dart';

import '../support/source_tree.dart';

/// The schema this file knows how to read. A generator that emits a different one must come with
/// the edit to this file that reads it.
const String _schema = 'server-order-transitions/1';

const String _artifactPath = 'test/contract/server-order-transitions.json';

const String _regenerate =
    'php tool/generate_server_order_transitions.php /path/to/syriastore98';

/// The server's own answers, loaded once.
///
/// `final` and not `late final`: a top-level `final` with an initializer is ALREADY lazy in Dart,
/// so the file is read on first use rather than at import, and the analyzer's `unnecessary_late`
/// counts the modifier as an info -- which would put this lane one over the 248 ceiling.
final Map<String, dynamic> _server = _loadServerAnswers();

Map<String, dynamic> _loadServerAnswers() {
  final file = File('${packageRoot().path}/$_artifactPath');

  if (!file.existsSync()) {
    throw StateError(
      'MISSING SERVER ARTIFACT: $_artifactPath does not exist, so this file has nothing to '
      'check the client predicate against. It is NOT skipped, because a skipped parity test is '
      'how a drift ships. Regenerate it: $_regenerate',
    );
  }

  final decoded = jsonDecode(file.readAsStringSync());

  if (decoded is! Map<String, dynamic>) {
    throw StateError('$_artifactPath is not a JSON object. Regenerate it: $_regenerate');
  }

  if (decoded['_schema'] != _schema) {
    throw StateError(
      'SCHEMA MISMATCH: $_artifactPath declares `${decoded['_schema']}` and this file reads '
      '`$_schema`. Read the generator before changing either. $_regenerate',
    );
  }

  return decoded;
}

/// The server's verdict for one pair, read out of the artifact.
///
/// NOT A COMPUTATION. This used to be a hand-written re-implementation of
/// `FulfilmentStateMachine`'s three refusal methods and the controller's composition of them; it is
/// now a lookup, and an absent pair is a hard failure rather than a default.
bool _serverPermits(int from, int to) {
  final verdicts = _server['verdicts'];

  if (verdicts is! Map) {
    throw StateError('$_artifactPath has no `verdicts` map. Regenerate it: $_regenerate');
  }

  final row = verdicts['$from'];

  if (row is! Map || !row.containsKey('$to')) {
    throw StateError(
      'INCOMPLETE SERVER ARTIFACT: no recorded verdict for $from -> $to. The artifact was '
      'generated against a server that did not know one of these states, or it predates a state '
      'this test drives. Regenerate it: $_regenerate',
    );
  }

  final verdict = row['$to'];

  if (verdict is! bool) {
    throw StateError('the verdict for $from -> $to is `$verdict`, not a bool. $_regenerate');
  }

  return verdict;
}

List<int> _ints(String key) {
  final value = _server[key];

  if (value is! List) {
    throw StateError('$_artifactPath has no `$key` list. Regenerate it: $_regenerate');
  }

  return value.map((dynamic v) => v as int).toList();
}

/// Every value `orders.delivered_status` names, as the SERVER's matrix keys them -- not a literal.
List<int> get _columnValues => _ints('column_values');

/// Two values it does not name, so the unrecognised arm is driven rather than assumed. `-1` and
/// `99` stand in for the literal `'-'` one shipped handler writes (`Api\ApiController`), which
/// reaches this client as an int or not at all.
List<int> get _offColumnValues => _ints('off_column_values');

void main() {
  group('the instrument itself', () {
    test('the server artifact is present, current in schema, and complete', () {
      // THE PREMISE TEST THE OLD VERSION COULD NOT HAVE. When the comparison basis was a function
      // in this file there was nothing to be absent, and that was exactly the weakness: it could
      // never be missing and could never be stale, because it was never current in the first place.
      expect(_server['_schema'], _schema);
      expect(_server['_server_commit'], isNotNull,
          reason: 'the artifact must record which server commit it was taken from');
      expect(_columnValues, isNotEmpty);
      expect(_offColumnValues, isNotEmpty);

      final verdicts = _server['verdicts'] as Map;

      for (final from in <int>[..._columnValues, ..._offColumnValues]) {
        expect(verdicts.containsKey('$from'), isTrue, reason: 'no verdict row for $from');

        for (final to in _columnValues) {
          expect((verdicts['$from'] as Map).containsKey('$to'), isTrue,
              reason: 'no verdict for $from -> $to');
        }
      }
    });

    test('the three public tables this client carries are the server\'s own', () {
      // The two PRIVATE tables (`_permitted`, `_wordForStatus`) are not compared directly --
      // comparing ANSWERS rather than tables is the point of this rewrite, and a table comparison
      // would be one more transcription. These three are public, so they are free to check, and a
      // disagreement here localises a drift to one line instead of to 99 verdicts.
      expect(OrderStatusTransitions.terminal.toSet(), _ints('terminal').toSet());
      expect(OrderStatusTransitions.forwardOnly.toSet(), _ints('forward_only').toSet());
      expect(OrderStatusTransitions.unwritableTargets.toSet(),
          _ints('unwritable_targets').toSet());
    });

    test('the states the server names are the states this client names', () {
      // `column_values` is the server matrix's own key set. A tenth state added there with no
      // client-side name would otherwise be invisible: `permits()` would treat it as unrecognised
      // and the sheet would quietly offer whatever the unrecognised arm allows.
      expect(_columnValues.toSet(), <int>{0, 1, 2, 3, 4, 5, 6, 7, 8},
          reason: 'the server has gained or lost a fulfilment state; read '
              'FulfilmentStateMachine::matrix() and this class together before touching either');
    });
  });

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

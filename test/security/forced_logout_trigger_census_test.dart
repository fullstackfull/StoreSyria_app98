// P02-K17 — HOW MANY PATHS FORCE A LOGOUT, pinned as a figure.
// =================================================================================================
//
// WHY THIS FILE EXISTS, and it is about a decision rather than a defect. `P02-K17` carries the
// token-lifetime work, and its remaining engineering question is the one the owner has to answer:
// whether a refresh path is wanted, and what `MERCHANT_TOKEN_LIFETIME_DAYS` should be. The row
// states a precondition on that decision in its own words:
//
//     "Any refresh design must first account for the measured app-side finding that THREE paths
//      force a logout, not one."
//
// THREE is a measurement of THIS app, and until now nothing held it in place. That is the gap
// this file closes: not a behaviour, a FIGURE the owner's decision rests on. A fourth trigger
// added next month would make the premise false, silently, and the refresh design would be
// drawn against a count nobody re-measured.
//
// WHAT WAS ALREADY COVERED, stated so this file does not claim someone else's ground:
//
//   * `hand_rolled_status_handling_test.dart` pins the two files that hand-roll HTTP status
//     handling, exactly, so a THIRD hand-rolled site has to come through that file.
//   * `forced_logout_test.dart` ("every forced-logout call sits in a 401 branch") walks the
//     `handleUnauthorized(` call sites and asserts each is guarded by a 401.
//   * `status_code_classification_test.dart` drives eight status codes through the classifier and
//     asserts only 401 reaches the hook.
//
// AND HERE IS THE HOLE ALL THREE SHARE. The first two censuses skip `lib/network/network.dart` BY
// NAME -- `if (path == 'lib/network/network.dart') continue;` and `... return;` -- because their
// subject is the code that bypasses the network layer. The third is behavioural and reaches the
// network layer only through a fixed list of eight status codes. So a forced logout added INSIDE
// the network layer on anything that is not one of those eight -- a 419, a 200 carrying
// `status: 0`, a socket failure, an absent-token precondition -- is invisible to every one of
// them. And the call-site census asserts its list is `isNotEmpty`, never that it has two
// entries, so a fourth trigger OUTSIDE the network layer passes it too as long as it sits under
// a 401.
//
// Neither of those is hypothetical in shape: the network layer is exactly where someone adding
// "log the merchant out when the server says the session is gone" would reach first.
//
// SO THIS FILE COUNTS, AND IT COUNTS EVERYTHING UNDER `lib/`, network layer included. It asserts
// no new behaviour and changes no production code. It makes the figure `P02-K17` quotes to the
// owner fail a test run when it stops being true.
//
// WHAT IT DELIBERATELY DOES NOT DO. It does not assert the triggers are correct -- that each sits
// behind a 401, that 403 does not reach them, that the teardown destroys the right keys. Those
// are the three files above and duplicating them here would mean two places to invert when the
// owner's refresh decision lands. This file answers one question: HOW MANY, and WHERE.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// The two spellings that reach the shared teardown.
///
/// `onUnauthorized` is the replaceable hook the network layer calls; `handleUnauthorized` is its
/// production default, which the two multipart call sites invoke directly because they never go
/// through a `NetworkHttps` verb. A trigger is a CALL, so both are matched with an opening
/// parenthesis -- which is also what keeps the hook's own declaration out of the count:
///
///     static Future<void> Function() onUnauthorized = handleUnauthorized;
///
/// has no parenthesis after either name and contributes nothing.
const List<String> _triggerNames = <String>[
  'onUnauthorized',
  'handleUnauthorized',
];

/// A type immediately before the name makes it a DECLARATION, not a call --
/// `static Future<void> handleUnauthorized() async {`. Without this the method that IS the
/// teardown would count itself, and `lib/network/network.dart` would read as two triggers when
/// it has one. Measured: it does, which is why this is a rule and not a precaution.
final RegExp _declaration = RegExp(
  r'(?:Future|void|dynamic|Function)\s*(?:<[^>]*>)?\s+(?:onUnauthorized|handleUnauthorized)\s*\(',
);

/// 1-based line numbers in [source] that call the shared teardown.
///
/// Comments and string literals are blanked by [codeOnly] first. That is load-bearing rather than
/// defensive here: this file's own prose names both functions many times over, and a naive grep
/// would report the documentation as production triggers.
List<int> triggerLines(String source) {
  final lines = codeOnly(source).split('\n');
  final hits = <int>[];

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];

    if (_declaration.hasMatch(line)) continue;

    for (final name in _triggerNames) {
      if (line.contains('$name(')) {
        hits.add(i + 1);
        break;
      }
    }
  }

  return hits;
}

void main() {
  /// Every `.dart` file under `lib/` that calls the teardown, with how many times it does.
  ///
  /// NOTHING IS EXCLUDED BY NAME. That is the single difference between this census and the two
  /// that came before it, and it is the whole point.
  Map<String, int> triggersByFile() {
    final counts = <String, int>{};

    for (final File file in libDartFiles()) {
      final hits = triggerLines(file.readAsStringSync());
      if (hits.isNotEmpty) counts[relative(file)] = hits.length;
    }

    return counts;
  }

  group('P02-K17 — three paths force a logout, and the figure is pinned', () {
    test('the three are these three, one trigger each', () {
      // CHANGING THIS MAP IS THE POINT. If a fourth path is added, this test fails and whoever
      // added it has to say so here -- which puts the new count in front of the next reader of
      // `P02-K17`, because the row's refresh precondition is this number. The right answer for a
      // new site is almost always a `NetworkHttps` verb, which already routes 401 here once.
      expect(
        triggersByFile(),
        const <String, int>{
          // The network layer's own 401 branch: the path every endpoint that uses a
          // `NetworkHttps` verb takes.
          'lib/network/network.dart': 1,
          // The two `http.MultipartRequest` call sites, which cannot use a verb and so repeat
          // the 401 decision by hand. Pinned as files by hand_rolled_status_handling_test.
          'lib/core/controller/home_controller/category_controller.dart': 1,
          'lib/core/controller/profile_controller/profile_controller.dart': 1,
        },
        reason:
            'The count of forced-logout paths has changed. P02-K17 tells the owner there are '
            'THREE and makes that a precondition of any token-refresh design, so a fourth one '
            'has to be recorded there before it is added here.',
      );
    });

    test('and that is three in total', () {
      // Stated as its own assertion because THREE is the word the row uses. A reader checking
      // the row against the suite should find the number, not have to count a map.
      expect(
        triggersByFile().values.fold<int>(0, (a, b) => a + b),
        3,
        reason: 'P02-K17 quotes three forced-logout paths to the owner.',
      );
    });

    test('the network layer is counted, which is what the other censuses skip', () {
      // The hole named in the header, asserted directly: both existing source censuses drop
      // `lib/network/network.dart` by name, so if this census ever stopped reaching it the gap
      // would reopen with every test still green.
      expect(
        triggersByFile().keys,
        contains('lib/network/network.dart'),
        reason:
            'If the network layer has no trigger, either the 401 branch stopped forcing a logout '
            '-- a behaviour change status_code_classification_test should have caught -- or this '
            'census has started skipping the one file the others already skip.',
      );
    });
  });

  group('the detector is not vacuous', () {
    // A census that finds nothing passes a pin at zero and reports it as safety. These drive the
    // detector over sources written here, so its two real decisions are both exercised.

    test('it finds a call through the hook and a direct call', () {
      expect(triggerLines('void f() { onUnauthorized(); }'), <int>[1]);
      expect(
        triggerLines('void f() { await NetworkHttps.handleUnauthorized(); }'),
        <int>[1],
      );
    });

    test('it ignores the declaration and the hook assignment', () {
      // Both of these are in network.dart. If either counted, that file would read as two or
      // three triggers and the pin above would be a number with no meaning.
      expect(
        triggerLines('static Future<void> handleUnauthorized() async {}'),
        isEmpty,
      );
      expect(
        triggerLines(
          'static Future<void> Function() onUnauthorized = handleUnauthorized;',
        ),
        isEmpty,
      );
    });

    test('it ignores prose, which this file is full of', () {
      // `codeOnly` blanks comments and literals. Without it this very file would be the largest
      // source of false triggers in the repository.
      expect(triggerLines('// calls onUnauthorized() on a 401'), isEmpty);
      expect(triggerLines("/* handleUnauthorized() */"), isEmpty);
      expect(triggerLines("final s = 'onUnauthorized() ran';"), isEmpty);
    });
  });
}

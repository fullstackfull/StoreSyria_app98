// A denial must not be rendered as an empty success.
//
// hand_rolled_status_handling_test.dart and forced_logout_test.dart together
// pin the SECURITY half of the 403 contract: 401 is the only forced logout,
// and 403 and 429 stay off that path. Those properties held. This file pins
// the half that did NOT hold -- whether a 403 is VISIBLE at all.
//
// Repo A is adding 403 fail-closed refusals on roughly eleven admin-API
// store-ownership sites, plus plan.order.show for a non-owner. Every one of
// those is a request this app already makes with `?store_id=` or a `store_id`
// body field. network.dart classifies the response correctly -- reason
// `unauthorized`, message `action_not_permitted`, no logout -- and then hands
// it to an `onFailure` closure, and at that point the classification is only
// as good as what the closure does with it.
//
// Three closures did nothing with it:
//
//   * add_review_controller.getReviewData  `reviewList.clear()` and no more.
//     `/reviewlist` carries `?store_id=`. `_buildReviewsList` renders
//     `'no_reviews_yet'.tr` for an empty list, so a refused request was
//     reported to the merchant as the positive claim "No reviews yet". This
//     is the exact failure mode: not a wrong error message, but a denial
//     wearing the costume of a successful empty answer.
//   * product_detail_controller.getProductDetail  `{}`, an empty closure.
//     `/viewproduct` carries `?store_id=`. The screen does not blank, because
//     `product` is already populated from the list row, so a 403 showed a
//     product with its sub-images and currency symbol silently missing.
//   * home_controller.setStoreIdData  the toast was COMMENTED OUT.
//     `/changestore` posts `store_id`, so this is the ownership endpoint
//     itself and a 403 on it means "that store is not yours". The merchant
//     was told nothing whatsoever.
//
// WHY A STATUS-CODE TEST WOULD NOT HAVE CAUGHT THIS. The status code was
// already right, and `FailureReason.unauthorized` was already being produced.
// Asserting either one passes with all three defects present. The thing that
// regresses is the HANDLER, which is why this file reads handlers.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// One `onFailure:` closure found in a source file.
class Handler {
  Handler(this.path, this.line, this.body);

  final String path;
  final int line;

  /// The closure body with comments and string literals blanked out, so prose
  /// and a commented-out toast both read as what they are: not code.
  final String body;

  @override
  String toString() => '$path:$line';
}

/// Every `onFailure:` closure body under `lib/`.
///
/// Hand-rolled rather than regex-matched because a closure body contains
/// braces of its own -- maps, nested folds, `if` blocks -- and a
/// non-greedy `\{.*?\}` stops at the first inner `}`, which would make a long
/// handler look empty and the detector fail OPEN. The brace depth is counted.
List<Handler> onFailureHandlers() {
  final handlers = <Handler>[];

  for (final file in libDartFiles()) {
    final path = relative(file);

    // The definition of `fold` itself, not a call site.
    if (path == 'lib/network/result.dart') continue;

    final source = codeOnly(file.readAsStringSync());

    var at = source.indexOf('onFailure:');

    while (at >= 0) {
      final line = source.substring(0, at).split('\n').length;

      // Skip the parameter list. The parameters in this codebase are plain
      // identifiers, so the first ')' after 'onFailure:' closes them.
      final paramsEnd = source.indexOf(')', at);

      if (paramsEnd < 0) break;

      // Then the body: '{', possibly after 'async'.
      final bodyStart = source.indexOf('{', paramsEnd);

      if (bodyStart < 0) break;

      var depth = 0;
      var i = bodyStart;

      for (; i < source.length; i++) {
        if (source[i] == '{') depth++;
        if (source[i] == '}') {
          depth--;
          if (depth == 0) break;
        }
      }

      handlers.add(
        Handler(path, line, source.substring(bodyStart + 1, i)),
      );

      at = source.indexOf('onFailure:', i < 0 ? at + 1 : i);
    }
  }

  return handlers;
}

/// True when a body contains no executable token at all.
bool _isSilent(String body) =>
    !RegExp(r'[A-Za-z0-9_]').hasMatch(body);

/// Every name a view reads as a PROPERTY, i.e. the fields a screen can
/// actually put in front of a merchant.
///
/// Matched in property position (`.helpError`, as in
/// `controller.helpError.value`) rather than as a bare token anywhere in the
/// file. A bare-token union would be satisfied by any local variable in any
/// view that happened to share a name, which would make the rendered check
/// below decorative.
Set<String>? _viewPropertyNames;

Set<String> namesAViewReads() {
  return _viewPropertyNames ??= {
    for (final file in libDartFiles())
      if (relative(file).startsWith('lib/view/'))
        ...RegExp(r'\.([A-Za-z_][A-Za-z0-9_]*)')
            .allMatches(codeOnly(file.readAsStringSync()))
            .map((m) => m.group(1)!),
  };
}

/// The fields [body] writes something DISPLAYABLE into, and that a view reads.
///
/// Two conditions, and both are needed. The write must carry a report rather
/// than flip a flag -- `isLoading.value = false` is not telling a merchant
/// anything, so a right-hand side that is exactly a boolean, null or a number
/// does not count. And the field must be one a view actually reads, so a
/// handler that writes an error into a field nothing displays is NOT accepted.
Set<String> displayableWrites(String body) {
  final rendered = namesAViewReads();

  return {
    for (final m in RegExp(r'(\w+)\.value\s*=\s*([^;]*);').allMatches(body))
      if (!RegExp(r'^(true|false|null|-?[0-9.]+)$').hasMatch(m.group(2)!.trim()) &&
          rendered.contains(m.group(1)!))
        m.group(1)!,
  };
}

/// THE SAFE SET, ENUMERATED. The ways a handler can genuinely reach a merchant.
///
/// This is deliberately the inverse of the shape this test had first, which
/// asked whether a body contained the literal substring `rrorMessage`. A census
/// that recognises safety by listing spellings is always short by the one
/// nobody thought of, and this one was: `AnnouncementController.getHelp`
/// reports through `helpError`, so the ONE spelling on the list missed it and a
/// handler that does show the merchant an error with a retry was classified as
/// log-only. Naming the MECHANISMS instead -- a toast, or a displayed field --
/// widens acceptance only to handlers that really do report, and needs no
/// edit when the next controller picks a different field name.
bool reportsToTheMerchant(String body) =>
    body.contains('commonToast') || displayableWrites(body).isNotEmpty;

/// The brace-delimited block that starts at the first `{` at or after [from].
///
/// Shared by the scanner and the review-list assertions below so that both
/// read a WHOLE handler. A fixed-size window was tried first and is the wrong
/// tool: comments inside a handler are blanked to spaces, so a window wide
/// enough for a documented handler silently runs past a short one into the
/// next.
String bodyAfter(String source, int from) {
  final start = source.indexOf('{', from);

  if (start < 0) return '';

  var depth = 0;

  for (var i = start; i < source.length; i++) {
    if (source[i] == '{') depth++;
    if (source[i] == '}') {
      depth--;
      if (depth == 0) return source.substring(start + 1, i);
    }
  }

  return source.substring(start + 1);
}

void main() {
  late List<Handler> handlers;

  setUpAll(() {
    handlers = onFailureHandlers();
  });

  // ---------------------------------------------------------------------------
  group('the detector is not vacuous', () {
    test('it finds the app\'s failure handlers', () {
      // If a refactor renames `onFailure` or restructures `Result.fold`, this
      // file must go red rather than quietly scanning nothing and passing.
      expect(
        handlers.length,
        greaterThanOrEqualTo(60),
        reason: 'Only ${handlers.length} onFailure closures were found. The '
            'detector has stopped seeing the call sites it is meant to '
            'police.',
      );
    });

    test('it reads a whole body, not up to the first inner brace', () {
      // The failure mode that would make this file pass while blind: a
      // non-greedy brace match ends at the `}` of the inner `if`, leaving a
      // body that looks empty.
      const sample = '''
        thing.fold(
          onFailure: (reason, message, errors) {
            if (reason == FailureReason.notFound) { return; }
            errorMessage.value = message;
          },
        );
      ''';

      // Exercise the same brace-counting helper the scanner uses, on a known
      // input whose handler has an inner block.
      final source = codeOnly(sample);
      final at = source.indexOf('onFailure:');
      final body = bodyAfter(source, source.indexOf(')', at));

      expect(body, contains('errorMessage'));
      expect(body, contains('FailureReason'));
      expect(_isSilent(body), isFalse);
    });

    test('and it calls a genuinely empty body silent', () {
      expect(_isSilent(''), isTrue);
      expect(_isSilent('   \n  '), isTrue);

      // A commented-out toast is the home_controller defect, and `codeOnly`
      // is what makes it detectable: the comment is blanked, so the body is
      // empty code.
      expect(
        _isSilent(codeOnly('  // commonToast(message);  ')),
        isTrue,
      );

      // And a real call is not silent.
      expect(_isSilent('commonToast(message);'), isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  group('no failure handler discards the failure', () {
    test('every onFailure closure does something', () {
      // The general guard. A 403 reaching an empty closure is indistinguishable
      // from a success that returned nothing, at every call site equally --
      // so this is asserted across all of them rather than on the three that
      // were found wrong.
      final silent = handlers.where((h) => _isSilent(h.body)).toList();

      expect(
        silent,
        isEmpty,
        reason: 'These failure handlers discard the failure, so a 403 from '
            'the new store-ownership checks reaches the merchant as an empty '
            'success:\n${silent.join('\n')}',
      );
    });

    test('the log-only handlers are pinned to the two that have no store_id',
        () {
      // Writing to the log is not nothing, but it is not visible to a
      // merchant either, so the set is held at the endpoints that are NOT
      // store-ownership sites and therefore not in the 403 blast radius.
      //
      // ONE, DOWN FROM TWO. P2-07-14 gave the notification controller a real
      // `errorMessage`, so its handler is no longer log-only: a merchant whose
      // notification fetch fails now sees an error with a retry instead of the
      // empty-list state, which previously read as "you have no notifications".
      // Only the FCM token POST remains, and it reports through its own return
      // value rather than to a screen.
      //
      // TWO AS OF 2026-12-13, AND THE LIST GREW FOR THE FIRST TIME — which is
      // what this expectation exists for, so the growth is stated and
      // measured rather than absorbed. `INV-002`'s stock-hold controller
      // reports through the RETURN VALUE, the same mechanism as the FCM entry:
      // `_settle` seeds the `StockHoldOutcome` it returns with a DISPLAYABLE
      // fallback before it folds, `onFailure` upgrades the words, and both
      // callers display whatever comes back — the screen toasts a failed
      // release, and a refused placement is handed to the dialog, which keeps
      // the typed values and prints the sentence beside the field.
      //
      // TWO FACTS, BOTH MEASURED, AND THE FIRST ONE CORRECTED THE CLAIM THIS
      // ENTRY WAS FIRST WRITTEN WITH. (1) **This endpoint cannot answer 403.**
      // Every refusal in `Api\StockHoldApiController` is `ApiResponser::error()`
      // with no status argument — HTTP 200 carrying `status: 0`, which its own
      // class docblock states ("A 200 CARRYING `status: 0`, NEVER A 401") — so
      // an authorization denial lands on `_settle`'s SUCCESS branch via
      // `apiRefused`, not here. The 403 blast radius this list is scoped by
      // does not reach the flagged closure. (2) **It is reached by a transport
      // error or a non-2xx, and the merchant is still told.** Asserted, not
      // argued, by two cases in `test/ui/stock_hold_screen_test.dart`: *a
      // refused release reaches the merchant in the server's own words* (the
      // 200 + `status: 0` path, verbatim sentence) and *a release that fails in
      // transport still reaches the merchant* (a 500, error toast, client
      // fallback). Reverting the screen's failure toast turns BOTH red;
      // reverting the handler's own sentence turns NEITHER red, which is how
      // the first draft of this note — that the sentence came from here — was
      // found to be wrong.
      //
      // SO THE LIST MAY ONLY FALL *WITHOUT A JUSTIFICATION OF THAT KIND*, and
      // the reason here names the way to retire both entries properly:
      // return-value reporting is a third genuine mechanism that
      // `reportsToTheMerchant` does not model. It was deliberately NOT modelled
      // by this lane — widening a security census's safe set to admit one's own
      // new file is how a guard decays, and the recogniser ("assigns a
      // non-literal to a local the enclosing method returns") needs the
      // enclosing method, which this scanner does not collect.
      //
      // CLASSIFIED BY `reportsToTheMerchant`, NOT BY A SPELLING. See that
      // function: this assertion used to ask whether the body contained the
      // literal `rrorMessage`, and SUPPORT-002 proved that wrong by reporting
      // through `helpError` instead. A handler is log-only when it logs and
      // does not reach the merchant by either mechanism in the safe set -- a
      // toast, or a displayable write into a field a view reads.
      final logOnly = handlers
          .where(
            (h) =>
                !_isSilent(h.body) &&
                RegExp(r'AppLog|\blog\(').hasMatch(h.body) &&
                !reportsToTheMerchant(h.body),
          )
          .map((h) => h.path)
          .toSet()
          .toList()
        ..sort();

      // THREE AS OF 2026-12-20, AND THE THIRD IS ANA-003's custom-report controller — added the
      // same way the stock-hold entry was, by PROVING the merchant is told rather than by widening
      // the recogniser to admit a new file. `custom_report_controller.dart`'s four handlers all
      // report through their RETURN VALUE (`CustomReportWriteResult` / `CustomReportResult`), the
      // third mechanism `reportsToTheMerchant` deliberately does not model, so the scanner sees
      // "logs, does not toast or write a field" and flags it. But the failure is NOT discarded:
      // `load()` sets `errorMessage` (read path, `custom_report_screen.dart:73-76`), and `save()`,
      // `runReport()` and `remove()` each hand back a displayable outcome the screen renders
      // (`:555-557` form error, the result sheet, `:303-304` toast). Asserted, not argued, by
      // `test/controllers/custom_report_failure_reporting_test.dart` (4 cases): each failure path
      // returns a displayable result, never a silent success or a bare log line. The endpoints DO
      // send `store_id` (so a 403 is possible), which is exactly why the merchant must be — and is —
      // told. The recogniser stays strict, so a genuinely silent new handler still trips this list.
      //
      // FOUR AS OF 2026-12-21, AND THE FOURTH MEETS THE "no store_id" CRITERION THIS LIST IS NAMED
      // FOR — stated and measured, not absorbed. `app_studio_controller.dart` (Phase 07 App Builder)
      // has two log-only handlers, `loadAssets` and `loadCapabilities`, both SECONDARY reads of a
      // created project's asset list and capability menu. Two facts put them outside the 403 blast
      // radius this list is scoped by, both measured against the server: (1) their endpoints
      // (`app-studio/assets`, `app-studio/capabilities`) send NO `store_id` — the store is resolved
      // from the principal — so they are not store-ownership REQUEST sites; and (2) every refusal on
      // the App Builder doors is `ApiResponser::error()` with no status argument, i.e. HTTP 200
      // carrying `status: 0`, so an authorization denial lands on the onSuccess branch via
      // `apiRefused` (where it is deliberately ignored for a secondary section), never here. These
      // handlers are reached only by a transport error or a non-2xx, and leaving a secondary section
      // empty is its true state, not a denial in empty-success costume — the PRIMARY project read
      // reports its own failures visibly through `errorMessage` (`app_studio_screen.dart` renders an
      // ErrorState with retry). So the growth is a genuine no-store_id entry, not a widened recogniser.
      expect(
        logOnly,
        const <String>[
          'lib/core/controller/app_studio_controller/app_studio_controller.dart',
          'lib/core/controller/order_controller/custom_report_controller.dart',
          'lib/core/controller/stock_controller/stock_hold_controller.dart',
          'lib/core/services/fcm_token_service.dart',
        ],
        reason: 'A failure handler reports only to the log. If its endpoint '
            'sends store_id it can now be refused with 403, and the merchant '
            'would see stale or empty data with no indication why.',
      );
    });
  });

  // ---------------------------------------------------------------------------
  // SUPPORT-002 is the case that broke the old spelling-based classifier, so it
  // is pinned SPECIFICALLY here as well as being accepted generically above.
  // Widening `reportsToTheMerchant` without this group would be a pure
  // loosening: the generic rule would accept `getHelp` even if the screen
  // stopped rendering the field, because the rule only knows that SOME view
  // reads a property of that name. These three assertions hold the actual
  // conjunction that makes this one handler safe -- the controller writes
  // `helpError`, and THIS screen displays it -- so the acceptance is earned
  // rather than assumed.
  group('SUPPORT-002: the help sheet earns its acceptance', () {
    late String controller;
    late String screen;

    setUpAll(() {
      // `commentsStripped` rather than `codeOnly`, for the reason the review
      // group below gives: these assertions are about real code, and the prose
      // around this handler is heavy enough to satisfy a careless `contains`.
      controller = commentsStripped(
        File('${packageRoot().path}/lib/core/controller/support_controller/'
                'announcement_controller.dart')
            .readAsStringSync(),
      );

      screen = commentsStripped(
        File('${packageRoot().path}/lib/view/screen/announcement_screen/'
                'announcement_screen.dart')
            .readAsStringSync(),
      );
    });

    test("getHelp's onFailure writes the failure into helpError", () {
      final at = controller.indexOf('Future<void> getHelp');

      expect(at, greaterThanOrEqualTo(0),
          reason: 'getHelp has been renamed or removed.');

      final method = bodyAfter(controller, at);
      final onFailure = method.indexOf('onFailure:');

      expect(onFailure, greaterThanOrEqualTo(0),
          reason: 'getHelp no longer has an onFailure closure at all, which is '
              'a bigger problem than the one this group measures.');

      expect(
        bodyAfter(method, onFailure),
        contains('helpError.value'),
        reason: 'getHelp must put the failure somewhere the merchant can see '
            'it. The help endpoint sends no store_id, so this is not in the '
            '403 blast radius -- but a help sheet that silently stays empty '
            'after a refusal is the same empty-success costume this whole file '
            'is about.',
      );
    });

    test('and the announcement screen actually renders that field', () {
      expect(
        screen,
        contains('helpError.value'),
        reason: 'the controller writes helpError and nothing displays it, so '
            'the merchant sees an empty sheet. This is exactly the case the '
            'generic classifier cannot catch on its own, which is why it is '
            'asserted here.',
      );
    });

    test('and the generic rule refuses both halves of that conjunction', () {
      // A displayable write into a field a view reads: accepted.
      expect(
        reportsToTheMerchant('helpError.value = failureMessage(r, m, f);'),
        isTrue,
      );

      // The same write into a field NO view reads: refused. This is the
      // property that keeps the widened rule from being a loosening.
      expect(
        reportsToTheMerchant(
            'zzNoViewReadsThisField.value = failureMessage(r, m, f);'),
        isFalse,
        reason: 'a handler that writes an error into a field nothing displays '
            'must still count as log-only',
      );

      // A flag flip is not a report, however well-named the field.
      expect(
        reportsToTheMerchant('helpError.value = false;'),
        isFalse,
        reason: 'isLoading.value = false must never be mistaken for telling '
            'the merchant something',
      );
    });
  });

  // ---------------------------------------------------------------------------
  group('the review list tells a denial apart from an empty list', () {
    late String controller;
    late String screen;

    setUpAll(() {
      // `commentsStripped`, not `codeOnly`: these assertions are ABOUT string
      // literals -- `'no_reviews_yet'.tr` and the `= ''` reset -- and
      // `codeOnly` blanks literals away, which made all three of these pass
      // vacuously or fail spuriously depending on which way they were
      // written. Comments are still removed, so the prose above a handler
      // cannot satisfy a `contains`.
      controller = commentsStripped(
        File('${packageRoot().path}/lib/core/controller/product_controller/'
                'add_review_controller.dart')
            .readAsStringSync(),
      );

      screen = commentsStripped(
        File('${packageRoot().path}/lib/view/screen/product_screen/'
                'product_detail_screen.dart')
            .readAsStringSync(),
      );
    });

    test('getReviewData records the reason when the request fails', () {
      final at = controller.indexOf('Future<void> getReviewData');

      expect(at, greaterThanOrEqualTo(0),
          reason: 'getReviewData has been renamed or removed.');

      final failAt = controller.indexOf('onFailure:', at);

      expect(failAt, greaterThanOrEqualTo(0));

      final handler = bodyAfter(controller, failAt);

      expect(
        handler,
        contains('reviewErrorMessage'),
        reason: 'Clearing reviewList without recording WHY leaves the view '
            'unable to tell "no reviews" from "not allowed to see the '
            'reviews", and it renders the former. Handler body was:\n'
            '$handler',
      );
    });

    test('and clears it when the request succeeds', () {
      // Otherwise a denial on one product would persist onto the next product
      // the merchant opens, which is the mirror-image bug: a success rendered
      // as a denial.
      final at = controller.indexOf('Future<void> getReviewData');
      final failAt = controller.indexOf('onFailure:', at);

      final successHalf = controller.substring(at, failAt);

      expect(
        RegExp(r"reviewErrorMessage\.value\s*=\s*''").hasMatch(successHalf),
        isTrue,
        reason: 'onSuccess must reset reviewErrorMessage, or a stale denial '
            'outlives the request that caused it.',
      );
    });

    test('the view checks the error BEFORE it checks for emptiness', () {
      // The order is the whole fix. Both conditions are true at once after a
      // 403 -- the list is empty AND there is an error -- so whichever is
      // tested first decides what the merchant is told.
      final errorAt = screen.indexOf('reviewErrorMessage');
      final emptyAt = screen.indexOf('reviewList.isEmpty');

      expect(errorAt, greaterThanOrEqualTo(0),
          reason: 'The reviews list no longer consults the error state.');
      expect(emptyAt, greaterThanOrEqualTo(0),
          reason: 'The empty-state branch has moved; re-check this ordering.');

      expect(
        errorAt,
        lessThan(emptyAt),
        reason: 'The empty-state branch is reached first, so a refused '
            'request still renders as "no reviews yet".',
      );
    });

    test('and the empty state is still there for a product with no reviews', () {
      // The negative half. Deleting the empty state would also make the test
      // above pass, and would be a regression of its own.
      expect(screen, contains("'no_reviews_yet'.tr"));
    });
  });
}

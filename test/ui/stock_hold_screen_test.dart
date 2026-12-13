import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/screen/stock_screen/stock_hold_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `INV-002` — THE RESERVED-STOCK SCREEN AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// THREE EMPTY SCREENS MEAN DIFFERENT THINGS AND THIS FILE EXISTS TO KEEP THEM APART. A failed
/// request, an installation with no reservation ledger, and a store with nothing reserved all end
/// in a table with no rows:
///
///   * telling a merchant whose network dropped that nothing is reserved invites them to sell units
///     somebody is waiting for — ERROR BEFORE EMPTY;
///   * `ledger_installed: false` is a fact about the DEPLOYMENT, which the server publishes
///     precisely so a client need not guess, and which the web screen prints in the same words;
///   * nothing reserved is the ordinary case.
///
/// AND A READ PERMISSION IS NOT A WRITE PERMISSION. `Manage Products` lists reservations and
/// `Edit Products` changes them, so a staff member can legitimately see this screen and be refused
/// every control on it. The web screen prints *"You can see what is reserved, but not change it."*
/// for exactly that case; this app prints the same sentence, and the release control is not offered.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    MerchantPermissions.forget();
    resetScreenHarness();
  });

  void holding(List<String> names) {
    MerchantPermissions.fromJson(<String, dynamic>{
      'permissions': names,
      'type': 'staff',
    }).persist();
  }

  Map<String, Object?> body({
    bool ledgerInstalled = true,
    List<Object?> holds = const <Object?>[],
    List<Object?> lines = const <Object?>[],
    int overUnits = 0,
    String? sentence,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'stock holds',
      'data': <String, Object?>{
        'ledger_installed': ledgerInstalled,
        'store_id': 7,
        'locale': 'en',
        'holds': holds,
        'holds_count': holds.length,
        'lines': lines,
        'over_committed_lines': overUnits > 0 ? 1 : 0,
        'over_committed_units': overUnits,
        'lines_truncated': false,
      },
    };
  }

  Map<String, Object?> hold() => <String, Object?>{
        'id': 41,
        'line_key': '31:0',
        'product_id': 31,
        'variant_id': 0,
        'name': 'Aleppo Soap',
        'quantity': 8,
        'holder_type': 'order_fulfilment',
        'holder_type_label': 'An order waiting to be fulfilled',
        'holder_id': 'SO-1042',
        'expires_at': '2026-12-31 00:00:00',
        'note': null,
      };

  Map<String, Object?> line({int over = 0, String? sentence}) => <String, Object?>{
        'line_key': '31:0',
        'product_id': 31,
        'variant_id': 0,
        'name': 'Aleppo Soap',
        'recorded': 12,
        'available': 4,
        'held': 8,
        'over_committed': over,
        'reserved': 2,
        'on_hand': 10,
        'undetermined_orders': 0,
        'tracked': true,
        'exists': true,
        'reserved_agrees': true,
        'held_agrees': true,
        'over_committed_sentence': sentence,
      };

  Future<ApiStub> pump(
    WidgetTester tester, {
    required Object answer,
    int status = 200,
    int? productId,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    final ApiStub api = ApiStub()..on('stock-holds', answer, status: status);

    await pumpScreen(
      tester,
      StockHoldScreen(productId: productId, productName: 'Aleppo Soap'),
      api: api,
      combination: combination,
    );

    return api;
  }

  testWidgets('it asks the server and shows the reservation it got back', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    final ApiStub api = await pump(
      tester,
      answer: body(holds: <Object?>[hold()], lines: <Object?>[line()]),
    );

    expect(api.sawRequestFor('stock-holds'), isTrue);
    expect(api.sawRequestFor('store_id=7'), isTrue);

    expect(find.text('Reserved stock'), findsAtLeastNWidgets(1));
    expect(find.text('What is reserved right now'), findsOneWidget);
    expect(find.text('Aleppo Soap'), findsAtLeastNWidgets(1));
    // THE SERVER'S OWN LABEL, not a client-side translation of the stable value.
    expect(find.text('An order waiting to be fulfilled'), findsOneWidget);
    expect(find.text('SO-1042'), findsOneWidget);
  });

  testWidgets('an absent ledger is not shown as an empty store', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(tester, answer: body(ledgerInstalled: false));

    expect(
      find.text('Reservations are not available on this installation'),
      findsOneWidget,
      reason: 'the server publishes this distinction so a client need not guess, and the web '
          'screen prints the same words',
    );
  });

  testWidgets('nothing reserved says so, and says nothing about the installation', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(tester, answer: body());

    expect(find.text('Nothing is reserved'), findsOneWidget);
    expect(find.text('Reservations are not available on this installation'), findsNothing);
  });

  testWidgets('a failed request is an error, never "nothing is reserved"', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(
      tester,
      answer: <String, Object?>{'status': 0, 'message': 'Server error'},
      status: 500,
    );

    expect(
      find.text('Nothing is reserved'),
      findsNothing,
      reason: 'ERROR BEFORE EMPTY -- a merchant told nothing is reserved when the request failed '
          'will sell units somebody is waiting for',
    );
    expect(find.text('Reserved stock could not be loaded.'), findsOneWidget);
  });

  testWidgets('a refusal shows the sentence the server sent', (tester) async {
    holding(<String>[Permissions.manageProducts]);

    await pump(
      tester,
      answer: <String, Object?>{
        'status': 0,
        'message': 'You do not have permission to perform this action.',
        'data': <String, Object?>{},
      },
    );

    expect(find.text('You do not have permission to perform this action.'), findsOneWidget);
  });

  testWidgets('a read-only staff member is told so and offered no release', (tester) async {
    // `Manage Products` WITHOUT `Edit Products` -- the server's own split.
    holding(<String>[Permissions.manageProducts]);

    await pump(tester, answer: body(holds: <Object?>[hold()], lines: <Object?>[line()]));

    expect(find.text('You can see what is reserved, but not change it.'), findsOneWidget);
    expect(
      find.text('Release the units'),
      findsNothing,
      reason: 'the write doors ask `Edit Products`; offering a control that can only be refused '
          'teaches a merchant to distrust the screen',
    );
  });

  testWidgets('a merchant who may write is offered the release control', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(tester, answer: body(holds: <Object?>[hold()], lines: <Object?>[line()]));

    expect(find.text('Release the units'), findsOneWidget);
    expect(find.text('You can see what is reserved, but not change it.'), findsNothing);
  });

  testWidgets('a refused release reaches the merchant in the server\'s own words',
      (tester) async {
    // WRITTEN BECAUSE A SECURITY CENSUS ASKED FOR IT, AND IT IS THE EVIDENCE THAT PIN RESTS ON.
    // `test/security/denial_not_empty_success_test.dart` holds a list of failure handlers that
    // report only to the log, on the ground that a 403 reaching such a handler shows a merchant
    // stale data with no indication why. `StockHoldController._settle`'s `onFailure` looks exactly
    // like one: it logs, and then writes a sentence into a LOCAL the method returns, which no
    // static scan can follow to a screen. So the claim that the merchant is told has to be driven,
    // and it takes TWO cases, because the two failure shapes go down different branches: this one
    // drives the REFUSAL (HTTP 200 with `status: 0`, which is what the server really answers for a
    // permission denial, and which lands on the SUCCESS branch via `apiRefused`), and the case
    // below drives `onFailure` itself with a 500. Written in that order after a revert run showed
    // this case alone proves nothing about the flagged closure -- see the note on the next case.
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    final ApiStub api = ApiStub()
      // THE RELEASE RULE IS REGISTERED FIRST, because `/stock-holds/41/release` CONTAINS
      // `stock-holds` and the stub answers with the first rule whose fragment the path holds.
      ..on(
        'stock-holds/41/release',
        <String, Object?>{
          'status': 0,
          'message': 'You do not have permission to perform this action.',
          'data': <String, Object?>{},
        },
      )
      ..on('stock-holds', body(holds: <Object?>[hold()], lines: <Object?>[line()]));

    await pumpScreen(
      tester,
      const StockHoldScreen(productId: null, productName: 'Aleppo Soap'),
      api: api,
    );

    // EVERY TAP RUNS INSIDE `runWithApi`, AND LEAVING IT OUT FAILED QUIETLY IN EXACTLY THE WAY THE
    // HARNESS WARNS ABOUT. `pumpScreen` installs the stub with `http.runWithClient`, a ZONE value,
    // so it is in force only while that call runs: the release POST, fired from a tap afterwards,
    // went to the real client and came back **HTTP 400 with an empty body**. The screen then showed
    // an error toast carrying the generic fallback, so the premise below PASSED and only the
    // sentence assertion failed -- i.e. the case read as "the client drops the server's words"
    // when the truth was that no stub answered. Measured, not guessed, from the harness's own
    // request log.
    await runWithApi(api, () async {
      await tester.tap(find.text('Release the units'));
      await tester.pumpAndSettle();

      // THE DIALOG CARRIES THESE WORDS TWICE -- its TITLE and its confirming action are both
      // `'release_reservation'.tr`, which is deliberate (a confirmation that names the action
      // rather than asking "are you sure") and which made the first version of this case fail on
      // an ambiguous finder. Asserted, so the finder below is pinned to a measured shape rather
      // than to an assumption, and so a retitling that collapses the two is noticed here.
      expect(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('Release the units')),
        findsNWidgets(2),
        reason: 'the confirmation names the action in its title AND on its button',
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Release the units'),
        ),
      );
      await tester.pumpAndSettle();
    });

    expectNoRealNetwork('the refused release');

    expect(
      api.sawRequestFor('stock-holds/41/release'),
      isTrue,
      reason: 'premise: the release never reached the stub, so whatever is on screen came from '
          'somewhere else',
    );

    expect(
      tester.takeException(),
      isNull,
      reason: 'the refusal path raised instead of showing a toast',
    );

    // PREMISE: the ERROR variant rendered. `Icons.error_rounded` belongs to the toast's error
    // type alone, so this cannot match anything else in the tree -- the same anchor
    // `add_tax_gate_test` uses, and for the same reason.
    final Finder toast = find.ancestor(
      of: find.byIcon(Icons.error_rounded),
      matching: find.byWidgetPredicate(
        (Widget w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).borderRadius == BorderRadius.circular(14),
        description: 'the toast surface (14px radius)',
      ),
    );
    expect(toast, findsOneWidget, reason: 'premise: no error toast rendered');

    // READ FROM INSIDE THE TOAST. The sentence is the server's, not a key: ten refusals share one
    // envelope (HTTP 200, `status: 0`) and differ only in words, so a client that substituted its
    // own string would tell every refusal as the same one.
    expect(
      find.descendant(
        of: toast,
        matching: find.text('You do not have permission to perform this action.'),
      ),
      findsOneWidget,
      reason: 'the refusal sentence must reach the merchant; the write doors ask `Edit Products` '
          'and the server answers 200 with status 0, so the sentence is the only signal',
    );

    // The toast's own 3-second timer, the way production dismisses it: a case that ends with it
    // pending fails on `!timersPending`.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('a release that fails in transport still reaches the merchant', (tester) async {
    // THE OTHER HALF OF THE SECURITY PIN, AND THE ONE THAT DRIVES THE FLAGGED HANDLER ITSELF.
    // The case above drives a REFUSAL -- HTTP 200 with `status: 0`, which is what the server
    // actually answers for an authorization failure: every `return $this->error(...)` in
    // `Api\StockHoldApiController` passes no status argument, and its own class docblock says so
    // ("A 200 CARRYING `status: 0`, NEVER A 401"). That lands on `_settle`'s SUCCESS branch, so
    // `onFailure` -- the closure
    // `test/security/denial_not_empty_success_test.dart` lists as log-only -- is reached only by a
    // transport error or a non-2xx, which this case is.
    //
    // MEASURED BY REVERTING, AND IT CORRECTED THE CLAIM THIS CASE EXISTS TO MAKE: replacing
    // `failureMessage(reason, message, fallback)` with the bare fallback left the case above GREEN,
    // because that path never runs `onFailure`. The handler is not silent for a reason simpler than
    // the sentence it composes -- `_settle` seeds `outcome` with a DISPLAYABLE fallback before it
    // folds, and both callers display whatever comes back. So "the merchant is told" does not
    // depend on the handler at all, which is why this is asserted rather than argued.
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    final ApiStub api = ApiStub()
      ..on('stock-holds/41/release', <String, Object?>{}, status: 500)
      ..on('stock-holds', body(holds: <Object?>[hold()], lines: <Object?>[line()]));

    await pumpScreen(
      tester,
      const StockHoldScreen(productId: null, productName: 'Aleppo Soap'),
      api: api,
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('Release the units'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Release the units'),
        ),
      );
      await tester.pumpAndSettle();
    });

    expectNoRealNetwork('the failed release');
    expect(tester.takeException(), isNull);

    final Finder toast = find.ancestor(
      of: find.byIcon(Icons.error_rounded),
      matching: find.byWidgetPredicate(
        (Widget w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).borderRadius == BorderRadius.circular(14),
        description: 'the toast surface (14px radius)',
      ),
    );

    expect(
      toast,
      findsOneWidget,
      reason: 'a 500 on the release must not pass as an empty success: the merchant would read '
          'the unchanged list as "it did not work" or as "it worked", with nothing to tell them '
          'which -- the exact failure the log-only census exists to refuse',
    );

    // The words are the client's fallback here, not the server's: there is no sentence to carry.
    expect(
      find.descendant(of: toast, matching: find.text('The reservation could not be released.')),
      findsOneWidget,
    );

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('the clamp gets the explanation the server composed for it', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(
      tester,
      answer: body(
        holds: <Object?>[hold()],
        lines: <Object?>[
          line(
            over: 3,
            sentence: '3 more units are promised than you now have. Release a reservation or '
                'receive more stock.',
          ),
        ],
        overUnits: 3,
      ),
    );

    expect(
      find.text(
        '3 more units are promised than you now have. Release a reservation or receive more '
        'stock.',
      ),
      findsOneWidget,
      reason: '`available` clamps at zero, so this sentence is the only thing on the screen that '
          'can tell a merchant which of "nothing free" and "nothing promised" they are reading',
    );
  });

  testWidgets('the reserve door is offered only where a product is known', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(tester, answer: body(), productId: 31);

    expect(
      find.byTooltip('Reserve units for something'),
      findsOneWidget,
      reason: 'the form needs a product and the web picks one from a catalogue dropdown; this app '
          'reaches the form from the product itself',
    );

    expect(find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.lock_outline),
    ), findsOneWidget);
  });

  testWidgets('store-wide, there is no reserve control to mislead anyone', (tester) async {
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(tester, answer: body());

    expect(find.byTooltip('Reserve units for something'), findsNothing);
    expect(find.text('Nothing is reserved'), findsOneWidget);
  });

  testWidgets('it renders in Arabic, right to left, without overflowing', (tester) async {
    Get.locale = const Locale('ar', 'SA');
    holding(<String>[Permissions.manageProducts, Permissions.editProducts]);

    await pump(
      tester,
      answer: body(holds: <Object?>[hold()], lines: <Object?>[line()]),
      combination: const GoldenCombination(
        'light-rtl',
        dark: false,
        direction: TextDirection.rtl,
      ),
    );

    expect(find.text('المخزون المحجوز'), findsAtLeastNWidgets(1));
    expect(find.text('ما هو محجوز الآن'), findsOneWidget);
    expect(find.text('إلغاء الحجز'), findsOneWidget);

    expect(
      tester.takeException(),
      isNull,
      reason: 'a RenderFlex overflow surfaces as an exception rather than a failed finder, so a '
          'text assertion alone would pass on a visibly broken screen',
    );
  });
}

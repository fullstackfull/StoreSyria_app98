import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/screen/stock_screen/stocktake_screen.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `INV-003` — COUNTING A SHELF FROM THE PHONE, AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// **THE WEB PANEL HAS HAD THIS SINCE 2026-12-06 AND `api/admin` DECLARED NO STOCKTAKE ROUTE AT
/// ALL**, so a merchant who walked their shelves with this app in their hand could read a wrong
/// figure and not correct it. The doors exist now (`stocktake`, `stocktake/count`,
/// `stocktake/adjust`) and this is the screen that calls them.
///
/// **FOUR ANSWERS ARRIVE AS THE SAME ENVELOPE, AND THREE OF THEM ARE NOT FAILURES.**
/// `ApiResponser::error()` answers HTTP **200** with `status: 0`, so nothing here can be decided by
/// a status code:
///
///   * **not permitted** / **no store selected** — two refusals with two different remedies, which
///     is why the server names them as separate `outcome` tokens and this screen prints the
///     server's own sentence rather than one of its own;
///   * **read only** — `may_write: false` on a perfectly successful read. The figures are shown and
///     the forms are withheld, and the screen SAYS which, because a merchant who cannot see why an
///     action is missing concludes the app is broken;
///   * **history not kept** — `record_installed: false`. The counts still apply; what is absent is
///     `stock_corrections`. A screen that refused to offer the form here would withhold a working
///     feature over a missing audit table.
///
/// **AND THE WRITE SIDE HAS THE TRAP THIS FILE EXISTS FOR: `unchanged` IS A SUCCESS THAT WROTE
/// NOTHING.** A count that agrees with the record is `status: 1` with `outcome: unchanged`, and a
/// screen branching on `status` alone would tell a merchant their stock had been updated when it
/// had not needed to be. `figure_moved` is the mirror: a refusal whose body still carries the TRUE
/// figure, so the screen must repaint from a refusal as well as from a success.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    Get.locale = const Locale('en', 'US');
    resetScreenHarness();
  });

  Map<String, Object?> line({
    String lineKey = '31:0',
    int productId = 31,
    int variantId = 0,
    String name = 'Aleppo Soap',
    int recorded = 12,
    int? available,
    /* THREE DISTINCT FIGURES BY DEFAULT, AND THAT IS A FIXTURE DECISION WORTH STATING: with
       `held: 0` the screen prints `recorded` and `available` as the same number, so
       `find.text('12')` matches twice and an assertion meant to pin ONE figure pins neither.
       Measured -- the first draft of this file failed on exactly that, which is the cheap version
       of a test passing for the wrong reason. */
    int held = 3,
    int overCommitted = 0,
    bool tracked = true,
    bool exists = true,
    bool reservedAgrees = true,
    bool heldAgrees = true,
    String? sentence,
  }) {
    return <String, Object?>{
      'line_key': lineKey,
      'product_id': productId,
      'variant_id': variantId,
      'name': name,
      'recorded': recorded,
      'available': available ?? (recorded - held < 0 ? 0 : recorded - held),
      'held': held,
      'over_committed': overCommitted,
      'reserved': held,
      'on_hand': recorded,
      'undetermined_orders': 0,
      'tracked': tracked,
      'exists': exists,
      'reserved_agrees': reservedAgrees,
      'held_agrees': heldAgrees,
      'over_committed_sentence': sentence,
    };
  }

  Map<String, Object?> product({
    int id = 31,
    String name = 'Aleppo Soap',
    bool variantProduct = false,
    Map<String, Object?>? own,
    List<Object?> variants = const <Object?>[],
  }) {
    return <String, Object?>{
      'product_id': id,
      'name': name,
      'variant_product': variantProduct,
      'line': own ?? line(productId: id, name: name),
      'variants': variants,
    };
  }

  Map<String, Object?> variant({
    int id = 55,
    String label = 'Large',
    int recorded = 4,
  }) {
    return <String, Object?>{
      'variant_id': id,
      'label': label,
      'line': line(
        lineKey: '31:$id',
        variantId: id,
        name: label,
        recorded: recorded,
      ),
    };
  }

  /// The five reason tokens the server really publishes, from
  /// `StockCorrections::ADJUSTMENT_EVENTS`. The screen offers whatever arrives here and nothing
  /// else, so a fixture that invented a sixth would be testing a sheet the server refuses.
  const List<String> kReasons = <String>[
    'adjustment_damaged',
    'adjustment_lost',
    'adjustment_found',
    'adjustment_returned',
    'adjustment_other',
  ];

  Map<String, Object?> listBody({
    List<Object?>? products,
    bool mayWrite = true,
    bool recordInstalled = true,
    int page = 1,
    int lastPage = 1,
    int total = 1,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'stocktake',
      'data': <String, Object?>{
        'store_id': 7,
        'may_write': mayWrite,
        'adjustment_reasons': kReasons,
        'record_installed': recordInstalled,
        'products': products ?? <Object?>[product()],
        'page': page,
        'per_page': 20,
        'total': total,
        'last_page': lastPage,
      },
    };
  }

  Map<String, Object?> refusal(String message) => <String, Object?>{
        'status': 0,
        'message': message,
        'data': const <String, Object?>{},
      };

  Map<String, Object?> wrote({
    required String outcome,
    required String message,
    Map<String, Object?>? resulting,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': message,
      'data': <String, Object?>{
        'store_id': 7,
        'outcome': outcome,
        'message': message,
        'product_id': 31,
        'variant_id': 0,
        'line': resulting ?? line(recorded: 9),
      },
    };
  }

  Future<ApiStub> pump(
    WidgetTester tester, {
    Object? list,
    Object? count,
    Object? adjust,
    int listStatus = 200,
    int? productId,
    String? productName,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    /* ORDER IS LOAD-BEARING, exactly as in `warehouse_screen_test`: the stub matches a path
       FRAGMENT and `stocktake` is a prefix of both write paths, so a list rule registered first
       would answer every call with the list body and this file would be testing one endpoint
       three times. */
    final ApiStub api = ApiStub()
      ..on('stocktake/count', count ?? wrote(outcome: 'counted', message: 'Saved that count.'))
      ..on('stocktake/adjust',
          adjust ?? wrote(outcome: 'adjusted', message: 'Adjusted that figure.'))
      ..on('stocktake?store_id', list ?? listBody(), status: listStatus);

    await pumpScreen(
      tester,
      StocktakeScreen(productId: productId, productName: productName),
      api: api,
      combination: combination,
    );

    return api;
  }

  testWidgets('it asks the stocktake door for this store and shows what came back',
      (tester) async {
    final ApiStub api = await pump(tester);

    expect(api.sawRequestFor('stocktake?store_id=7'), isTrue);
    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('the three figures are three numbers and not one', (tester) async {
    await pump(
      tester,
      list: listBody(
        products: <Object?>[
          product(own: line(recorded: 12, held: 5)),
        ],
      ),
    );

    /* `recorded` 12, `available` 7, `held` 5. They differ exactly when stock is reserved, and
       collapsing them would either hide a commitment or claim reserved units are sellable. */
    expect(find.text('12'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('a refusal with nothing on screen shows the sentence and offers a retry',
      (tester) async {
    await pump(tester, list: refusal('Permission denied.'));

    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text('Permission denied.'), findsOneWidget);
  });

  testWidgets('no store selected is its own sentence, not the permission one', (tester) async {
    /* TWO REFUSALS, TWO REMEDIES. An operator who has chosen no merchant is not a merchant who
       lacks permission, and the server names them apart precisely so the screen can. */
    await pump(tester, list: refusal('No store is selected.'));

    expect(find.text('No store is selected.'), findsOneWidget);
    expect(find.text('Permission denied.'), findsNothing);
  });

  testWidgets('an empty catalogue is an empty state and not an error', (tester) async {
    await pump(tester, list: listBody(products: <Object?>[], total: 0));

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.byType(ErrorState), findsNothing);
  });

  testWidgets('read only shows the figures, withholds the forms, and says so', (tester) async {
    await pump(tester, list: listBody(mayWrite: false));

    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(find.text('Count'), findsNothing);
    expect(find.text('Adjust'), findsNothing);
    expect(
      find.textContaining('see these figures but not change them'),
      findsOneWidget,
    );
  });

  testWidgets('a principal who may write is offered both forms', (tester) async {
    await pump(tester);

    expect(find.text('Count'), findsOneWidget);
    expect(find.text('Adjust'), findsOneWidget);
  });

  testWidgets('a missing history table is reported and the forms stay offered', (tester) async {
    /* THE HISTORY IS NOT THE WRITE. `stock_corrections` may be absent on an installation whose
       migration has not been run, and the counts still apply. Withholding the form here would be
       withholding a working feature over a missing audit table. */
    await pump(tester, list: listBody(recordInstalled: false));

    expect(find.textContaining('not keeping a history'), findsOneWidget);
    expect(find.text('Count'), findsOneWidget);
  });

  testWidgets('a matrix product lists its options and says it sells from them', (tester) async {
    await pump(
      tester,
      list: listBody(
        products: <Object?>[
          product(
            variantProduct: true,
            variants: <Object?>[variant(), variant(id: 56, label: 'Small', recorded: 3)],
          ),
        ],
      ),
    );

    expect(find.text('Large'), findsOneWidget);
    expect(find.text('Small'), findsOneWidget);
    expect(find.textContaining('sells from its options'), findsOneWidget);
  });

  testWidgets('the over-committed sentence is printed as the server sent it', (tester) async {
    /* THE SERVER INTERPOLATES ITS OWN COUNT. The web screen prints the same key, so one situation
       is explained in one wording on both surfaces -- and a screen that re-derived the sentence
       from the numbers would be a second place for that arithmetic to be wrong. */
    await pump(
      tester,
      list: listBody(
        products: <Object?>[
          product(
            own: line(
              recorded: 2,
              held: 9,
              overCommitted: 7,
              sentence: '7 units are promised that the shelf does not hold.',
            ),
          ),
        ],
      ),
    );

    expect(
      find.text('7 units are promised that the shelf does not hold.'),
      findsOneWidget,
    );
  });

  testWidgets('a figure whose two readers disagree is published rather than swallowed',
      (tester) async {
    await pump(
      tester,
      list: listBody(
        products: <Object?>[
          product(own: line(reservedAgrees: false)),
        ],
      ),
    );

    expect(find.textContaining('disagree'), findsOneWidget);
  });

  testWidgets('a count that agreed reports the server sentence, not an update', (tester) async {
    /* THE TRAP THIS FILE EXISTS FOR. `unchanged` is `status: 1` and wrote nothing. The screen
       prints the server's own words; "Saved that count." for an unchanged count would be telling
       a merchant something untrue about their stock. */
    final ApiStub api = await pump(
      tester,
      count: wrote(
        outcome: 'unchanged',
        message: 'Your count matches the recorded figure, so nothing was changed.',
        resulting: line(recorded: 12),
      ),
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('Count'));
      await pumpFrames(tester);
      await tester.enterText(find.byType(TextField).last, '12');
      await pumpFrames(tester);
      await tester.tap(find.text('Save the count'));
      await pumpFrames(tester, frames: 20);
    });

    expect(api.sawRequestFor('stocktake/count'), isTrue);
    expect(
      find.text('Your count matches the recorded figure, so nothing was changed.'),
      findsOneWidget,
    );
  });

  testWidgets('a refused write still repaints the figure the refusal carried', (tester) async {
    /* `figure_moved` IS A REFUSAL WITH THE TRUTH IN IT. Somebody sold a unit between the read and
       the submission, so the count was rejected -- and the body carries the figure as it now
       stands. A screen that only repainted on success would leave the merchant looking at the
       number their count was rejected against. */
    final ApiStub api = await pump(
      tester,
      count: <String, Object?>{
        'status': 0,
        'message': 'The recorded figure changed while you were counting. Count again.',
        'data': <String, Object?>{
          'store_id': 7,
          'outcome': 'figure_moved',
          'message': 'The recorded figure changed while you were counting. Count again.',
          'product_id': 31,
          'variant_id': 0,
          'line': line(recorded: 11),
        },
      },
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('Count'));
      await pumpFrames(tester);
      await tester.enterText(find.byType(TextField).last, '12');
      await pumpFrames(tester);
      await tester.tap(find.text('Save the count'));
      await pumpFrames(tester, frames: 20);
    });

    expect(api.sawRequestFor('stocktake/count'), isTrue);
    expect(find.textContaining('Count again.'), findsWidgets);
    expect(find.text('11'), findsWidgets);
  });

  testWidgets('one product opens on that product alone', (tester) async {
    final ApiStub api = await pump(
      tester,
      productId: 31,
      productName: 'Aleppo Soap',
      list: listBody(
        products: <Object?>[
          product(),
          product(id: 44, name: 'Damascus Rose'),
        ],
      ),
    );

    expect(api.sawRequestFor('stocktake?store_id=7'), isTrue);
    expect(find.text('Damascus Rose'), findsNothing);
    /* The name arrives twice when the screen is opened from one product -- once in the app bar,
       once on the card -- which is the point: the heading says which product is being counted. */
    expect(find.text('Aleppo Soap'), findsWidgets);
  });

  testWidgets('it renders in Arabic without falling back to the English copy', (tester) async {
    await pump(
      tester,
      combination: const GoldenCombination(
        'light-rtl',
        dark: false,
        direction: TextDirection.rtl,
      ),
    );

    expect(find.text('جرد الرفّ'), findsWidgets);
    expect(find.text('Count the shelf'), findsNothing);
  });

  testWidgets('it renders in dark without an unreadable surface', (tester) async {
    await pump(
      tester,
      combination: const GoldenCombination(
        'dark-ltr',
        dark: true,
        direction: TextDirection.ltr,
      ),
    );

    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

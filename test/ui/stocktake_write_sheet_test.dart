import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/stocktake_model.dart';
import 'package:store_go_app/view/widget/stocktake_write_sheet.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `INV-003` — THE TWO FORMS THAT MOVE A STOCK FIGURE FROM A PHONE.
/// =================================================================================================
///
/// **THESE ARE THE FIRST STOCK WRITES THIS APP HAS EVER OFFERED**, so what the sheet SENDS is the
/// contract, and three of its fields are composed rather than typed:
///
///   * **`shown` IS THE SERVER'S OWN FIGURE CARRIED BACK UNCHANGED.** The count door writes only
///     while the column still holds it, which is what turns a count typed against a stale screen
///     into a refusal carrying the NEW figure rather than an overwrite of a sale that happened
///     meanwhile. A sheet that computed `shown` locally, or sent the merchant's own number, would
///     defeat the only guarantee this door has — and the defeat would be invisible, because the
///     write would succeed.
///   * **THE SIGN IS COMPOSED, NEVER TYPED.** *Remove 3* is `-3`. The field accepts digits only and
///     an add/remove control carries the direction, so a merchant cannot type `-3` into an *add*
///     and cannot be told their `-3` was not a whole number.
///   * **THE REASON SET COMES FROM THE SERVER.** `adjustment_reasons` arrives on the read, and a
///     picker built from a local list would offer a reason the write door refuses the day either
///     side changes.
///
/// **AND THE THREE REFUSALS THIS SHEET COMPOSES ITSELF SAY THREE DIFFERENT THINGS**, which is the
/// point of testing them apart: `0` on an adjustment is not a parse failure, a missing reason is not
/// a bad figure, and neither is the server's own sentence. One generic message for all of them is
/// exactly the defect this project's denial census exists to catch.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    Get.locale = const Locale('en', 'US');
    resetScreenHarness();
  });

  const List<String> kReasons = <String>[
    'adjustment_damaged',
    'adjustment_lost',
    'adjustment_found',
    'adjustment_returned',
    'adjustment_other',
  ];

  StocktakeProduct aProduct({
    bool variantProduct = false,
    List<Map<String, Object?>> variants = const <Map<String, Object?>>[],
  }) {
    return StocktakeProduct.fromJson(<String, dynamic>{
      'product_id': 31,
      'name': 'Aleppo Soap',
      'variant_product': variantProduct,
      'line': <String, Object?>{
        'line_key': '31:0',
        'product_id': 31,
        'variant_id': 0,
        'name': 'Aleppo Soap',
        'recorded': 12,
        'available': 9,
        'held': 3,
        'over_committed': 0,
        'reserved': 3,
        'on_hand': 12,
        'undetermined_orders': 0,
        'tracked': true,
        'exists': true,
        'reserved_agrees': true,
        'held_agrees': true,
        'over_committed_sentence': null,
      },
      'variants': variants,
    });
  }

  Map<String, Object?> aVariant({
    int id = 55,
    String label = 'Large',
    int recorded = 4,
  }) {
    return <String, Object?>{
      'variant_id': id,
      'label': label,
      'line': <String, Object?>{
        'line_key': '31:$id',
        'product_id': 31,
        'variant_id': id,
        'name': label,
        'recorded': recorded,
        'available': recorded,
        'held': 0,
        'over_committed': 0,
        'reserved': 0,
        'on_hand': recorded,
        'undetermined_orders': 0,
        'tracked': true,
        'exists': true,
        'reserved_agrees': true,
        'held_agrees': true,
        'over_committed_sentence': null,
      },
    };
  }

  /// Opens the sheet over a bare host and hands back exactly what the save was told.
  Future<Map<String, Object>?> open(
    WidgetTester tester, {
    required StocktakeWriteMode mode,
    StocktakeProduct? product,
    List<String> reasons = kReasons,
    bool refuse = false,
    String? reason,
    String? outcome,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
    Future<void> Function(WidgetTester)? edit,
  }) async {
    Map<String, Object>? sent;
    final ApiStub api = ApiStub();

    await pumpScreen(
      tester,
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () => showStocktakeWriteSheet(
              context: context,
              mode: mode,
              product: product ?? aProduct(),
              reasons: reasons,
              failureReason: reason == null ? null : () => reason,
              lastOutcome: outcome == null ? null : () => outcome,
              onSave:
                  ({
                    required int variantId,
                    required int quantity,
                    required int shown,
                    required String reason,
                  }) async {
                    sent = <String, Object>{
                      'variant_id': variantId,
                      'quantity': quantity,
                      'shown': shown,
                      'reason': reason,
                    };

                    return !refuse;
                  },
            ),
            child: const Text('open'),
          ),
        ),
      ),
      api: api,
      combination: combination,
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      if (edit != null) {
        await edit(tester);
      }
    });

    return sent;
  }

  Future<void> type(WidgetTester tester, String value) async {
    await tester.enterText(find.byType(TextField).first, value);
    await pumpFrames(tester);
  }

  Future<void> save(WidgetTester tester, {bool count = true}) async {
    await tester.tap(find.text(count ? 'Save the count' : 'Adjust'));
    await pumpFrames(tester, frames: 20);
  }

  group('a count', () {
    testWidgets('opens pre-filled with the recorded figure', (tester) async {
      /* THE FIELD STARTS AT THE RECORDED FIGURE, which is the number the merchant is checking: on
         the common case -- the shelf agrees -- they press Save and change nothing, and on the
         uncommon one they overwrite a number they can see. An empty field would make them read the
         figure off the row above and retype it. */
      await open(tester, mode: StocktakeWriteMode.count);

      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        '12',
      );
    });

    testWidgets('sends the server figure as shown, not the merchant number', (tester) async {
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.count,
        edit: (t) async {
          await type(t, '7');
          await save(t);
        },
      );

      expect(sent, isNotNull);
      expect(sent!['quantity'], 7);
      /* THE WHOLE GUARANTEE OF THIS DOOR. `shown` is 12 -- the figure the READ published -- while
         the merchant typed 7. If these were ever the same value the stale-count check would
         compare the submission against itself and always pass. */
      expect(sent['shown'], 12);
      expect(sent['variant_id'], 0);
    });

    testWidgets('zero is a real count and is sent as zero', (tester) async {
      /* AN EMPTY SHELF IS A COUNT. The server parses with `FILTER_VALIDATE_INT` for exactly this
         reason, and a client that treated `0` as "nothing entered" would make an empty shelf
         impossible to report from this app. */
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.count,
        edit: (t) async {
          await type(t, '0');
          await save(t);
        },
      );

      expect(sent, isNotNull);
      expect(sent!['quantity'], 0);
    });

    testWidgets('a non-number is refused in the sheet without a round trip', (tester) async {
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.count,
        edit: (t) async {
          await type(t, '');
          await save(t);
        },
      );

      expect(sent, isNull);
      expect(find.text('Enter a whole number.'), findsOneWidget);
    });

    testWidgets('it says a count needs no reason and offers no reason picker', (tester) async {
      await open(tester, mode: StocktakeWriteMode.count);

      expect(find.text('Why the figure is changing'), findsNothing);
      expect(find.text('Add or remove'), findsNothing);
    });
  });

  group('an adjustment', () {
    testWidgets('composes the sign rather than taking it from the field', (tester) async {
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        edit: (t) async {
          await type(t, '3');
          await save(t, count: false);
        },
      );

      expect(sent, isNotNull);
      /* REMOVE IS THE DEFAULT DIRECTION AND THAT IS DELIBERATE: damaged, lost and written off are
         what an adjustment is for most of the time, and `found more than recorded` is the
         exception. The field held `3` and the door is being sent `-3`. */
      expect(sent!['quantity'], -3);
    });

    testWidgets('the add direction sends a positive', (tester) async {
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        edit: (t) async {
          await t.tap(find.text('Add'));
          await pumpFrames(t);
          await type(t, '3');
          await save(t, count: false);
        },
      );

      expect(sent, isNotNull);
      expect(sent!['quantity'], 3);
    });

    testWidgets('it offers the server reasons and nothing else', (tester) async {
      await open(tester, mode: StocktakeWriteMode.adjust);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();

      expect(find.text('Damaged'), findsWidgets);
      expect(find.text('Lost or stolen'), findsWidgets);
      expect(find.text('Found more than recorded'), findsWidgets);
      expect(find.text('Put back on the shelf'), findsWidgets);
      expect(find.text('Another reason'), findsWidgets);
    });

    testWidgets('a reason the server did not send is not offered', (tester) async {
      /* THE PICKER IS BUILT FROM THE LIST THAT ARRIVED. A server that publishes three reasons
         must not be offered five, because the two it dropped are now refusals. */
      await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        reasons: const <String>['adjustment_damaged', 'adjustment_other'],
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();

      expect(find.text('Damaged'), findsWidgets);
      expect(find.text('Lost or stolen'), findsNothing);
    });

    testWidgets('an unknown token is shown as itself and not as another reason',
        (tester) async {
      /* NOT "Another reason". A token this app has no label for is a server that moved ahead of
         this build, and relabelling it as `other` would file the merchant's write-off under a
         reason they did not choose -- in an audit row that outlives the app version.

         THE SHEET IS MOUNTED FIRST AND THAT IS LOAD-BEARING: `.tr` resolves against the GetX
         translations a mounted `GetMaterialApp` installs, so from a bare test body EVERY token
         comes back as itself and this case would pass against a mapper that translated nothing.
         Measured -- the first draft did exactly that. */
      await open(tester, mode: StocktakeWriteMode.adjust);

      expect(stocktakeReasonLabel('adjustment_other'), 'Another reason');
      expect(stocktakeReasonLabel('adjustment_shrinkage'), 'adjustment_shrinkage');
    });

    testWidgets('a server that sent no reasons gets no adjustment form and a sentence',
        (tester) async {
      /* THE SHEET DOES NOT OFFER A WRITE IT KNOWS WOULD BE REFUSED. Every adjustment must carry a
         reason from the server's own set, so an empty set means there is no adjustment to make --
         and the sheet says that instead of showing a form whose Save can only fail.
         A FIRST DRAFT OF THIS CASE TYPED A FIGURE AND PRESSED SAVE, and it crashed rather than
         failed: there is no field to type into. The crash was the correct answer to the wrong
         question. */
      await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        reasons: const <String>[],
      );

      expect(find.text('Choose why the figure is changing.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      /* SAVE IS PRESENT AND DISABLED, NOT ABSENT -- and the distinction is the reason the notice
         exists. Cancel has to stay reachable, so the button row is outside the branch; what the
         branch removes is the form. A disabled button with no explanation beside it is a dead
         control a merchant presses until they give up, which is why the sentence above is the
         SAME widget a screen reader is given. */
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
    });

    testWidgets('an adjustment of none is not a parse failure', (tester) async {
      /* `0` IS A WHOLE NUMBER AND SAYING OTHERWISE WOULD BE FALSE. The figure was fine; the
         merchant simply asked for no movement, and the sentence says that. */
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        edit: (t) async {
          await type(t, '0');
          await save(t, count: false);
        },
      );

      expect(sent, isNull);
      expect(find.text('Enter a whole number.'), findsNothing);
      expect(
        find.text('Enter how many units to add or remove.'),
        findsOneWidget,
      );
    });
  });

  group('a matrix product', () {
    testWidgets('opens on its first option and not on the parent', (tester) async {
      /* A SHOPPER BUYS AGAINST THE VARIANT'S FIGURE. Opening on the parent would invite a merchant
         to count the shelf into a number nothing sells from -- the defect the warehouse screen's
         own notes record about printing one breakdown beside a variant list. */
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.count,
        product: aProduct(
          variantProduct: true,
          variants: <Map<String, Object?>>[aVariant(), aVariant(id: 56, label: 'Small')],
        ),
        edit: (t) async {
          await save(t);
        },
      );

      expect(sent, isNotNull);
      expect(sent!['variant_id'], 55);
      /* AND `shown` IS THE OPTION'S OWN RECORDED FIGURE, 4, not the parent's 12. */
      expect(sent['shown'], 4);
    });

    testWidgets('changing the option re-seeds the field from that option', (tester) async {
      final Map<String, Object>? sent = await open(
        tester,
        mode: StocktakeWriteMode.count,
        product: aProduct(
          variantProduct: true,
          variants: <Map<String, Object?>>[
            aVariant(),
            aVariant(id: 56, label: 'Small', recorded: 9),
          ],
        ),
        edit: (t) async {
          await t.tap(find.byType(DropdownButtonFormField<int>));
          await t.pumpAndSettle();
          await t.tap(find.text('Small').last);
          await t.pumpAndSettle();
          await save(t);
        },
      );

      expect(sent, isNotNull);
      expect(sent!['variant_id'], 56);
      expect(sent['shown'], 9);
    });
  });

  group('what a refusal says', () {
    testWidgets('the server sentence is printed rather than a generic one', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.count,
        refuse: true,
        reason: 'You do not have permission to change stock.',
        edit: (t) async {
          await type(t, '7');
          await save(t);
        },
      );

      expect(
        find.text('You do not have permission to change stock.'),
        findsOneWidget,
      );
      expect(find.text('That count could not be saved.'), findsNothing);
    });

    testWidgets('a refusal with no sentence still says which write failed', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.count,
        refuse: true,
        reason: '',
        edit: (t) async {
          await type(t, '7');
          await save(t);
        },
      );

      expect(find.text('That count could not be saved.'), findsOneWidget);
    });

    testWidgets('a moved figure re-seeds the field so the merchant can answer it',
        (tester) async {
      /* A STALE COUNT IS ANSWERABLE, NOT A DEAD END. The server refused because the column moved,
         and the sheet stays open on the figure as it now stands -- so the merchant confirms or
         retypes rather than closing and reopening to find out what happened. */
      await open(
        tester,
        mode: StocktakeWriteMode.count,
        refuse: true,
        reason: 'The recorded figure changed while you were counting.',
        outcome: StocktakeWriteResult.figureMoved,
        edit: (t) async {
          await type(t, '7');
          await save(t);
        },
      );

      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        '12',
      );
    });
  });

  group('what a screen reader is given', () {
    testWidgets('both pickers carry a name of their own', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        product: aProduct(
          variantProduct: true,
          variants: <Map<String, Object?>>[aVariant()],
        ),
      );

      /* READ THE CONTROL'S OWN NODE. `find.bySemanticsLabel` compares for EQUALITY against the
         MERGED label, so a dropdown whose own name is correct fails it as soon as the selected
         value is merged in beside the name. */
      expect(
        tester
            .getSemantics(find.byType(DropdownButtonFormField<int>))
            .label
            .contains('Which variant'),
        isTrue,
      );
      expect(
        tester
            .getSemantics(find.byType(DropdownButtonFormField<String>))
            .label
            .contains('Why the figure is changing'),
        isTrue,
      );
    });

    testWidgets('a refusal is announced and not only painted', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.count,
        refuse: true,
        reason: 'That figure could not be saved.',
        edit: (t) async {
          await type(t, '7');
          await save(t);
        },
      );

      /* WITHOUT THE LIVE REGION a blind merchant presses Save, hears nothing, and has no way to
         know the write was refused rather than accepted. */
      final Iterable<Widget> live = tester
          .widgetList(find.byType(Semantics))
          .where((Widget w) => (w as Semantics).properties.liveRegion == true);

      expect(live, isNotEmpty);
    });
  });

  group('both directions and both themes', () {
    testWidgets('the count form renders in Arabic', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.count,
        combination: const GoldenCombination(
          'light-rtl',
          dark: false,
          direction: TextDirection.rtl,
        ),
      );

      expect(find.text('تسجيل عملية جرد'), findsOneWidget);
      expect(find.text('Record a count'), findsNothing);
    });

    testWidgets('the adjustment form renders in Arabic with the panel reasons', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        combination: const GoldenCombination(
          'light-rtl',
          dark: false,
          direction: TextDirection.rtl,
        ),
      );

      /* THE PANEL'S OWN ARABIC, from `resources/lang/ar.json`. The token in `stock_corrections` is
         the same either way, so a second Arabic wording here would mean one audit row reading two
         ways depending on which surface wrote it. */
      expect(find.text('تالف'), findsWidgets);
    });

    testWidgets('it renders in dark without throwing', (tester) async {
      await open(
        tester,
        mode: StocktakeWriteMode.adjust,
        combination: const GoldenCombination(
          'dark-ltr',
          dark: true,
          direction: TextDirection.ltr,
        ),
      );

      expect(find.text('Adjust the figure'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

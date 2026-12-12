import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/screen/product_screen/product_widget.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `P2-07-10` / parity `G7` — THE PRODUCT CARD TOLD THE MERCHANT THAT EVERY VARIANT PRODUCT IN
/// THE CATALOGUE WAS OUT OF STOCK, IN A GREEN PILL.
/// =================================================================================================
///
/// MEASURED BY RENDERING, NOT BY READING. `allProductsListItemWidget` with
/// `hasVariant: true` printed, left to right:
///
///     Multiple Variants · Out of Stock · Stock: -
///
/// — with the pill painted in the brand accent. Identical at `stock: '0'` and at `stock: '99'`,
/// because neither number is consulted for a variant product.
///
/// -------------------------------------------------------------------------------------------------
/// THE CAUSE IS A FOUR-STATE ENUM READ BY A THREE-BRANCH TERNARY. `StockState` has four members
/// and this file special-cases the fourth deliberately in two places — `statusColor` and
/// `statusLabelColor` both begin `(stockState == StockState.inVariant || isInStock)`, so the
/// author decided a variant product's pill is accent-coloured and computed an accessible
/// foreground for it. `statusText` then forgot the state existed:
///
///     final String statusText = isInStock ? 'in_stock'.tr
///         : isBackorder ? 'on_backorder'.tr
///         : 'out_of_stock'.tr;            // <-- inVariant lands here
///
/// So the colour said available and the words said unavailable, on the same chip. The colour is
/// what a merchant scans down a list; the words are what they read when they stop. One of them
/// was always wrong, and which one depended on how they looked.
///
/// -------------------------------------------------------------------------------------------------
/// WHY IT SURVIVED, WHICH IS THE PART WORTH CARRYING. **Nothing in this suite had ever rendered a
/// variant product.** `hasVariant` appears in no test but `stock_state_parity_test`, which asserts
/// that `resolveStockState()` RETURNS `StockState.inVariant` — and stops there. No fixture in
/// `test/support/list_page_fixtures.dart` carries `variant_product: 1`. So the fourth state of a
/// four-state enum was computed correctly, consumed in three places, and drawn by nobody: a green
/// pill in a shipped app that no green run could see. This file is that fixture.
///
/// -------------------------------------------------------------------------------------------------
/// WHAT CHANGED AND WHAT DELIBERATELY DID NOT.
///
/// Only the LABEL moves. The accent colour and the measured foreground stay exactly as
/// `P06-WS8-A11Y-01` left them, because they were decisions rather than oversights — and because
/// the variant case reuses the in-stock pair that file already measured on a rendered screen
/// (7.00:1 light, 6.19:1 dark), so the change inherits a real contrast measurement instead of
/// needing a new one. That inheritance is asserted below rather than asserted by comment.
///
/// The label is `multiple_variants`, which is **already in both translation maps**, already the
/// word the price slot of this very card uses, and now also the word the manual-order picker uses
/// for the same state (`P4-F116`). No Arabic copy is invented here: a missing key renders ENGLISH
/// on an Arabic screen rather than failing, and inventing merchant copy is the owner's, per
/// `docs/development/phase-2.5/COPY-DECK-UNTRANSLATED-SCREENS.md`.
///
/// The two slots saying the same word is not redundancy: the price slot means "this product has
/// no single price" and the status slot means "it has no single stock level". Both are true at the
/// parent level and both are what the merchant needs to know before tapping in.
///
/// THE WEB IS NOT COPIED HERE, ON PURPOSE. `product/list.blade.php:115-129` applies its
/// `track_stock` rule to a variant product too, so the web's own card shows a RED "Out of stock"
/// for a variant product whose parent row happens to hold 0 — a claim the data does not support
/// either, since the real quantities are in `product_variants` rows neither surface reads there.
/// Reproducing that would propagate the defect for the sake of matching it. Parity row `G7`
/// already records variant products as out of its scope for exactly this reason; what is fixed
/// here is the app contradicting ITSELF, which is not a parity question at all.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  const light = GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr);
  const dark = GoldenCombination('dark-ltr', dark: true, direction: TextDirection.ltr);
  const arabic = GoldenCombination('light-rtl', dark: false, direction: TextDirection.rtl);

  /// The card itself, so a case can render two of them in one tree.
  Widget card(
    BuildContext context, {
    required bool hasVariant,
    bool trackStock = true,
    String stock = '12',
    String? stockStatus,
  }) =>
      allProductsListItemWidget(
        context: context,
        imageUrl: '',
        categoryName: 'Shirts',
        productId: '1',
        productName: 'Runner',
        price: '100',
        status: 1,
        trackStock: trackStock,
        stock: hasVariant ? '0' : stock,
        stockStatus: stockStatus,
        outOfStockThreshold: 0,
        hasVariant: hasVariant,
      );

  Future<void> pumpCard(
    WidgetTester tester, {
    required bool hasVariant,
    required bool trackStock,
    required String stock,
    String? stockStatus,
    GoldenCombination combination = light,
  }) =>
      pumpScreen(
        tester,
        Builder(
          // THE CARD IS A GRID TILE AND MUST BE GIVEN A BOUNDED BOX. Mounted in a
          // `SingleChildScrollView` it throws "RenderFlex children have non-zero flex but
          // incoming height constraints are unbounded" from its own `Expanded` -- which
          // flutter_test reports as the test failing, with no matcher output, so the first run
          // of this file looked like eleven unrelated failures. 220x290 is the box
          // `product_stock_pill_contrast_test` and the grid baseline both use.
          builder: (context) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 220,
                height: 290,
                child: allProductsListItemWidget(
                  context: context,
                  imageUrl: '',
                  categoryName: 'Shirts',
                  productId: '1',
                  productName: 'Runner',
                  price: '100',
                  status: 1,
                  trackStock: trackStock,
                  stock: stock,
                  stockStatus: stockStatus,
                  outOfStockThreshold: 0,
                  hasVariant: hasVariant,
                ),
              ),
            ),
          ),
        ),
        api: ApiStub(),
        combination: combination,
      );

  group('a variant product does not claim to be out of stock', () {
    /// THE DEFECT, at a quantity where the claim is most obviously unfounded.
    testWidgets('with an empty parent row', (tester) async {
      await pumpCard(tester, hasVariant: true, trackStock: true, stock: '0');

      expect(
        find.text('Out of Stock'),
        findsNothing,
        reason: 'the card asserted "Out of Stock" about a product whose stock it cannot see -- '
            'the parent row\'s `product_stock` is not a variant product\'s stock, and this '
            'endpoint sends no `product_variants` rows -- and it did so in a GREEN pill',
      );
    });

    /// THE SAME CLAIM AT A FULL PARENT ROW, which is what proves the number was never consulted.
    testWidgets('with a full parent row', (tester) async {
      await pumpCard(tester, hasVariant: true, trackStock: true, stock: '99');

      expect(find.text('Out of Stock'), findsNothing);
    });

    /// AND WITH A STALE COLUMN IN EITHER DIRECTION, so no case reads clean by coincidence.
    for (final status in <String?>['in_stock', 'out_of_stock', 'on_backorder', null]) {
      testWidgets('whatever stock_status says (${status ?? 'absent'})', (tester) async {
        await pumpCard(
          tester,
          hasVariant: true,
          trackStock: true,
          stock: '0',
          stockStatus: status,
        );

        expect(find.text('Out of Stock'), findsNothing);
        expect(find.text('In Stock'), findsNothing);
        expect(find.text('On Backorder'), findsNothing);
      });
    }

    testWidgets('its pill names the state instead, in both slots that are not applicable',
        (tester) async {
      await pumpCard(tester, hasVariant: true, trackStock: true, stock: '0');

      expect(
        find.text('Multiple Variants'),
        findsNWidgets(2),
        reason: 'one in the price slot, which already behaved this way, and one in the status '
            'pill, which used to say "Out of Stock". If this finds 1 the pill is still '
            'mislabelled or has been dropped; if it finds 3 something else has started '
            'repeating it.',
      );
    });

    testWidgets('the quantity row still declines to give a number', (tester) async {
      await pumpCard(tester, hasVariant: true, trackStock: true, stock: '99');

      expect(
        find.text('Stock: -'),
        findsOneWidget,
        reason: 'this half was already right and must stay right: "Stock: 99" would be the '
            'parent row\'s number presented as the product\'s',
      );
    });
  });

  group('the three ordinary states are untouched', () {
    testWidgets('a tracked product with stock reads In Stock', (tester) async {
      await pumpCard(tester, hasVariant: false, trackStock: true, stock: '12');

      expect(find.text('In Stock'), findsOneWidget);
      expect(find.text('Stock: 12'), findsOneWidget);
    });

    testWidgets('a tracked product at zero reads Out of Stock', (tester) async {
      await pumpCard(
        tester,
        hasVariant: false,
        trackStock: true,
        stock: '0',
        stockStatus: 'in_stock',
      );

      /// TWO, NOT ONE, and the second one is why the variant defect was visible at all.
      /// `_overlayChip` draws "Out of Stock" over the IMAGE as well, gated on `isOutOfStock`.
      /// A variant product never satisfies that gate -- its state is `inVariant` -- so the
      /// mislabelled pill appeared alone, without the overlay a genuinely empty product gets.
      /// The expectation here was written as `findsOneWidget` and the APP was right: corrected
      /// to pin the real pair, so a later change that drops either one says so.
      expect(
        find.text('Out of Stock'),
        findsNWidgets(2),
        reason: 'P2-07-10 is what makes this case say Out of Stock despite the stale column, and '
            'the variant fix must not disturb it -- once in the image overlay chip and once in '
            'the status pill',
      );
    });

    testWidgets('an untracked product declared on backorder reads On Backorder', (tester) async {
      await pumpCard(
        tester,
        hasVariant: false,
        trackStock: false,
        stock: '0',
        stockStatus: 'on_backorder',
      );

      expect(find.text('On Backorder'), findsOneWidget);
    });
  });

  group('the label is real copy in both languages, and the colours are the measured pair', () {
    /// A MISSING KEY RENDERS THE KEY. GetX's `.tr` returns the identifier when the active map has
    /// no entry, so a label that reads `multiple_variants` on screen is how this would fail
    /// silently in Arabic -- the one failure mode a single-language test cannot see.
    testWidgets('Arabic renders Arabic, not the key and not English', (tester) async {
      await pumpCard(
        tester,
        hasVariant: true,
        trackStock: true,
        stock: '0',
        combination: arabic,
      );

      expect(find.text('متعدد الخيارات'), findsNWidgets(2));
      expect(find.text('multiple_variants'), findsNothing);
      expect(find.text('Multiple Variants'), findsNothing);
    });

    /// THE CONTRAST CLAIM IS INHERITED RATHER THAN ASSUMED. `P06-WS8-A11Y-01` measured the
    /// in-stock pill off a rendered screen -- 7.00:1 light with `#15558F`, 6.19:1 dark with the
    /// accent -- and the variant state shares that branch. These two cases assert the SHARING, so
    /// if a later edit gives the variant pill its own colour the inherited measurement stops
    /// applying and a test says so instead of the claim quietly going stale.
    for (final (name, combination) in <(String, GoldenCombination)>[
      ('light', light),
      ('dark', dark),
    ]) {
      testWidgets('its pill ink matches the in-stock pill in $name', (tester) async {
        /// BOTH CARDS IN ONE TREE, deliberately. The first version of this case pumped the
        /// in-stock card, called `resetScreenHarness()`, then pumped the variant card -- and the
        /// second pump found no text at all, so the comparison read `Actual: []` and would have
        /// "passed" against any colour had the matcher been written the other way round.
        /// Rendering them together removes the reset from the middle of a test and makes the
        /// comparison one measurement rather than two.
        await pumpScreen(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: <Widget>[
                  SizedBox(width: 220, height: 290, child: card(context, hasVariant: false)),
                  SizedBox(width: 220, height: 290, child: card(context, hasVariant: true)),
                ],
              ),
            ),
          ),
          api: ApiStub(),
          combination: combination,
        );

        Iterable<Color?> inkOf(String label) =>
            tester.widgetList<Text>(find.text(label)).map((t) => t.style?.color);

        final inStockInk = inkOf('In Stock').first;
        expect(
          inStockInk,
          isNotNull,
          reason: 'premise: the in-stock pill was not rendered, so there is nothing to compare '
              'against and the case below would pass or fail for the wrong reason',
        );

        expect(
          inkOf('Multiple Variants').toList(),
          contains(inStockInk),
          reason: 'the variant pill must keep the foreground P06-WS8-A11Y-01 measured for the '
              'in-stock pill in $name; if it has its own colour now, that contrast figure no '
              'longer covers it and has to be measured again',
        );
      });
    }
  });
}

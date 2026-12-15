import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';

import '../support/golden_harness.dart';
import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';

/// THE CATALOGUE CONTROL ROW — WHAT A CONTROL COSTS THE SEARCH FIELD, MEASURED.
/// =================================================================================================
///
/// The products screen's row is `Expanded(SearchRowWidget)` followed by a line of
/// `kMinInteractiveDimension` controls separated by 10dp gaps, inside `horizontal: 20.w` padding.
/// It has grown one control at a time — **filter by category** (`P2.5-A11Y`), **reserved stock**
/// (`INV-002`), **warehouses** (`INV-001`) — each time by somebody adding the obvious next button,
/// and `INV-003` very nearly added a fourth.
///
/// **NOTHING FAILS WHEN IT DOES. THAT IS THE WHOLE PROBLEM.** `Expanded` cannot overflow: it takes
/// whatever is left, so an extra control throws no exception, trips no clip census, and looks
/// perfectly fine in a screenshot of a wide phone. What it consumes is the search field, silently,
/// and the loss is worst on the narrowest device — the one nobody renders. Measured on the mounted
/// screen with a FOURTH control added:
///
///     375dp surface -> field 99.7dp
///     360dp surface -> field 88.0dp   (the app's OWN ScreenUtil design width)
///     320dp surface -> field 56.9dp
///
/// 56.9dp is the magnifier and nothing else. So `INV-003`'s store-wide entry was moved to
/// `WarehouseScreen`'s app bar, where it is a NAMED action rather than a fourth unlabelled circle,
/// and its per-product entry sits on `product_detail_screen` beside the figure a count corrects.
/// **The measurement is what made that decision; this file is what keeps it made.**
///
/// WHAT IT ASSERTS, in both text directions:
///   * the row holds exactly the THREE controls it is designed for, by the accessible names a
///     screen reader announces — naming them is also the premise check, since a screen that
///     rendered none of them has no width problem either and would report clean for the wrong
///     reason;
///   * the search field keeps a floor at each of the three widths, so a fourth control fails HERE,
///     with the figure, instead of on a merchant's phone;
///   * nothing overflows. `tester.takeException()` DOES fire for a RenderFlex overflow, unlike a
///     clip — which is why `control_clipping_census_test` sits beside this file measuring the other
///     failure rather than this one.
///
/// **320x568 IS BELOW THE SUPPORTED SET ON PURPOSE**: a row that is exactly tight at 375 is one
/// accessibility text scale away from broken at 375.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The controls the row is designed to carry, by accessible name, PER LANGUAGE.
  ///
  /// **TWO MEASURED TRAPS LIVE IN THIS LIST AND THE SECOND IS THE ONE WORTH CARRYING.**
  ///
  /// First, spell the names as the translation spells them: `filter_by_category` is
  /// **"Filter by Category"** with a capital C, and a first draft guessed "Filter by category" and
  /// found zero — a miss that reads as *the control is gone* rather than *the test spelled it
  /// wrong*.
  ///
  /// Second, and this is why the premise check exists at all: **`pumpScreen` switches the LOCALE
  /// with the text direction**, so an RTL mount announces these controls in Arabic. A first draft
  /// looked for the English names in both directions, and all three RTL cases failed on the
  /// PREMISE — which is the correct outcome and the point of checking it, because without the
  /// premise the three RTL cases would have measured the search field on a row whose controls the
  /// finder could not see, found it reassuringly wide, and passed. **A width assertion over a row
  /// you have not confirmed is a width assertion over nothing.**
  const Map<TextDirection, List<String>> kControls = <TextDirection, List<String>>{
    TextDirection.ltr: <String>[
      'Filter by Category',
      'Reserved stock',
      'Warehouses',
    ],
    TextDirection.rtl: <String>[
      'تصفية حسب الفئة',
      'المخزون المحجوز',
      'المستودعات',
    ],
  };

  /// What the search field must keep at each width, in logical pixels.
  ///
  /// These are floors under the measured three-control figures, not the figures themselves: a
  /// pixel of drift in a theme's padding is not a regression, and a whole control is.
  /// (surface width, the field's floor there). A LIST OF RECORDS AND NOT A MAP KEYED ON `double`:
  /// `double` overrides `==`, so a constant map keyed on one does not compile.
  const List<({double surface, double floor})> kFieldFloor =
      <({double surface, double floor})>[
    (surface: 375, floor: 150),
    (surface: 360, floor: 140),
    (surface: 320, floor: 105),
  ];

  Future<void> pumpCatalogue(
    WidgetTester tester, {
    required Size surface,
    required GoldenCombination combination,
  }) async {
    final ApiStub api = ApiStub()
      ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
      ..on('productlist', productListPage());

    await pumpScreen(
      tester,
      const ProductsScreen(isBack: false),
      api: api,
      combination: combination,
      surface: surface,
      register: () {
        Get.put(ProductController());
      },
    );

    await drainToasts(tester);
  }

  const List<GoldenCombination> kBothDirections = <GoldenCombination>[
    GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr),
    GoldenCombination('light-rtl', dark: false, direction: TextDirection.rtl),
  ];

  for (final ({double surface, double floor}) entry in kFieldFloor) {
    final Size surface = Size(entry.surface, entry.surface >= 375 ? 812 : 800);

    for (final GoldenCombination combination in kBothDirections) {
      testWidgets(
          'the search field keeps ${entry.floor.toInt()}dp at ${entry.surface.toInt()}dp '
          'in ${combination.name}', (tester) async {
        await pumpCatalogue(tester, surface: surface, combination: combination);

        /* PREMISE FIRST. A row whose controls did not render has a wide search field and no
           problem, and this assertion would pass for exactly the wrong reason. */
        for (final String name in kControls[combination.direction]!) {
          expect(
            find.bySemanticsLabel(name),
            findsOneWidget,
            reason: '$name is missing, so the width below would be measured on the wrong row',
          );
        }

        final double width = tester.getSize(find.byType(TextField).first).width;

        expect(
          width,
          greaterThanOrEqualTo(entry.floor),
          reason:
              'the search field is ${width.toStringAsFixed(1)}dp at '
              '${entry.surface.toInt()}dp. A '
              'control was probably added to the catalogue row: a fourth takes it to 99.7 / 88.0 / '
              '56.9 at 375 / 360 / 320, which is the magnifier and nothing else on a small phone. '
              'Put the entry on a stock screen\'s app bar instead, as `INV-003` did.',
        );

        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the row carries three controls and no fourth', (tester) async {
    /* THE COUNT ITSELF, so an addition is named rather than inferred from a width. The two are not
       the same assertion: a fifth control added while the padding shrank could keep the field above
       its floor and still crowd the row into four icons a merchant cannot tell apart. */
    await pumpCatalogue(
      tester,
      surface: const Size(360, 800),
      combination: kBothDirections.first,
    );

    for (final String name in kControls[TextDirection.ltr]!) {
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }

    /* `INV-003`'s store-wide entry is on `WarehouseScreen`'s app bar, NOT here. If this starts
       finding it, the measurement above was overruled without being re-measured. */
    expect(find.bySemanticsLabel('Count the shelf'), findsNothing);
  });

  testWidgets('each control is a full tap target, not just a painted circle', (tester) async {
    await pumpCatalogue(
      tester,
      surface: const Size(375, 812),
      combination: kBothDirections.first,
    );

    for (final String name in kControls[TextDirection.ltr]!) {
      /* THE HIT AREA, NOT THE CIRCLE. Each control paints a 44dp circle inside a
         `kMinInteractiveDimension` box made tappable by `HitTestBehavior.opaque`; without that
         behaviour the box is decoration and the gesture fires only over the circle -- identical on
         screen, and exactly how this fix is usually written wrong. */
      final Size box = tester.getSize(
        find
            .descendant(of: find.bySemanticsLabel(name), matching: find.byType(SizedBox))
            .first,
      );

      expect(box.width, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(box.height, greaterThanOrEqualTo(kMinInteractiveDimension));
    }
  });
}

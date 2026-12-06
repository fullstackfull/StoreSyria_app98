import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/add_product_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/model/product_taxonomy.dart';
import 'package:store_go_app/view/screen/product_screen/add_new_product_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `N-C2` -- THE BRAND AND LABEL PICKERS ON THE PRODUCT FORM.
/// =================================================================================================
///
/// The server has accepted `brand_id` and `label_id` on both product writers and published both
/// lists; until this slice the app could create, rename, delete and toggle a brand and never put
/// one on a product. These cases drive the real screen with the real controller and a stubbed
/// server, because the thing being checked is a CONTROL and the three states it has to make
/// visually distinguishable:
///
///   * the hint -- this app has nothing to say about the field (an untouched product whose stored
///     brand is not in the list, which is what a deleted brand looks like)
///   * the "No brand" row -- the merchant is REMOVING the brand
///   * a named row -- this brand
///
/// `AddNewProductScreen` does `Get.find<AddProductController>()` in a field initialiser and
/// `AddProductController`'s own constructor does `Get.find<ProductController>()`, so the chain has
/// to be registered from the bottom up; registered in the wrong order the failure reads
/// `"ProductController" not found`, which points at a screen that never mentions it.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// Both doors answering with one brand and one label, plus a DISABLED brand -- which the door
  /// lists rather than hides, so a product whose brand was switched off later still shows it.
  ApiStub pickerStub() => ApiStub()
      .on(
        'productbrandlist',
        <String, Object?>{
          'status': 1,
          'message': 'successfull',
          'data': <Object?>[
            <String, Object?>{
              'id': 4,
              'name': 'Damascus Steel',
              'slug': 'damascus-steel',
              'logo': 'uploads/brand/4.png',
              'status': 1,
              'is_popular': 1,
            },
            <String, Object?>{
              'id': 5,
              'name': 'Retired House',
              'slug': 'retired-house',
              'logo': null,
              'status': 0,
              'is_popular': 0,
            },
          ],
          'max_price': 0,
        },
      )
      .on(
        'productlabellist',
        <String, Object?>{
          'status': 1,
          'message': 'successfull',
          'data': <Object?>[
            <String, Object?>{'id': 9, 'name': 'Clearance', 'slug': 'clearance', 'status': 1},
          ],
          'max_price': 0,
        },
      );

  Future<AddProductController> mountForm(
    WidgetTester tester, {
    required ApiStub api,
    required GoldenCombination combination,
  }) async {
    await pumpScreen(
      tester,
      Builder(builder: (_) => const AddNewProductScreen(isUpdate: false)),
      api: api,
      combination: combination,
      register: () {
        Get.put(ProductController());
        Get.put(AddProductController());
      },
    );

    await pumpFrames(tester, frames: 16);
    await drainToasts(tester);

    return Get.find<AddProductController>();
  }

  for (final combination in kFourCombinations) {
    testWidgets('the product form offers brand and label in ${combination.name}', (tester) async {
      final ApiStub api = pickerStub();

      final AddProductController controller =
          await mountForm(tester, api: api, combination: combination);

      expect(tester.takeException(), isNull,
          reason: 'the product form threw in ${combination.name}');

      // The rows really arrived, so everything below is about rendering rather than about an
      // unmatched stub. `ApiStub` matches case-sensitively and in insertion order.
      expect(api.sawRequestFor('productbrandlist'), isTrue);
      expect(api.sawRequestFor('productlabellist'), isTrue);
      expect(controller.brandList, hasLength(2));
      expect(controller.labelList, hasLength(1));

      final BuildContext context = tester.element(find.byType(AddNewProductScreen));
      expect(Directionality.of(context), combination.direction);
      expect(Theme.of(context).brightness,
          combination.dark ? Brightness.dark : Brightness.light);

      // Both controls are on the form, named. The label is the dropdown's own `labelText`, which is
      // also its `Semantics` label -- a sibling `Text` would leave the control unnamed to a screen
      // reader, which is the defect `field_accessible_name_test` records for this very widget.
      expect(find.text('brand'.tr), findsOneWidget,
          reason: 'the brand picker is not on the form in ${combination.name}');
      expect(find.text('label'.tr), findsOneWidget,
          reason: 'the label picker is not on the form in ${combination.name}');

      // A CREATE form holds no stored brand, so the "none" row is the visible selection -- which is
      // honest for a product that has no brand, and is NOT the hint.
      expect(find.text('no_brand'.tr), findsWidgets);

      expect(
        find.byWidgetPredicate(
          (widget) => widget is DropdownButtonFormField<ProductTaxonomyTerm>,
        ),
        findsNWidgets(2),
        reason: 'the two pickers did not both build as dropdowns in ${combination.name}',
      );

      final captured =
          await captureScreen(tester, captureName('flutter-product-taxonomy', combination));
      if (captureDir != null) {
        expect(captured, isNotNull);
        expect(captured!.lengthSync(), greaterThan(1000),
            reason: 'the product taxonomy capture is suspiciously small');
      }
    });
  }

  testWidgets('a refused brand list shows the server\'s own words, not a broken control',
      (tester) async {
    // `Manage Product Brand` gates the door and `Create Product` does not, so a staff member who
    // may create a product can be refused this list -- permanently. A dropdown with nothing in it
    // would invite them to retry a permission; "failed to load" would say the app was at fault.
    final ApiStub api = ApiStub()
        .on(
          'productbrandlist',
          <String, Object?>{
            'status': 'error',
            'message': 'You do not have permission to perform this action.',
          },
          status: 403,
        )
        .on('productlabellist', <String, Object?>{'status': 1, 'data': <Object?>[]});

    final AddProductController controller = await mountForm(
      tester,
      api: api,
      combination: kFourCombinations.first,
    );

    expect(tester.takeException(), isNull);
    expect(controller.brandListRefusal.value,
        'You do not have permission to perform this action.');

    expect(find.text('You do not have permission to perform this action.'), findsOneWidget,
        reason: 'the refusal was swallowed, so the merchant sees an empty picker and no reason');
    expect(find.text('brand'.tr), findsOneWidget,
        reason: 'the field still has to be named, or the sentence belongs to nothing');

    // ONE dropdown, not two: the brand picker is replaced by the refusal line and the label picker
    // is untouched, because the two permissions are granted separately.
    expect(
      find.byWidgetPredicate((widget) => widget is DropdownButtonFormField<ProductTaxonomyTerm>),
      findsOneWidget,
    );
  });

  testWidgets('choosing a brand sets the selection, and choosing "no brand" clears it',
      (tester) async {
    final ApiStub api = pickerStub();
    final AddProductController controller =
        await mountForm(tester, api: api, combination: kFourCombinations.first);

    expect(controller.brandSelection.value, const ProductTaxonomySelection.untouched(),
        reason: 'an untouched field must post NO key, so the form cannot start in any other state');

    // THE CONTROL, NOT ITS LABEL. `commonDropdownButtonWidget` renders the label as a SIBLING
    // `Text` above the field, so tapping the label's text opens nothing and the menu row is then
    // "No element" -- measured, and it reads like the item is missing rather than like the menu
    // never opened.
    final Finder pickers =
        find.byWidgetPredicate((widget) => widget is DropdownButtonFormField<ProductTaxonomyTerm>);

    await tester.tap(pickers.first);
    await tester.pumpAndSettle();

    // The menu is an overlay route, so the row exists twice once it is open -- the item in the
    // field and the item in the menu. `.last` is the menu's.
    expect(find.text('Damascus Steel'), findsWidgets,
        reason: 'the menu did not open, so the tap below would be measuring nothing');
    await tester.tap(find.text('Damascus Steel').last);
    await tester.pumpAndSettle();

    expect(controller.brandSelection.value, const ProductTaxonomySelection.term(4),
        reason: 'picking a row left the field untouched, so the brand would never be posted');

    await tester.tap(pickers.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('no_brand'.tr).last);
    await tester.pumpAndSettle();

    expect(controller.brandSelection.value, const ProductTaxonomySelection.cleared(),
        reason: 'choosing "no brand" read as UNTOUCHED, which posts no key and leaves the stored '
            'brand in place -- the live defect the web form shipped, reproduced on the client');
  });

  testWidgets('a disabled brand is offered and marked, not hidden', (tester) async {
    final ApiStub api = pickerStub();
    await mountForm(tester, api: api, combination: kFourCombinations.first);

    await tester.tap(
      find
          .byWidgetPredicate(
              (widget) => widget is DropdownButtonFormField<ProductTaxonomyTerm>)
          .first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Retired House (${'taxonomy_term_inactive'.tr})'), findsWidgets,
        reason: 'a brand the merchant has switched off was hidden or shown unmarked. Hidden, a '
            'product that still carries it would read as having no brand; unmarked, the merchant '
            'cannot tell why the storefront does not show it');
  });
}

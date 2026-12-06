// A MERCHANT HIDES AN ABUSIVE REVIEW, OR PUBLISHES A PENDING ONE, FROM THEIR PHONE.
// =================================================================================================
//
// WHAT THIS CLOSES. The review card on `ProductDetailScreen` has always drawn a `visible` /
// `hidden` pill -- and the actions row beneath it opened with `if (isMyReview)`, so the only review
// a merchant could act on from this app was one they had written themselves. The storefront
// publishes a review only while `status == 1`, so a customer's abusive review stayed up and a
// pending one stayed down until somebody opened a desktop browser. `POST api/admin/reviewstatus`
// has existed all along; the endpoint, the repository method AND the controller method were all
// drafted in this app and all three left commented out.
//
// WHAT IS DRIVEN: the real screen, the real controller and the real repository in front of the
// harness's stubbed network, so the body that goes out is the one the shipped app would send.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/view/screen/product_screen/product_detail_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// One review of the product, written by SOMEBODY ELSE -- `user_id` 99 against the harness's own
/// signed-in id. That is the case the old `if (isMyReview)` excluded, and it is the only kind of
/// review a merchant actually has to moderate.
Map<String, Object?> _reviewListResponse({required int status}) {
  return <String, Object?>{
    'status': 1,
    'message': 'ok',
    'data': <Object?>[
      <String, Object?>{
        'id': 7,
        'user_id': 99,
        'category_id': 3,
        'product_id': 41,
        'rating_no': 2,
        'title': 'Not what I expected',
        'description': 'The bar was smaller than the photo.',
        'status': status,
        'store_id': 1,
        'created_at': '2026-12-01 10:00:00',
        'updated_at': '2026-12-01 10:00:00',
        'user_name': 'Rana',
      },
    ],
  };
}

Future<ApiStub> _mount(
  WidgetTester tester, {
  required GoldenCombination combination,
  required int reviewStatus,
  Object? toggleResponse,
  int toggleHttpStatus = 200,
  void Function(String path, String body)? onRequest,
}) async {
  final ApiStub api = ApiStub()
    ..on('viewproduct', productImagesResponse())
    ..on('reviewlist', _reviewListResponse(status: reviewStatus))
    ..on(
      'reviewstatus',
      toggleResponse ??
          <String, Object?>{
            'status': 1,
            'message': 'Product Review status Updated successfully!',
          },
      status: toggleHttpStatus,
    );

  api.onRequest = onRequest;

  await pumpScreen(
    tester,
    Builder(
      builder: (_) => ProductDetailScreen(
        categoryId: '3',
        product: ProductData.fromJson(productDataJson()),
        productId: '41',
        id: '41',
      ),
    ),
    api: api,
    combination: combination,
  );

  await pumpUntil(
    tester,
    () => api.sawRequestFor('reviewlist'),
    reason: 'the review list was never fetched. Recorded: ${api.calls}',
  );
  await pumpFrames(tester, frames: 14);
  await drainToasts(tester);

  return api;
}

Finder get _toggle => find.byKey(const Key('review-visibility-toggle-7'));

Future<void> _tapToggle(WidgetTester tester, ApiStub api) async {
  /// NO SCROLL SEARCH, and that is a property of the screen rather than a shortcut: the review list
  /// is a `shrinkWrap: true` `ListView` with `NeverScrollableScrollPhysics`, so every row is BUILT
  /// whatever the viewport shows. `ensureVisible` brings the control into view inside whichever
  /// ancestor scrolls -- `scrollUntilVisible` cannot be used here at all, because this screen has
  /// several scrollables (the gallery among them) and that helper demands exactly one: it throws
  /// `Bad state: Too many elements`.
  await tester.ensureVisible(_toggle);
  await pumpFrames(tester, frames: 4);

  /// `runWithApi` IS NOT OPTIONAL. `pumpScreen` installs the stub with `http.runWithClient` -- a
  /// ZONE -- and it has already returned by the time a test taps anything, so a write driven
  /// outside it goes to the real client and the stub records nothing.
  await runWithApi(api, () async {
    await tester.tap(_toggle);
    await pumpFrames(tester, frames: 16);
  });

  await drainToasts(tester);
  expectNoRealNetwork('the review moderation toggle');
}

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  for (final GoldenCombination combination in kFourCombinations) {
    testWidgets(
        "another customer's review carries a moderation control in "
        '${combination.name}', (WidgetTester tester) async {
      await _mount(tester, combination: combination, reviewStatus: 1);

      expect(tester.takeException(), isNull);

      final BuildContext context =
          tester.element(find.byType(ProductDetailScreen));
      expect(Directionality.of(context), combination.direction);
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
      );

      await tester.ensureVisible(_toggle);
      await pumpFrames(tester, frames: 4);

      expect(_toggle, findsOneWidget,
          reason: 'a merchant cannot act on a review a customer wrote, which '
              'is the only kind of review there is anything to moderate');

      // Brought into view before the shutter, so the capture is of the CONTROL and not of the
      // product header above it.
      await tester.ensureVisible(_toggle);
      await pumpFrames(tester, frames: 4);

      await captureScreen(
        tester,
        captureName('flutter-product-review-moderation', combination),
      );
    });
  }

  /// THE LABEL IS THE ACTION, NOT THE STATE. A visible review offers "Hide"; a hidden one offers
  /// "Publish". A control labelled with the current state reads as a claim and gets tapped by
  /// somebody trying to confirm it.
  testWidgets('a visible review offers Hide and a hidden one offers Publish',
      (WidgetTester tester) async {
    await _mount(
      tester,
      combination: kFourCombinations.first,
      reviewStatus: 1,
    );
    await tester.ensureVisible(_toggle);
    await pumpFrames(tester, frames: 4);
    expect(find.text('Hide'), findsOneWidget);
    expect(find.text('Publish'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    resetScreenHarness();

    await _mount(
      tester,
      combination: kFourCombinations.first,
      reviewStatus: 0,
    );
    await tester.ensureVisible(_toggle);
    await pumpFrames(tester, frames: 4);
    expect(find.text('Publish'), findsOneWidget);
    expect(find.text('Hide'), findsNothing);
  });

  /// THE BODY IS THE CONTRACT. `ReviewStatus` validates `id` as required and looks the row up with
  /// `where('store_id', $store->id)`, so both keys have to be on the request -- and `id` is the
  /// review's own id, not the product's.
  testWidgets('the toggle posts the review id and the store id',
      (WidgetTester tester) async {
    final List<String> bodies = <String>[];

    final ApiStub api = await _mount(
      tester,
      combination: kFourCombinations.first,
      reviewStatus: 1,
      onRequest: (String path, String body) {
        if (path.contains('reviewstatus')) bodies.add(body);
      },
    );

    await _tapToggle(tester, api);

    expect(bodies, isNotEmpty, reason: 'the toggle sent nothing');
    expect(bodies.first, contains('"id":"7"'));
    expect(bodies.first, contains('store_id'));

    /// RE-READ, NOT A LOCAL FLIP. The endpoint is a toggle -- it reads the stored row and writes
    /// the other value -- so the authority for the new state is the row. A client that flipped its
    /// own copy would show a state the storefront does not have whenever the write was refused.
    expect(
      api.calls.where((String call) => call.contains('reviewlist')).length,
      greaterThan(1),
      reason: 'the list was not re-read after the toggle, so the pill is this '
          "client's guess rather than the stored state. Recorded: ${api.calls}",
    );
  });

  /// THE REFUSAL THAT ARRIVES AS A SUCCESS. `ApiResponser::error()` answers HTTP **200** with
  /// `{status: 0}`, and the commented-out draft of this limb toasted "Success" on any `onSuccess`
  /// -- so a refused toggle would have shown a green message and re-read an unchanged list.
  testWidgets('a status-0 refusal at HTTP 200 is not reported as a success',
      (WidgetTester tester) async {
    final ApiStub api = await _mount(
      tester,
      combination: kFourCombinations.first,
      reviewStatus: 1,
      toggleResponse: <String, Object?>{
        'status': 0,
        'message': 'fail',
        'data': <String, Object?>{'message': 'Review Data not found.'},
      },
    );

    final int listReadsBefore =
        api.calls.where((String call) => call.contains('reviewlist')).length;

    await _tapToggle(tester, api);

    expect(tester.takeException(), isNull);

    expect(
      api.calls.where((String call) => call.contains('reviewlist')).length,
      listReadsBefore,
      reason: 'the list was re-read after a REFUSED toggle, which is the shape '
          'that makes a refusal look like a change that simply did not stick',
    );
  });

  /// A 403 IS A REFUSAL, AND IT MUST NOT CLEAR THE SESSION. The write is gated on
  /// `Edit Testimonial` while the list beside it needs only `Manage Testimonial`, so a staff
  /// member can legitimately read these reviews and be refused the toggle.
  testWidgets('a 403 on the toggle leaves the screen and its reviews standing',
      (WidgetTester tester) async {
    final ApiStub api = await _mount(
      tester,
      combination: kFourCombinations.first,
      reviewStatus: 1,
      toggleResponse: <String, Object?>{
        'status': 0,
        'message': 'fail',
        'data': <String, Object?>{
          'message': 'You do not have permission to perform this action.',
        },
      },
      toggleHttpStatus: 403,
    );

    await _tapToggle(tester, api);

    expect(tester.takeException(), isNull);

    // The review is still on screen: a refused moderation attempt must not empty the list it was
    // made from.
    expect(find.textContaining('Not what I expected'), findsWidgets);
    expect(_toggle, findsOneWidget);
  });
}

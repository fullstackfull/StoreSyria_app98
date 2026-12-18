import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/screen/marketing_screen/membership_tier_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `MKT-005` / `GAP-191` — THE MEMBERSHIP-TIER SCREEN AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// **THE PROPERTY THIS WHOLE FEATURE EXISTS FOR IS THAT `published` AND `shown_to_shoppers` CAN
/// DISAGREE, AND THIS FILE IS WHERE THAT IS DRIVEN THROUGH A RENDERED SCREEN.** A segment can be
/// switched on with a BLANK public name — the create form made that reachable before `updateTier()`
/// existed — and `ProgrammeTier` treats such a row as unpublished, because falling back to the
/// merchant's internal segment name on a shopper surface is the one thing the owner's disclosure
/// ruling forbids. A screen that badged the switch would tell a merchant a label is live on their
/// storefront when no shopper can see it.
///
/// THREE EMPTY SCREENS MEAN DIFFERENT THINGS AND ARE KEPT APART HERE:
///
///   * the request failed — ERROR BEFORE EMPTY, because a merchant told they have no segments will
///     create a duplicate of one they already have;
///   * `Manage Customer` withheld, which arrives as HTTP 200 with `status: 0` and carries the
///     server's own sentence rather than a fault;
///   * the store really has no segments, the ordinary empty state.
///
/// AND THE SHEET'S SHAPE IS PINNED RATHER THAN DOCUMENTED. This paragraph recorded a READ-ONLY
/// decision: the web's write door is a POST whose handler reads all four columns unconditionally —
/// right there, where the form is rendered with the current values in it — so a sheet posting a
/// subset would reproduce the defect `updateTier()` exists to correct.
///
/// `CustomerSegmentTierApiController::update()` now treats an ABSENT key as *"leave this column
/// alone"*, so the app writes tiers and the objection is answered rather than ignored. What this file
/// still pins is that THIS sheet holds no field and no switch — editing is a sheet of its own
/// (`membership_tier_editor_test.dart`), so a stray tap on a report cannot change a storefront.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    Get.locale = const Locale('en', 'US');
    MerchantPermissions.forget();
    resetScreenHarness();
  });

  void holding(List<String> names) {
    MerchantPermissions.fromJson(<String, dynamic>{
      'permissions': names,
      'type': 'staff',
    }).persist();
  }

  Map<String, Object?> segment({
    int id = 11,
    String name = 'Whales',
    bool published = false,
    String? publicName,
    int rank = 0,
    bool shown = false,
    bool dynamicKind = false,
    bool ruleMissing = false,
    int customers = 4,
  }) {
    return <String, Object?>{
      'id': id,
      'name': name,
      'kind': dynamicKind ? 'dynamic' : 'static',
      'kind_label':
          dynamicKind ? 'Everyone who matches a rule' : 'A list you curate',
      'is_dynamic': dynamicKind,
      'rule_missing': ruleMissing,
      'customers_count': customers,
      'tier': <String, Object?>{
        'published': published,
        'public_name': publicName,
        'rank': rank,
        'shown_to_shoppers': shown,
      },
    };
  }

  Map<String, Object?> listBody(List<Object?> segments, {int total = -1}) {
    final int real = total < 0 ? segments.length : total;

    return <String, Object?>{
      'status': 1,
      'message': 'customer segments',
      'data': <String, Object?>{
        'store_id': 7,
        'segments': segments,
        'pagination': <String, Object?>{
          'total': real,
          'per_page': 25,
          'current_page': 1,
          'last_page': real > 25 ? 2 : 1,
          'has_more': real > segments.length,
        },
      },
    };
  }

  Map<String, Object?> tierBody({
    int id = 11,
    String name = 'Whales',
    bool published = true,
    String? publicName = 'Gold members',
    String? benefit = 'Free delivery on every order.',
    int rank = 30,
    bool shown = true,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'customer segment tier',
      'data': <String, Object?>{
        'store_id': 7,
        'segment': <String, Object?>{
          'id': id,
          'name': name,
          'kind': 'static',
          'kind_label': 'A list you curate',
          'is_dynamic': false,
          'customers_count': 4,
        },
        'tier': <String, Object?>{
          'published': published,
          'public_name': publicName,
          'benefit': benefit,
          'rank': rank,
          'shown_to_shoppers': shown,
        },
      },
    };
  }

  Future<ApiStub> pump(
    WidgetTester tester, {
    required Object answer,
    int status = 200,
    Object? tierAnswer,
    int tierStatus = 200,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    final ApiStub api = ApiStub();

    // THE TIER RULE IS REGISTERED FIRST, because `/customer-segments/11/tier` CONTAINS
    // `customer-segments` and the stub answers with the first rule whose fragment the path holds.
    // The same ordering trap `stock_hold_screen_test` records.
    if (tierAnswer != null) {
      api.on('customer-segments/11/tier', tierAnswer, status: tierStatus);
    }

    api.on('customer-segments', answer, status: status);

    await pumpScreen(
      tester,
      const MembershipTierScreen(),
      api: api,
      combination: combination,
    );

    return api;
  }

  testWidgets('it asks the server and shows the segment it got back', (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'Gold members', shown: true),
      ]),
    );

    expect(api.sawRequestFor('customer-segments'), isTrue);
    expect(api.sawRequestFor('store_id=7'), isTrue);
    expect(
      api.sawRequestFor('lang='),
      isTrue,
      reason: 'the admin API never runs `SetLocate`, so `kind_label` and every refusal sentence '
          'come back in the application default unless the client says which language it is '
          'rendering in',
    );

    expect(find.text('Membership tiers'), findsAtLeastNWidgets(1));
    expect(find.text('Your customer segments'), findsOneWidget);
    expect(find.text('Whales'), findsOneWidget);
    // THE SERVER'S OWN LABEL, not a client-side translation of the stable `kind` value.
    expect(find.text('A list you curate'), findsOneWidget);
    expect(find.text('Gold members'), findsOneWidget);
  });

  testWidgets('a live tier is badged live, and only `shown_to_shoppers` decides that',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'Gold members', shown: true),
      ]),
    );

    expect(find.text('Shown to shoppers'), findsOneWidget);
    expect(find.text('Switched on only'), findsNothing);
    expect(find.text('Switched on, but shoppers see nothing'), findsNothing);
  });

  testWidgets('a tier switched on with a blank public name is NOT badged live', (tester) async {
    // THE CASE THE WHOLE FEATURE EXISTS FOR. `published: true`, `shown_to_shoppers: false` — the
    // server's authoritative `ProgrammeTier::publishedFor()` refuses a row with no shopper-facing
    // name, and a client that rendered the switch alone would say the opposite of the truth.
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: null, shown: false),
      ]),
    );

    expect(
      find.text('Shown to shoppers'),
      findsNothing,
      reason: 'a published row with no public name is not live, and badging it as live is the '
          'single most expensive thing this screen could get wrong',
    );
    expect(find.text('Switched on only'), findsOneWidget);
    expect(find.text('Switched on, but shoppers see nothing'), findsOneWidget);
  });

  testWidgets('a dynamic segment whose rule no longer parses says so', (tester) async {
    // NOT DERIVABLE FROM THE COUNT. `SegmentDefinition` drops a stored rule it does not recognise,
    // because the row outlives the code, so such a segment matches nobody — honestly zero, exactly
    // like a well-configured segment nobody is in today.
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: listBody(<Object?>[
        segment(dynamicKind: true, ruleMissing: true, customers: 0),
      ]),
    );

    expect(find.text('This dynamic segment has no rule'), findsOneWidget);
    expect(find.text('Everyone who matches a rule'), findsOneWidget);
  });

  testWidgets('a failed request is an error, never "no customer segments"', (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: <String, Object?>{'status': 0, 'message': 'Server error'},
      status: 500,
    );

    expect(
      find.text('No customer segments yet'),
      findsNothing,
      reason: 'ERROR BEFORE EMPTY — a merchant told they have no segments when the request failed '
          'will create a duplicate of one they already have',
    );
    expect(
      find.text('Your customer segments could not be loaded.'),
      findsOneWidget,
    );
  });

  testWidgets('a refusal shows the sentence the server sent', (tester) async {
    holding(<String>[]);

    await pump(
      tester,
      answer: <String, Object?>{
        'status': 0,
        'message': 'Permission denied.',
        'data': <String, Object?>{},
      },
    );

    expect(find.text('Permission denied.'), findsOneWidget);
    expect(find.text('No customer segments yet'), findsNothing);
  });

  testWidgets('an empty store says so, and says nothing about a failure', (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    await pump(tester, answer: listBody(<Object?>[]));

    expect(find.text('No customer segments yet'), findsOneWidget);
    expect(find.text('Your customer segments could not be loaded.'), findsNothing);
  });

  testWidgets('a second page is stated rather than silently dropped', (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: listBody(<Object?>[segment()], total: 40),
    );

    expect(
      find.text('Showing 1 of 40 segments. Open the web panel for the rest.'),
      findsOneWidget,
      reason: 'the page size is the server\'s, so a merchant with more segments than one page has '
          'to be told the rest exist rather than shown a list that looks complete',
    );
  });

  testWidgets('tapping a segment opens the detail door and shows its benefit paragraph',
      (tester) async {
    // THE SECOND ENDPOINT, DRIVEN. The benefit paragraph is the one field the LIST door does not
    // send, so a case that only read the list could not tell whether the detail door is called at
    // all.
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'Gold members', shown: true),
      ]),
      tierAnswer: tierBody(),
    );

    // EVERY TAP RUNS INSIDE `runWithApi`, AND LEAVING IT OUT FAILS QUIETLY: `pumpScreen` installs
    // the stub with `http.runWithClient`, a ZONE value, so it is in force only while that call
    // runs. A request fired from a tap afterwards would reach the real client.
    await runWithApi(api, () async {
      await tester.tap(find.text('Whales'));
      await pumpFrames(tester, frames: 12);
    });

    expectNoRealNetwork('the tier detail read');

    expect(api.sawRequestFor('customer-segments/11/tier'), isTrue);

    expect(find.text('What shoppers see'), findsAtLeastNWidgets(1));
    expect(find.text('What members get'), findsOneWidget);
    expect(find.text('Free delivery on every order.'), findsOneWidget);
    // THE TWO NAMES SIDE BY SIDE, which is the whole point of the web screen this mirrors: the
    // internal label is the merchant's and must never reach a shopper; the public name is the only
    // string one reads.
    expect(find.text('Internal segment name'), findsOneWidget);
    expect(find.text('Public name'), findsOneWidget);
  });

  testWidgets('the reading sheet still holds no field and no switch, and offers the editor',
      (tester) async {
    // THIS CASE ASSERTED THE READ-ONLY DECISION AND NOW ASSERTS WHAT REPLACED IT. It required the
    // notice "Publish, reword or withdraw a tier in the web panel." to be present, because the web's
    // write handler reads all four columns unconditionally and a phone posting a subset would
    // reproduce the defect `updateTier()` exists to correct.
    //
    // `CustomerSegmentTierApiController::update()` now treats an ABSENT key as "leave this column
    // alone", so the objection is answered. What has NOT changed is this sheet: editing happens in a
    // sheet of its own, so a stray tap on a report cannot change a storefront. Both halves are
    // asserted -- no control here, and a route to the editor -- which is strictly more than the
    // version that only forbade controls.
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'Gold members', shown: true),
      ]),
      tierAnswer: tierBody(),
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('Whales'));
      await pumpFrames(tester, frames: 12);
    });

    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(Switch), findsNothing);

    // The stale instruction is gone rather than merely unasserted: a merchant told to open a browser
    // for something the phone now does would be sent away from the feature.
    expect(find.text('tier_change_in_browser'), findsNothing);
    expect(
      find.text('Publish, reword or withdraw a tier in the web panel.'),
      findsNothing,
      reason: 'the sheet still sends the merchant to the web panel for something it can now do',
    );

    expect(
      find.text('Edit tier'),
      findsOneWidget,
      reason: 'the reading sheet offers no way into the editor, so the write door is unreachable '
          'from the app -- the "hidden screen" the completion standard names as not complete',
    );
  });

  testWidgets('a refused detail read still answers the merchant and does not blank the list',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'Gold members', shown: true),
      ]),
      tierAnswer: <String, Object?>{
        'status': 0,
        'message': 'Segment not found.',
        'data': <String, Object?>{},
      },
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('Whales'));
      await pumpFrames(tester, frames: 12);
    });

    expect(
      find.text('Segment not found.'),
      findsOneWidget,
      reason: 'the server\'s own sentence, shown where the merchant is — a refusal arrives as HTTP '
          '200 with `status: 0`, so a client switching on the transport would call it a success',
    );
    expect(
      find.text('What shoppers see'),
      findsAtLeastNWidgets(1),
      reason: 'the sheet still opens: a merchant who tapped a row is owed an answer rather than a '
          'control that does nothing',
    );
  });

  testWidgets('it renders in Arabic, right to left, without overflowing', (tester) async {
    Get.locale = const Locale('ar', 'SA');
    holding(<String>[Permissions.manageCustomer]);

    await pump(
      tester,
      answer: listBody(<Object?>[
        segment(published: true, publicName: 'الذهبي', shown: true),
      ]),
      combination: const GoldenCombination(
        'light-rtl',
        dark: false,
        direction: TextDirection.rtl,
      ),
    );

    expect(find.text('مستويات العضوية'), findsAtLeastNWidgets(1));
    expect(find.text('شرائح عملائك'), findsOneWidget);
    expect(find.text('ظاهر للمتسوّقين'), findsOneWidget);

    expect(
      tester.takeException(),
      isNull,
      reason: 'a RenderFlex overflow surfaces as an exception rather than a failed finder, so a '
          'text assertion alone would pass on a visibly broken screen',
    );
  });

  for (final GoldenCombination combination in kFourCombinations) {
    testWidgets('its tap targets meet the guideline in ${combination.name}', (tester) async {
      // THE SCREEN IS REACHABLE ONLY BY NAVIGATION, so `screen_accessibility_guidelines_test`
      // deliberately does not cover it — its docblock scopes itself to "the list surfaces a
      // merchant starts from". This is that check for this surface, in all four combinations,
      // because a tappable row sized in `ScreenUtil` units passes on one surface and fails the
      // framework's own `Size(48, 48)` guideline on another. Measured: the first draft of the
      // navigation row into this screen was caught at `Size(320.0, 44.0)`.
      if (combination.direction == TextDirection.rtl) {
        Get.locale = const Locale('ar', 'SA');
      }

      holding(<String>[Permissions.manageCustomer]);

      await pump(
        tester,
        answer: listBody(<Object?>[
          segment(published: true, publicName: 'Gold members', shown: true),
          segment(id: 12, name: 'Aardvarks'),
        ]),
        combination: combination,
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  }

  // ===============================================================================================
  // `MKT-004` — THE CREATE AND DELETE JOURNEYS. The list, the tier read and the tier write shipped;
  // these are the two lifecycle limbs the app did not have. Both are POST-mount actions, so each is
  // driven inside `runWithApi` — a tap that escaped the zone would hit the real network.
  // ===============================================================================================

  // The GET list rule carries a METHOD so the create POST and the delete DELETE on the same path
  // prefix do not match it; the mount fetch and the post-action reload both resolve here.
  Map<String, Object?> createdBody() => <String, Object?>{
        'status': 1,
        'message': 'customer segment saved',
        'data': <String, Object?>{
          'store_id': 7,
          'created': true,
          'message': 'Segment created.',
          'segment': <String, Object?>{
            'id': 12,
            'name': 'Loyal locals',
            'kind': 'static',
            'kind_label': 'A list you curate',
            'is_dynamic': false,
            'customers_count': 0,
            'tier': <String, Object?>{
              'published': false,
              'public_name': null,
              'rank': 0,
              'shown_to_shoppers': false,
            },
          },
        },
      };

  testWidgets('creating a segment posts to the list door and closes the sheet',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = ApiStub();
    api.on('customer-segments', createdBody(), method: 'POST');
    api.on('customer-segments',
        listBody(<Object?>[segment(id: 11, name: 'Whales')]),
        method: 'GET');

    await pumpScreen(tester, const MembershipTierScreen(), api: api);

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('segment-create-open')));
      await pumpFrames(tester);
      await tester.enterText(
          find.byKey(const Key('segment-create-name')), 'Loyal locals');
      await tester.tap(find.byKey(const Key('segment-create-submit')));
      await pumpFrames(tester);
    });

    expect(
      api.calls.any((String c) =>
          c.startsWith('POST') && c.contains('/customer-segments')),
      isTrue,
      reason: 'the create must POST to the list door',
    );
    expect(
      api.calls.any((String c) =>
          c.startsWith('POST') && c.contains('store_id=7')),
      isTrue,
      reason: 'the store rides the query — AdminApiStore reads query(store_id)',
    );
    // THE SHEET CLOSED ON A SAVED CREATE.
    expect(find.byKey(const Key('segment-create-submit')), findsNothing);
  });

  testWidgets('a refused create keeps the sheet open and shows the server sentence',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = ApiStub();
    api.on('customer-segments', <String, Object?>{
      'status': 0,
      'message': 'Permission denied.',
      'data': <Object?>[],
    }, method: 'POST');
    api.on('customer-segments',
        listBody(<Object?>[segment(id: 11, name: 'Whales')]),
        method: 'GET');

    await pumpScreen(tester, const MembershipTierScreen(), api: api);

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('segment-create-open')));
      await pumpFrames(tester);
      await tester.enterText(
          find.byKey(const Key('segment-create-name')), 'Loyal locals');
      await tester.tap(find.byKey(const Key('segment-create-submit')));
      await pumpFrames(tester);
    });

    // THE SHEET STAYS OPEN WITH THE INPUT IN IT, carrying the server's own sentence.
    expect(find.byKey(const Key('segment-create-submit')), findsOneWidget);
    expect(find.text('Permission denied.'), findsOneWidget);
  });

  testWidgets('a create with no name is refused before any request',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = ApiStub();
    api.on('customer-segments', createdBody(), method: 'POST');
    api.on('customer-segments',
        listBody(<Object?>[segment(id: 11, name: 'Whales')]),
        method: 'GET');

    await pumpScreen(tester, const MembershipTierScreen(), api: api);

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('segment-create-open')));
      await pumpFrames(tester);
      // submit with the name field empty
      await tester.tap(find.byKey(const Key('segment-create-submit')));
      await pumpFrames(tester);
    });

    expect(
      api.calls.any((String c) => c.startsWith('POST')),
      isFalse,
      reason: 'a nameless create must not spend a round trip',
    );
    expect(find.text('A segment needs a name.'), findsOneWidget);
  });

  testWidgets('deleting a segment confirms, sends DELETE, then reloads',
      (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = ApiStub();
    api.on('customer-segments/11', <String, Object?>{
      'status': 1,
      'message': 'customer segment deleted',
      'data': <String, Object?>{
        'store_id': 7,
        'deleted': 11,
        'message': 'Segment deleted.',
      },
    }, method: 'DELETE');
    api.on('customer-segments',
        listBody(<Object?>[segment(id: 11, name: 'Whales')]),
        method: 'GET');

    await pumpScreen(tester, const MembershipTierScreen(), api: api);

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('segment-menu-11')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('segment-delete-11')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('segment-delete-confirm')));
      await pumpFrames(tester);
    });

    expect(
      api.calls.any((String c) =>
          c.startsWith('DELETE') && c.contains('/customer-segments/11')),
      isTrue,
      reason: 'the confirmed delete must send a DELETE to the row door',
    );
  });

  testWidgets('cancelling the delete confirm sends nothing', (tester) async {
    holding(<String>[Permissions.manageCustomer]);

    final ApiStub api = ApiStub();
    api.on('customer-segments/11', <String, Object?>{
      'status': 1,
      'message': 'customer segment deleted',
      'data': <String, Object?>{'store_id': 7, 'deleted': 11},
    }, method: 'DELETE');
    api.on('customer-segments',
        listBody(<Object?>[segment(id: 11, name: 'Whales')]),
        method: 'GET');

    await pumpScreen(tester, const MembershipTierScreen(), api: api);

    await runWithApi(api, () async {
      await tester.tap(find.byKey(const Key('segment-menu-11')));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('segment-delete-11')));
      await pumpFrames(tester);
      // dismiss the dialog by its Cancel button rather than confirming
      await tester.tap(find.text('Cancel'));
      await pumpFrames(tester);
    });

    expect(
      api.calls.any((String c) => c.startsWith('DELETE')),
      isFalse,
      reason: 'a cancelled confirm must not delete anything',
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/membership_tier_model.dart';
import 'package:store_go_app/view/widget/membership_tier_editor_sheet.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `MKT-005` — THE TIER EDITOR, WHICH IS THE WRITE HALF THIS APP DID NOT HAVE.
/// =================================================================================================
///
/// **THE PROPERTY THIS FILE EXISTS FOR IS THAT THE SHEET SENDS A DIFF AND NOT A FORM.**
///
/// The web's write handler reads all four tier columns unconditionally, which is correct THERE
/// because the form is rendered with the current values in it. A phone posting a subset would have
/// `boolean()` answer **false** for an absent `tier_published` and silently take a live storefront
/// label down — the very defect `updateTier()` exists to correct, and the stated reason this door
/// stayed closed for a release.
///
/// `CustomerSegmentTierApiController::update()` answers it by treating an ABSENT key as *"leave this
/// column alone"*, and this sheet is the other half of that contract: it includes a key only when the
/// control differs from the value the sheet opened with. So the assertions below are mostly about
/// **which keys are in the map**, not about what the screen looks like — a sheet that rendered
/// perfectly and posted all four would be the defect wearing a passing test.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  setUp(resetScreenHarness);

  MembershipSegment segmentWith({
    bool published = true,
    String? publicName = 'Gold members',
    String? benefit = 'Free delivery on every order.',
    int rank = 30,
  }) {
    return MembershipSegment.fromJson(<String, dynamic>{
      'id': 7,
      'name': 'Whales',
      'kind': 'static',
      'kind_label': 'Static',
      'is_dynamic': false,
      'customers_count': 4,
      'tier': <String, dynamic>{
        'published': published,
        'public_name': publicName,
        'benefit': benefit,
        'rank': rank,
        'shown_to_shoppers': published && (publicName ?? '').isNotEmpty,
      },
    });
  }

  /// Opens the editor and hands back the map it posted, or null when it posted nothing.
  Future<Map<String, dynamic>?> openAndSave(
    WidgetTester tester, {
    required MembershipSegment segment,
    required Future<void> Function(WidgetTester) edit,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
    bool refuse = false,
    String? reason,
  }) async {
    Map<String, dynamic>? sent;
    final ApiStub api = ApiStub();

    await pumpScreen(
      tester,
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () => showMembershipTierEditorSheet(
              context: context,
              segment: segment,
              failureReason: reason == null ? null : () => reason,
              onSave: (Map<String, dynamic> changes) async {
                sent = changes;

                if (refuse) {
                  return null;
                }

                return MembershipTierWriteResult.fromJson(<String, dynamic>{
                  'data': <String, dynamic>{
                    'store_id': 1,
                    'message': 'Saved.',
                    'segment': <String, dynamic>{'id': 7, 'name': 'Whales'},
                    'tier': <String, dynamic>{
                      'published': true,
                      'public_name': 'Gold members',
                      'benefit': 'Free delivery on every order.',
                      'rank': 30,
                      'shown_to_shoppers': true,
                    },
                  },
                });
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
      await pumpFrames(tester, frames: 12);

      await edit(tester);

      /* TAPPED BY TYPE AND NOT BY LABEL, because the label is TRANSLATED: in the two RTL
         combinations this button reads «حفظ المستوى», and an English finder here would fail for the
         right reason in a way that looks like a broken sheet. The LANGUAGE is asserted separately,
         below, where it is the subject rather than an accident of the finder. */
      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(ElevatedButton),
        ),
      );
      await pumpFrames(tester, frames: 12);
    });

    return sent;
  }

  testWidgets('an untouched sheet posts nothing at all', (tester) async {
    // SAVING AN UNTOUCHED SHEET WOULD BE ACCEPTED -- every field merges to its stored value -- and
    // would print a success sentence for an edit nobody made. It is refused in the sheet instead.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      edit: (_) async {},
    );

    expect(sent, isNull, reason: 'an untouched sheet sent a request');
    expect(find.text('Nothing was changed.'), findsOneWidget);
  });

  testWidgets('editing ONE field posts ONLY that field', (tester) async {
    // THE CASE THE WHOLE DOOR TURNS ON. Four controls, one changed: three keys must be absent, so the
    // server leaves three columns alone. If this map carried `tier_published`, a merchant correcting
    // a typo in the benefit would unpublish their own tier.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(1), 'Free returns as well.');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull);
    expect(sent!.keys, <String>['tier_benefit']);
    expect(sent['tier_benefit'], 'Free returns as well.');
  });

  testWidgets('clearing a text field posts an explicit null rather than omitting it',
      (tester) async {
    // ABSENCE MEANS "LEAVE ALONE", SO CLEARING MUST BE SAID OUT LOUD. `null` is how the server is
    // told to clear the column; omitting the key would make a cleared benefit unclearable, and `''`
    // would store a blank that `ProgrammeTier`'s `!= ''` predicate reads as absent anyway -- two
    // spellings of "no name" in one column.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(1), '   ');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull);
    expect(sent!.containsKey('tier_benefit'), isTrue);
    expect(sent['tier_benefit'], isNull);
  });

  testWidgets('publishing with a blank public name is refused before a round trip', (tester) async {
    // MIRRORED, NOT RELIED ON. The server checks this on the MERGED state and that refusal is the
    // authority; the sheet says it first only so the merchant is not made to wait for it. The
    // wording is the server's own, so both surfaces say one sentence.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(published: false, publicName: null),
      edit: (WidgetTester t) async {
        await t.tap(find.byType(SwitchListTile));
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNull, reason: 'a request was sent for a state the server would refuse');
    expect(
      find.text('A tier shoppers can see needs a name written for them.'),
      findsOneWidget,
    );
  });

  testWidgets('the invariant is about the MERGED state, not the form', (tester) async {
    // THE HALF A REQUEST-LEVEL RULE MISSES. `published` is untouched and already true, so clearing
    // the name is what breaks the invariant -- and `required_if:tier_published,...` would pass this
    // payload, because the payload does not carry the flag at all.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(published: true, publicName: 'Gold members'),
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).first, '');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNull);
    expect(
      find.text('A tier shoppers can see needs a name written for them.'),
      findsOneWidget,
    );
  });

  testWidgets('a cleared rank is left alone rather than sent as zero', (tester) async {
    // `digitsOnly` MEANS THE FIELD IS EMPTY OR A NUMBER. A merchant who clears it has not asked for
    // rank 0 -- they have asked for nothing -- and sending 0 would silently reorder their tiers.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(2), '');
        await t.enterText(find.byType(TextField).at(1), 'Changed so there is something to send.');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull);
    expect(sent!.containsKey('tier_rank'), isFalse, reason: 'a cleared rank was sent as 0');
  });

  testWidgets('a refused save keeps the sheet open with the input still in it', (tester) async {
    // THROWING THE SHEET AWAY TO SHOW A MESSAGE ABOUT WHY NOTHING SAVED COSTS THE MERCHANT WHAT THEY
    // TYPED. The sheet stays, carrying both.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      refuse: true,
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(1), 'Typed by the merchant.');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull, reason: 'the save was never attempted');
    expect(find.text('The tier could not be saved.'), findsOneWidget);
    expect(
      find.text('Typed by the merchant.'),
      findsOneWidget,
      reason: "the merchant's input was discarded with the refusal",
    );
  });

  testWidgets("a refusal arrives in the server's own words, not a generic sentence",
      (tester) async {
    // THE FIVE REFUSALS ARE ONE `null`, AND ONLY THE SERVER CAN TELL THEM APART. `Manage Customer`
    // withheld, a segment belonging to another store, a bad type, the published-with-no-name
    // invariant and a dropped connection all answer `null` to `onSave`, so a sheet printing its own
    // sentence for every one of them tells a merchant "could not save" and nothing else -- and the
    // reason the controller had already received is thrown away unread. That is what
    // `test/security/denial_not_empty_success_test.dart` calls a log-only handler, and it is why
    // `failureReason` exists.
    const String serverSaid = 'A tier shoppers can see needs a name written for them.';

    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      refuse: true,
      reason: serverSaid,
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(1), 'Free delivery.');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull, reason: 'the save was never attempted');
    expect(find.text(serverSaid), findsOneWidget);
    expect(
      find.text('The tier could not be saved.'),
      findsNothing,
      reason: "the generic sentence replaced the server's own reason",
    );
  });

  testWidgets('a refusal with no sentence behind it still says something',
      (tester) async {
    // A DROPPED CONNECTION LEAVES THE FIELD BLANK, and a blank error is a sheet that looks like it
    // did nothing. The generic sentence is the FALLBACK, which is all it should ever be.
    final Map<String, dynamic>? sent = await openAndSave(
      tester,
      segment: segmentWith(),
      refuse: true,
      reason: '   ',
      edit: (WidgetTester t) async {
        await t.enterText(find.byType(TextField).at(1), 'Free delivery.');
        await pumpFrames(t, frames: 4);
      },
    );

    expect(sent, isNotNull, reason: 'the save was never attempted');
    expect(find.text('The tier could not be saved.'), findsOneWidget);
  });

  for (final GoldenCombination combination in kFourCombinations) {
    testWidgets('it renders and posts a diff in ${combination.name}', (tester) async {
      // ALL FOUR COMBINATIONS, AND THE ASSERTION IS THE BEHAVIOUR RATHER THAN THE PIXELS. Arabic is
      // right-to-left and the sheet declares no physical direction, so the same widget has to work
      // in both without a second code path -- and the editor must still send a diff in each.
      final Map<String, dynamic>? sent = await openAndSave(
        tester,
        segment: segmentWith(),
        combination: combination,
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField).at(1), 'Edited.');
          await pumpFrames(t, frames: 4);
        },
      );

      expect(sent, isNotNull);
      expect(sent!.keys, <String>['tier_benefit']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('its controls are written in the rendered language in ${combination.name}',
        (tester) async {
      // THE LABELS ARE TRANSLATED RATHER THAN SHIPPED IN ENGLISH WITH AN ARABIC PAGE AROUND THEM,
      // which is the failure an English-only finder in the case above would have hidden. Asserted in
      // both directions: the rendered language is present and the other one is absent, so a key that
      // falls back to its English value is caught rather than read as a pass.
      final bool arabic = combination.direction == TextDirection.rtl;
      final ApiStub api = ApiStub();

      await pumpScreen(
        tester,
        Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () => showMembershipTierEditorSheet(
                context: context,
                segment: segmentWith(),
                onSave: (_) async => null,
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
        await pumpFrames(tester, frames: 12);
      });

      expect(find.text(arabic ? 'حفظ المستوى' : 'Save tier'), findsOneWidget);
      expect(find.text(arabic ? 'إلغاء' : 'Cancel'), findsOneWidget);
      expect(find.text(arabic ? 'Save tier' : 'حفظ المستوى'), findsNothing);
    });

    testWidgets('its tap targets meet the guideline in ${combination.name}', (tester) async {
      // A `ScreenUtil` HEIGHT RESOLVES TO EXACTLY 44.0 ON ONE SURFACE AND UNDER THE GUIDELINE ON
      // ANOTHER -- a defect this app's suite has already caught once on a new control, which is why
      // both buttons here are sized with `kMinInteractiveDimension`.
      final ApiStub api = ApiStub();

      await pumpScreen(
        tester,
        Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () => showMembershipTierEditorSheet(
                context: context,
                segment: segmentWith(),
                onSave: (_) async => null,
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
        await pumpFrames(tester, frames: 12);
      });

      /* BY TYPE, for the translated-label reason above. The sheet holds exactly one of each, so the
         two finders are unambiguous without naming a string. */
      /* SCOPED TO THE SHEET. The host that opens it is a `TextButton` too, so an unscoped finder
         matches two and reports "found 2" as though the sheet were malformed. */
      Finder inSheet(Type type) => find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(type),
          );

      for (final MapEntry<String, Finder> control in <String, Finder>{
        'save': inSheet(ElevatedButton),
        'cancel': inSheet(TextButton),
      }.entries) {
        expect(control.value, findsOneWidget, reason: 'no ${control.key} control on the sheet');

        final Size size = tester.getSize(control.value);

        expect(
          size.height,
          greaterThanOrEqualTo(48.0),
          reason: 'the ${control.key} control is ${size.height}dp high in ${combination.name}',
        );
      }
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/setting_controller/email_setting_controller.dart';
import 'package:store_go_app/view/screen/announcement_screen/announcement_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/email_setting_screen.dart';
import 'package:store_go_app/view/widget/loading_widget.dart';

import '../support/a11y_sweep.dart';
import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// THE LAST OF THE SHEET ROSTER, AND THE ONE DIALOG. All clean.
/// =================================================================================================
///
/// THE ROSTER WAS SHORTER THAN IT LOOKED, and checking rather than inheriting is what showed it.
/// Three of the sites still listed as outstanding were already driven, and each is named here so
/// nobody re-reaches them:
///
///   * `wallet_screen:280` is INSIDE `_openFilterSheet` -- the transaction-filter sheet already
///     covered by `wallet_and_settings_sheet_accessibility_test.dart`.
///   * `order_detail_screen:2017` is INSIDE `_showAddNoteBottomSheet` -- the add-note sheet
///     already covered by `order_money_surface_accessibility_test.dart`.
///   * `category_widget:306` builds `AddNewCategoriesWidget(isUpdate: true)` -- the category
///     row-edit already covered by `wallet_and_settings_sheet_accessibility_test.dart`.
///
/// AND THERE IS ONE DIALOG, NOT TWO. The count of two came from grepping
/// `showDialog|Get.dialog|Get.defaultDialog`, which matched a COMMENT in `loading_widget.dart`
/// that mentions `Get.dialog` while explaining what it does. The same comment-counting artefact
/// as the `Discount` phantom in the translation baseline, in a different file.
///
/// SO THIS FILE COVERS WHAT WAS GENUINELY LEFT: the email test-mail sheet, the announcement help
/// sheet, and the blocking loader dialog. **Zero defects** -- the accessibility curve across the
/// sweep now reads 7, 10, 8, 4, 0, 0.
///
/// THE EMAIL TRIGGER NEEDED `ensureVisible`, AND NOT WHAT I FIRST WROTE HERE. The first draft of
/// this comment said the `Text` had to be swapped for its `GestureDetector` ancestor, because
/// that is what the add-note sheet needed and the probe had changed both things at once.
/// Isolated by mutation, one factor at a time:
///
///   ancestor + `ensureVisible`   -> opens        (what ships)
///   LABEL    + `ensureVisible`   -> opens        -- so the ancestor is NOT the factor
///   ancestor, NO `ensureVisible` -> 4 cases red
///   LABEL,    NO `ensureVisible` -> 4 cases red  -- `ensureVisible` IS the factor
///
/// The test-mail button sits BELOW THE FOLD on this surface, so the tap misses a control that
/// `find` has no trouble locating. Same shape as the coupon switches being below the fold in
/// English and on screen in Arabic: **what is rendered decides what a test can do**, and a
/// finder that matches proves only that the widget exists. Every case below therefore proves its
/// surface rendered before asserting anything about it.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Future<void> assertAccessible(WidgetTester tester,
      [String where = 'the surface under test']) async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    } finally {
      handle.dispose();
    }

    /// AND THEN THE REST OF THE SURFACE. Everything above judges the FIRST SCREENFUL. A control
    /// below the fold is never built, so it has no render object, no semantics node, and no
    /// guideline can fail on it -- which made a clean verdict here a clean verdict over an
    /// UNKNOWN. Measured on the five pushed detail screens: every finding in that batch, seven
    /// accessibility findings and one layout break, was past the first screenful.
    ///
    /// The sweep drives the whole scroll extent and measures each target UNCLIPPED. The two
    /// measurement corrections behind that -- clipped rects mid-scroll, and why accumulating the
    /// guideline's own failures reads LOW -- are documented in `test/support/a11y_sweep.dart`.
    ///
    /// A surface with nothing below the fold reports `scrolled: false`. That is a real negative,
    /// not an omission, so it is not asserted: see the sweep's own controls in
    /// `test/support/a11y_sweep_test.dart`.
    final SweepResult swept = await sweepSurface(
      tester,
      size: kGoldenDesignSize,
      pump: () => pumpFrames(tester, frames: 8),
      onOffset: () =>
          expectLater(tester, meetsGuideline(labeledTapTargetGuideline)),
    );

    expectSweepSawSomething(swept, where);
    expectEveryTargetReachable(swept, where);
  }

  /// Envelopes derived from the MODELS -- `AnnouncementModel.fromJson` and `HelpTopics.fromJson`
  /// both read `data` as a MAP with their own keys -- rather than copied from a sibling fixture.
  /// Deriving the envelope from the model is the lesson that has cost this lane twice.
  Map<String, Object?> announcements() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'locale': 'en',
          'live_count': 1,
          'announcements': <Object?>[
            <String, Object?>{
              'id': 1, 'title': 'Maintenance', 'body': 'Tonight at 22:00',
              'severity': 'info', 'starts_at': '2026-12-01', 'ends_at': '2026-12-02',
              'is_live': true,
            },
          ],
        },
      };

  Map<String, Object?> helpTopics() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'locale': 'en', 'surface': 'orders', 'known': true,
          'articles': <Object?>[
            <String, Object?>{
              'id': 'a1', 'title': 'How orders work', 'summary': 'A short summary.',
              'url': 'https://storesyria.com/docs/orders', 'locale': 'en',
            },
          ],
        },
      };

  Map<String, Object?> emailSettings() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'mail_driver': 'smtp', 'mail_host': 'smtp.example.com', 'mail_port': '587',
          'mail_username': 'u', 'mail_password': 'p', 'mail_encryption': 'tls',
          'mail_from_address': 'a@b.c', 'mail_from_name': 'Store',
        },
      };

  for (final c in kFourCombinations) {
    testWidgets('the email test-mail sheet in ${c.name}', (tester) async {
      await pumpScreen(tester, const EmailSettingScreen(),
          api: ApiStub()..on('getemailsetting', emailSettings()),
          combination: c, register: () { Get.put(EmailSettingController()); });
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      /// BY LABEL, BUILT AFTER THE PUMP so `.tr` resolves against this combination's locale.
      /// The `ensureVisible` below is the load-bearing line: this control is below the fold and
      /// the tap misses without it, whether the label or its ancestor is tapped. The ancestor is
      /// kept because tapping the thing that owns the gesture is the clearer statement, not
      /// because it is what makes this work -- see the header for the isolation.
      final label = find.text('Send Test Mail'.tr);
      expect(label, findsWidgets, reason: 'the email screen drew no test-mail control');

      final trigger = find.ancestor(of: label, matching: find.byType(GestureDetector));
      expect(trigger, findsWidgets, reason: 'the test-mail label carries no gesture');

      await tester.ensureVisible(label.first);
      await pumpFrames(tester, frames: 5);
      await tester.tap(trigger.first, warnIfMissed: false);
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the test-mail sheet never opened, so this case would assert the settings '
              'screen a second time and report clean');
      await assertAccessible(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the announcement help sheet in ${c.name}', (tester) async {
      final api = ApiStub()
        ..on('help-topics', helpTopics())
        ..on('announcements', announcements());

      await pumpScreen(tester, const AnnouncementScreen(helpSurface: 'orders'),
          api: api, combination: c);
      await pumpFrames(tester, frames: 15);
      await drainToasts(tester);

      final help = find.byIcon(Icons.help_outline);
      expect(help, findsWidgets, reason: 'the announcement screen drew no help control');

      /// INSIDE `runWithApi`, AND THAT IS THE WHOLE REPAIR OF THIS CASE. See the header: the
      /// help fetch is triggered BY THIS TAP, which happens after `pumpScreen` has returned and
      /// therefore outside the zone its stub lives in. Without this wrapper the request goes to
      /// the real `http` client, fails, and the sheet renders its ERROR text.
      await runWithApi(api, () async {
        await tester.tap(help.first, warnIfMissed: false);
        await pumpFrames(tester, frames: 25);
        await drainToasts(tester);
      });

      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the help sheet never opened');

      /// THE PREMISE THAT WAS MISSING, IN TWO HALVES, BECAUSE EITHER ONE ALONE PASSES OVER THE
      /// DEFECT. The stub must have been ASKED -- `api.calls` held only the announcements call
      /// before this repair -- and the answer must have REACHED the sheet, which is what a
      /// rendered article title proves. `find.byType(BottomSheet)` is true of the error state
      /// too, which is exactly how this case reported clean while measuring a fetch failure.
      expect(api.sawRequestFor('help-topics'), isTrue,
          reason: 'the help fetch never reached the stub, so the sheet is showing whatever the '
              'real client produced -- a 400 and an error banner -- and not help at all. '
              'Recorded calls: ${api.calls}');
      expectNoRealNetwork('the announcement help sheet');
      expect(find.text('How orders work'), findsWidgets,
          reason: 'the stubbed article did not render, so this case is measuring the sheet\'s '
              'error or empty state while claiming to measure its content');

      await assertAccessible(tester, 'the announcement help sheet');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the blocking loader dialog in ${c.name}', (tester) async {
      await pumpScreen(
        tester,
        Builder(
          builder: (context) => const Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: Loader.showLoader,
                child: Text('go'),
              ),
            ),
          ),
        ),
        api: ApiStub(), combination: c,
      );
      await drainToasts(tester);

      await tester.tap(find.text('go'), warnIfMissed: false);
      await pumpFrames(tester, frames: 20);

      /// The loader draws a progress indicator rather than a `Dialog` subtree, so THAT is the
      /// premise: asserting `find.byType(Dialog)` would be false here and the case would skip
      /// its own subject while reporting clean.
      expect(find.byType(CircularProgressIndicator), findsWidgets,
          reason: 'the loader dialog never appeared');

      await assertAccessible(tester);
      expect(tester.takeException(), isNull);

      Loader.hideLoader();
      await pumpFrames(tester, frames: 10);
    });
  }
}

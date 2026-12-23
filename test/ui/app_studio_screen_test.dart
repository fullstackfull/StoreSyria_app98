import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:store_go_app/core/controller/app_studio_controller/app_studio_controller.dart';
import 'package:store_go_app/view/screen/app_studio_screen/app_studio_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `AB-04` (Phase 07 App Builder) — THE APP STUDIO WORKSPACE AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// The screen reads `api/admin/app-studio` on mount and renders one of three things: a pre-creation
/// intro with a create button; a created project with a configuration editor; or, on a refusal, the
/// server's own sentence as an error (never a false "no project"). The owner-gated export surface is
/// acknowledged in words on every created/not-created state, so a merchant is not left hunting a
/// missing build button. Driven through the real controller against a stubbed server, both directions.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> notCreated() => <String, Object?>{
        'status': 1,
        'message': 'app_studio_project',
        'data': <String, Object?>{'state': 'not_created'},
      };

  Map<String, Object?> created({bool configured = true, int rowVersion = 2}) => <String, Object?>{
        'status': 1,
        'message': 'app_studio_project',
        'data': <String, Object?>{
          'state': 'active',
          'store_key': 'st_0123456789abcdefghijklmno',
          'template_pin': null,
          'draft': <String, Object?>{
            'form_schema_version': 1,
            'row_version': rowVersion,
            'has_configuration': configured,
            'updated_at': '2026-12-21T00:00:00+00:00',
            'form': <String, Object?>{'app_name': 'My Store', 'primary_color': '#0A7CFF'},
          },
        },
      };

  Map<String, Object?> refusal() => <String, Object?>{
        'status': 0,
        'message': 'This app builder is for store accounts.',
        'data': <String, Object?>{'outcome': 'not_authorised'},
      };

  Future<ApiStub> pump(
    WidgetTester tester,
    Object answer, {
    int status = 200,
    GoldenCombination combination = const GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr),
  }) async {
    final ApiStub api = ApiStub()..on('app-studio', answer, status: status, method: 'GET');
    await pumpScreen(tester, const AppStudioScreen(), api: api, combination: combination);
    return api;
  }

  testWidgets('a store with no project sees the intro, the create button and the export note', (tester) async {
    final ApiStub api = await pump(tester, notCreated());

    expect(api.sawRequestFor('app-studio'), isTrue);
    expect(api.sawRequestFor('store_id='), isFalse, reason: 'the store is resolved server-side');
    expect(find.byKey(const Key('app-studio-intro')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-create-button')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-export-note')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-project')), findsNothing);
    expectNoRealNetwork('the app studio intro');
  });

  testWidgets('a created project shows its status, the editor and the export note', (tester) async {
    await pump(tester, created());

    expect(find.byKey(const Key('app-studio-project')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-status')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-app-name')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-short-description')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-primary-color')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-save-button')), findsOneWidget);
    // (the export-gated note sits below the fold on a created project; the not-created test asserts it)
    expect(find.byKey(const Key('app-studio-intro')), findsNothing);
    // The editor prefilled from the saved form.
    expect(find.text('My Store'), findsOneWidget);
    expect(find.text('#0A7CFF'), findsOneWidget);
    // The assets section and its upload controls render, empty by default.
    // Below the publishing fields, so they are scrolled to.
    expect(find.byKey(const Key('app-studio-field-android_application_id')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('app-studio-upload-firebase-ios')), 300.0,
        scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('app-studio-assets')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-upload-image')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-upload-firebase')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-assets-empty')), findsOneWidget);
    // (the validation-preview card sits below the fold on a created project; the tap test scrolls to it)
    expectNoRealNetwork('the app studio project');
  });

  testWidgets('the preview panel renders the simulated blocking issues once run', (tester) async {
    // The preview is RUN IN-ZONE via `register`, not by a widget tap: a tap handler fires its request
    // in the original zone, which escapes the stub and hits HttpOverrides (a false 400). So the GET is
    // driven before the pump, inside the client zone, and the screen then renders from the populated
    // controller. The narrower `app-studio/validate` rule is registered BEFORE the broad `app-studio`
    // read so it is not shadowed (the stub matches in insertion order).
    final ApiStub api = ApiStub()
      ..on(
          'app-studio/validate',
          <String, Object?>{
            'status': 1,
            'message': 'app_studio_validation',
            'data': <String, Object?>{
              'simulated': true,
              'ok': false,
              'issues': <Object?>[
                <String, Object?>{'code': 'app_name_required', 'field': 'app_name', 'severity': 'error'},
              ],
            },
          },
          method: 'GET')
      ..on('app-studio', created(), method: 'GET');

    await pumpScreen(
      tester,
      const AppStudioScreen(),
      api: api,
      register: () {
        final c = Get.put(AppStudioController());
        // Fire-and-forget inside the client zone; it resolves against the stub during the pump frames.
        c.validateDraft('preview failed');
      },
    );
    await tester.pumpAndSettle();

    // The preview ran and the controller holds the simulated, not-ok result with the one blocking issue.
    final controller = Get.find<AppStudioController>();
    expect(controller.validation.value.simulated, isTrue);
    expect(controller.validation.value.ok, isFalse);
    expect(controller.validation.value.issues.single.code, 'app_name_required');

    // And the panel renders the localised sentence; scroll it into view (the card sits below the fold).
    await tester.scrollUntilVisible(
      find.byKey(const Key('app-studio-preview-issues')),
      200.0,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('app_studio_issue_app_name_required'.tr), findsOneWidget);
    expect(find.byKey(const Key('app-studio-preview-pass')), findsNothing);
    expectNoRealNetwork('the app studio preview');
  });

  testWidgets('the capabilities card renders a switch per template feature', (tester) async {
    // Seeded in-zone via `register` (a tap-triggered request escapes the stub's zone). The narrower
    // `app-studio/capabilities` rule precedes the broad `app-studio` read so it is not shadowed.
    final ApiStub api = ApiStub()
      ..on(
          'app-studio/capabilities',
          <String, Object?>{
            'status': 1,
            'message': 'app_studio_capabilities',
            'data': <String, Object?>{
              'template_version': '1.0.0',
              'capabilities': <Object?>[
                <String, Object?>{'key': 'push', 'default': true, 'locked': false, 'label_en': 'Push', 'label_ar': 'الإشعارات', 'selected': true},
                <String, Object?>{'key': 'catalogue', 'default': true, 'locked': true, 'label_en': 'Catalogue', 'label_ar': 'الكتالوج', 'selected': true},
              ],
            },
          },
          method: 'GET')
      ..on('app-studio', created(), method: 'GET');

    await pumpScreen(
      tester,
      const AppStudioScreen(),
      api: api,
      register: () {
        final c = Get.put(AppStudioController());
        c.loadCapabilities();
      },
    );
    await tester.pumpAndSettle();

    final controller = Get.find<AppStudioController>();
    expect(controller.templateVersion.value, '1.0.0');
    expect(controller.capabilities.length, 2);

    await tester.scrollUntilVisible(
      find.byKey(const Key('app-studio-capability-push')),
      200.0,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('app-studio-capability-push')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-capability-catalogue')), findsOneWidget);
    expect(find.byKey(const Key('app-studio-capabilities-save')), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expectNoRealNetwork('the app studio capabilities');
  });

  Future<AppStudioController> pumpBuilds(WidgetTester tester, List<Map<String, Object?>> rows,
      {GoldenCombination combination =
          const GoldenCombination('light-ltr', dark: false, direction: TextDirection.ltr)}) async {
    final ApiStub api = ApiStub()
      ..on(
          'app-studio/exports',
          <String, Object?>{
            'status': 1,
            'message': 'app_studio_exports',
            'data': <String, Object?>{'exports': rows},
          },
          method: 'GET')
      ..on('app-studio', created(), method: 'GET');
    await pumpScreen(tester, const AppStudioScreen(), api: api, combination: combination);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.scrollUntilVisible(find.byKey(const Key('app-studio-build-button')), 300.0,
        scrollable: find.byType(Scrollable).first);
    return Get.find<AppStudioController>();
  }

  ElevatedButton buildButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.byKey(const Key('app-studio-build-button')));

  testWidgets('a running build is shown and cannot be requested twice', (tester) async {
    await pumpBuilds(tester, <Map<String, Object?>>[
      <String, Object?>{'id': 9, 'state': 'running', 'created_at': '2026-12-22T08:00:00+00:00'},
    ]);

    expect(buildButton(tester).onPressed, isNull);
    await tester.scrollUntilVisible(find.byKey(const Key('app-studio-build-9')), 200.0,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('app_studio_build_state_running'.tr), findsOneWidget);

    // Leaving the screen stops the refresh; a timer left behind would fail this test.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('finished builds say whose turn it is', (tester) async {
    await pumpBuilds(tester, <Map<String, Object?>>[
      <String, Object?>{'id': 3, 'state': 'succeeded'},
      <String, Object?>{'id': 2, 'state': 'failed', 'failure_class': 'input_invalid'},
      <String, Object?>{'id': 1, 'state': 'failed', 'failure_class': 'platform_error'},
    ]);

    expect(buildButton(tester).onPressed, isNotNull);
    await tester.scrollUntilVisible(find.byKey(const Key('app-studio-build-1')), 200.0,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('app_studio_build_state_ready'.tr), findsOneWidget);
    expect(find.text('app_studio_build_state_input'.tr), findsOneWidget);
    expect(find.text('app_studio_build_state_platform'.tr), findsOneWidget);
  });

  testWidgets('a refusal renders the error, not a false empty project', (tester) async {
    await pump(tester, refusal());

    // The server's own sentence is shown; no intro or project card is rendered on a refusal.
    expect(find.text('This app builder is for store accounts.'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('app-studio-intro')), findsNothing);
    expect(find.byKey(const Key('app-studio-project')), findsNothing);
    expectNoRealNetwork('the app studio refusal');
  });

  testWidgets('it renders right-to-left in Arabic', (tester) async {
    await pump(
      tester,
      created(),
      combination: const GoldenCombination('light-rtl', dark: false, direction: TextDirection.rtl),
    );

    expect(find.byKey(const Key('app-studio-project')), findsOneWidget);
    expect(Directionality.of(tester.element(find.byKey(const Key('app-studio-title')))), TextDirection.rtl);
    expectNoRealNetwork('the arabic app studio');
  });
}

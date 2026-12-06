import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/screen/plans/my_plan_screen.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

/// P2.5-FLUTTER-MYPLAN — the merchant's subscription, its limits and its expiry.
/// =================================================================================================
///
/// **The screen registers its own controller** (`my_plan_screen.dart:19` does
/// `Get.put(PlanController())` in a field initialiser), so this test registers nothing — and must
/// build the screen inside the pump rather than constructing it early, which is the trap that
/// `StoreSettingScreen` already taught this suite.
///
/// **The model is forgiving, which is the hazard.** Every field in `my_plan_model.dart` is read as
/// `json['x'] ?? default` and every nested object through `jsonMap(...)`, so a payload missing
/// `limits` does not throw — it renders `0 / 0 products`, which looks like a real answer about a
/// real plan. That is why the fixture is written out in full and why the assertions below name a
/// figure from it rather than merely checking that something rendered.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  for (final combination in kFourCombinations) {
    testWidgets('my plan renders the plan, its usage and its expiry in ${combination.name}',
        (tester) async {
      final api = ApiStub()..on('indexAllPlan', currentPlanResponse());

      await pumpScreen(
        tester,
        // Built inside a Builder: the screen's `Get.put(PlanController())` runs in a field
        // initialiser, so constructing it outside the pump registers the controller before the
        // harness has set up its bindings.
        Builder(builder: (_) => const MyPlanScreen()),
        api: api,
        combination: combination,
      );

      await pumpUntil(
        tester,
        () => api.sawRequestFor('indexAllPlan'),
        reason: 'the plan endpoint was never called. Recorded: ${api.calls}',
      );
      await pumpFrames(tester, frames: 14);
      await drainToasts(tester);

      expect(tester.takeException(), isNull, reason: 'my plan threw in ${combination.name}');

      // A FIGURE FROM THE FIXTURE, not merely "something rendered". The model defaults every
      // missing field to zero, so a screen reading `0` is what a wrong payload looks like.
      expect(find.textContaining('Growth'), findsWidgets,
          reason: 'the plan name is not on the plan screen, so the payload did not reach it');

      final context = tester.element(find.byType(MyPlanScreen));
      expect(Directionality.of(context), combination.direction,
          reason: 'my plan rendered the wrong direction in ${combination.name}');
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
        reason: 'my plan rendered the wrong brightness in ${combination.name}',
      );

      final captured = await captureScreen(tester, captureName('flutter-my-plan', combination));
      if (captureDir != null) {
        expect(captured, isNotNull);
        expect(captured!.lengthSync(), greaterThan(1000),
            reason: 'the my-plan capture is suspiciously small');
      }
    });
  }

  /// An expired plan must render, because that is the state the screen exists to warn about and
  /// the one a merchant is most likely to be looking at when something has gone wrong.
  testWidgets('an expired plan renders without throwing', (tester) async {
    final api = ApiStub()..on('indexAllPlan', expiredPlanResponse());

    await pumpScreen(tester, Builder(builder: (_) => const MyPlanScreen()), api: api);
    await pumpFrames(tester, frames: 16);
    await drainToasts(tester);

    expect(tester.takeException(), isNull,
        reason: 'an expired plan threw rather than rendering its expiry notice');
  });

  /// `D-30` -- THE STATUS ROW PRINTED A MACHINE VALUE.
  ///
  /// `plan_status.status` is the server's stable key, not a sentence.
  /// `Api\DashboardController::indexAllPlan()` writes four of them today -- `active`, `expired`,
  /// `expiring_soon`, `unlimited` -- so two already reached a merchant as lower-case English tokens,
  /// and `App\Support\Saas\SubscriptionLifecycle` holds nine more. The SaaS lane's plan-quota
  /// change puts those on this key, which is how `in_grace` was about to be shown to a paying
  /// merchant whose subscription the platform was still honouring.
  ///
  /// DRIVEN ON THE SCREEN AND NOT ONLY ON THE MODEL, because the model cannot fail this way: the
  /// defect was a widget printing the wrong FIELD, and a model test of a correct field would have
  /// passed throughout.
  Map<String, dynamic> planWithStatus(String status, {String? stateLabel}) {
    final Map<String, dynamic> payload = currentPlanResponse();
    final Map<String, dynamic> planStatus =
        ((payload['data'] as Map<String, dynamic>)['current_plan']
            as Map<String, dynamic>)['plan_status'] as Map<String, dynamic>;

    planStatus['status'] = status;
    if (stateLabel != null) planStatus['state_label'] = stateLabel;

    return payload;
  }

  Future<void> openPlan(WidgetTester tester, Map<String, dynamic> payload) async {
    final api = ApiStub()..on('indexAllPlan', payload);

    await pumpScreen(tester, Builder(builder: (_) => const MyPlanScreen()), api: api);

    await pumpUntil(
      tester,
      () => api.sawRequestFor('indexAllPlan'),
      reason: 'the plan endpoint was never called. Recorded: ${api.calls}',
    );
    await pumpFrames(tester, frames: 14);
    await drainToasts(tester);

    expect(tester.takeException(), isNull);
  }

  testWidgets('a lifecycle state is never printed to the merchant raw', (tester) async {
    await openPlan(tester, planWithStatus('in_grace'));

    expect(find.textContaining('in_grace'), findsNothing,
        reason: 'the merchant is reading a machine value. `PlanStatus.label` resolves the known '
            'states; `planStatus.status` is the field that must never reach a Text widget.');
    expect(find.text('Expired, within the grace period'), findsOneWidget,
        reason: 'the state is one this app knows, so it must be said in the phone\'s own language '
            'rather than left to the server, whose label is resolved from `users.language`');
  });

  testWidgets('a state this app has never heard of shows the server sentence', (tester) async {
    await openPlan(
      tester,
      planWithStatus('suspended_by_operator', stateLabel: 'Suspended by the platform'),
    );

    expect(find.textContaining('suspended_by_operator'), findsNothing);
    expect(find.text('Suspended by the platform'), findsOneWidget,
        reason: 'a state the client cannot name must still say something true, which is the only '
            'thing `state_label` is read for');
  });

  testWidgets('expiring_soon -- which the server sends TODAY -- is a sentence', (tester) async {
    // NOT A HYPOTHETICAL. `indexAllPlan` writes this literal when the plan expires within the
    // warning window, and no `state_label` accompanies it on the current server, so the screen was
    // printing `expiring_soon` to merchants before this change.
    await openPlan(tester, planWithStatus('expiring_soon'));

    expect(find.textContaining('expiring_soon'), findsNothing);
    expect(find.text('Expiring soon'), findsOneWidget);
  });
}

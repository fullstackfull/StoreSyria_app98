import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/screen/announcement_screen/announcement_screen.dart';

import 'screen_harness.dart';

/// THE ESCAPE DETECTOR'S OWN CONTROLS, IN BOTH DIRECTIONS.
/// =================================================================================================
///
/// `realHttpClientsCreated` exists because this harness's stub is a ZONE VALUE: anything a test
/// triggers after `pumpScreen` has returned -- a tap that opens a sheet, a drag that loads the
/// next page -- runs outside that zone and never reaches the stub. The app's network layer
/// catches the result and the screen renders its error or empty state, so the test goes on to
/// judge THAT while naming the surface it meant to judge.
///
/// FOUR SURFACES WERE DOING EXACTLY THIS, all of them passing: the announcement help sheet
/// (judging an error banner) and the delivery-man, customer and product pickers (judging an empty
/// list). One of the three, once its rows existed, was throwing a framework assertion on every
/// row it drew.
///
/// A DETECTOR THAT CANNOT FAIL IS NOT A DETECTOR, so this file drives one surface both ways: the
/// same tap, inside the zone and outside it. If the inside case ever starts counting an escape,
/// or the outside case stops, the instrument has moved and everything asserted with it is
/// suspect.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> announcements() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'locale': 'en',
          'live_count': 0,
          'announcements': <Object?>[],
        },
      };

  Map<String, Object?> helpTopics() => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'locale': 'en',
          'surface': 'orders',
          'known': true,
          'articles': <Object?>[],
        },
      };

  ApiStub stub() => ApiStub()
    ..on('announcements', announcements())
    ..on('help-topics', helpTopics());

  testWidgets('a fetch inside the zone is not counted as an escape', (tester) async {
    final ApiStub api = stub();

    /// The announcements fetch runs from the screen's own `onInit`, which happens INSIDE
    /// `pumpScreen`'s `runWithClient`.
    await pumpScreen(tester, const AnnouncementScreen(helpSurface: 'orders'), api: api);
    await pumpFrames(tester, frames: 15);
    await drainToasts(tester);

    expect(api.sawRequestFor('announcements'), isTrue,
        reason: 'the screen made no request at all, so neither direction of this file is being '
            'measured');
    expectNoRealNetwork('the announcement screen on mount');
  });

  testWidgets('the SAME fetch outside the zone is counted', (tester) async {
    final ApiStub api = stub();

    await pumpScreen(tester, const AnnouncementScreen(helpSurface: 'orders'), api: api);
    await pumpFrames(tester, frames: 15);
    await drainToasts(tester);

    /// DELIBERATELY NOT WRAPPED. The help fetch is triggered by this tap, after `pumpScreen` has
    /// returned, so it runs in the original zone.
    await tester.tap(find.byIcon(Icons.help_outline).first, warnIfMissed: false);
    await pumpFrames(tester, frames: 25);
    await drainToasts(tester);

    expect(realHttpClientsCreated, greaterThan(0),
        reason: 'an out-of-zone fetch was NOT counted, so `expectNoRealNetwork` has gone '
            'vacuous everywhere it is used. Either the harness stopped wrapping the binding\'s '
            'HttpOverrides, or this screen stopped fetching on this tap');
    expect(api.sawRequestFor('help-topics'), isFalse,
        reason: 'the escaped request reached the stub after all, which would mean the zone is no '
            'longer what decides -- re-read this file rather than adjusting it');
  });

  testWidgets('the counter is reset between tests', (tester) async {
    expect(realHttpClientsCreated, 0,
        reason: 'the previous case\'s escape is still counted here, so an assertion in any later '
            'test would fail for somebody else\'s reason. `resetScreenHarness` clears it');
  });
}

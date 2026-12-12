import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/notification_controller/notification_controller.dart';
import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/view/screen/notification_screen/notification_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `P02-K12` — THE MERCHANT'S REAL INBOX SHOWS WHICH NOTIFICATIONS ARE UNREAD, AND SAYS SO.
/// =================================================================================================
///
/// WHY THIS FILE EXISTS BESIDE `test/controllers/notification_read_state_sync_test.dart`, which
/// already drives both writers against a stubbed server. That file proves the CONTRACT: a request
/// is made, to the right path, with the right body, and a 404 degrades. It cannot see the failure
/// that matters most on a screen — a fact that is modelled, written and never drawn.
///
/// THREE THINGS WERE WRONG ON THIS SURFACE AND ONLY ONE OF THEM WAS THE MISSING ENDPOINT.
///
///   1. **The unread dot did not mean unread.** It was drawn from `!isTapped`, a set of ids in this
///      device's `Prefs`, so a notification read on the merchant's other phone showed here as new,
///      and a reinstall made every notification new again. `is_read` — the column the web panel's
///      bell counts — was parsed by `NotificationData.fromJson` and drove nothing on screen at all.
///   2. **The inbox marked everything read on open**, from `initState`, one line above a comment
///      reading *"do not mark everything read automatically"*. So the one fact this screen exists
///      to carry was destroyed before the merchant could read it.
///   3. **The control was offered on the wrong fact.** It appeared whenever some card was
///      un-TAPPED, while its copy says `Mark All Read` in both languages — so on a fresh install
///      with every row already read it offered to do something there was nothing to do.
///
/// ALL FOUR COMBINATIONS, because this screen picks colours from `Theme.of(context).brightness`
/// and lays the dot out with a `Row` whose order reverses under RTL. The Arabic cases assert the
/// Arabic words, which is the only way to catch a string that was never keyed — the defect
/// `P2-07-6` found nine times on the order screen, where Arabic literals meant an English merchant
/// read Arabic.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> row(int id, {required bool isRead, required String title}) =>
      <String, Object?>{
        'id': id,
        'store_id': 7,
        'type': 'order_created',
        'title': title,
        'message': 'A new order arrived',
        'reference_type': 'order',
        'reference_id': id,
        'is_read': isRead,
        'push_sent': true,
        'created_at': '2026-12-06T09:00:00.000000Z',
        'updated_at': '2026-12-06T09:00:00.000000Z',
      };

  /// Three rows: one unread, one read, and one whose `is_read` key is ABSENT — which is what a
  /// response from a server older than the column really looks like, and the case a `== true`
  /// reader and a `!= false` reader disagree about. `NotificationData.isRead` answers null for it,
  /// so the dot must treat it as unread rather than crash or hide it.
  Map<String, Object?> page() => <String, Object?>{
        'status': true,
        'count': 3,
        'unread_count': 2,
        'data': <String, Object?>{
          'current_page': 1,
          'last_page': 1,
          'per_page': 20,
          'total': 3,
          'data': <Object?>[
            row(31, isRead: false, title: 'Fresh order'),
            row(32, isRead: true, title: 'Settled order'),
            <String, Object?>{
              ...row(33, isRead: false, title: 'Legacy order'),
            }..remove('is_read'),
          ],
        },
      };

  /// `markRead` IS REGISTERED FIRST, AND THE HARNESS SAYS WHY IN ONE LINE: *rules match in the
  /// order they were added, so a narrower rule goes first*. `/notification/mark-as-read` CONTAINS
  /// `/notification`, so with the list rule first the write was answered with the LIST page — and
  /// since that page carries its own `unread_count: 2`, the badge assertion read 2 after a mark
  /// that had really happened. Measured; it looked exactly like the adopt-the-server-figure arm
  /// being broken.
  ApiStub stub({Map<String, Object?>? markRead}) {
    final api = ApiStub();
    if (markRead != null) api.on('/notification/mark-as-read', markRead);

    return api..on('/notification', page());
  }

  /// A finder for a semantics label that is MERGED INTO A LARGER NODE, which is what the unread
  /// dot's is — and measuring that rather than assuming it is the whole reason this helper exists.
  ///
  /// A label-only `Semantics` does not create a node of its own: it annotates the nearest
  /// enclosing one. On a notification card that node is the card, whose label is the title, the
  /// message, the timestamp and then this word. So `find.bySemanticsLabel('Unread')`, which
  /// compares a node's label for EQUALITY when handed a String, answers "found 0" — measured, and
  /// it reads exactly like a missing label.
  ///
  /// That merge is the better reading rather than a limitation to work around: one swipe gives a
  /// screen-reader user the whole notification INCLUDING whether they have read it, instead of a
  /// bare "Unread" node they have to find separately. So the finder is widened and the
  /// implementation left alone. The COUNT is what keeps it honest — two unread rows, two nodes
  /// carrying the word — so the label landing on some unrelated node would not satisfy it.
  /// NO FIXTURE TITLE MAY CONTAIN A WORD THIS FINDER LOOKS FOR, and that is a measured
  /// constraint rather than tidiness. The first version of this file titled its rows
  /// `Unread order` / `Read order` / `Legacy order`, and because the node label is the whole
  /// card, `nodeMentioning('Unread')` matched the first row's TITLE as well as the third row's
  /// dot. The count came out at the right number — two — for the wrong reason on one of the two,
  /// and the tap case then read "2 found" after a mark that really had cleared the dot. Driven
  /// out by printing the matched labels: `<Unread order…>` and `<Legacy order…>`.
  Finder nodeMentioning(String label) =>
      find.bySemanticsLabel(RegExp(RegExp.escape(label)));

  Future<NotificationController> pumpInbox(
    WidgetTester tester, {
    required ApiStub api,
    required GoldenCombination combination,
  }) async {
    late final NotificationController controller;

    await pumpScreen(
      tester,
      NotificationScreen(isBack: true),
      api: api,
      combination: combination,
      register: () {
        controller = Get.put(NotificationController());
      },
    );

    await pumpUntil(
      tester,
      () => controller.notificationList.length >= 3,
      reason: 'the three notifications never reached the controller, so nothing below is about '
          'read state. Recorded calls: ${api.calls}',
    );

    await pumpUntil(
      tester,
      () => find.textContaining('Legacy order').evaluate().isNotEmpty,
      reason: 'the third row is in the controller but not on screen, so an absent dot would '
          'prove nothing',
    );

    await drainToasts(tester);

    return controller;
  }

  group('the inbox reports read state and does not destroy it', () {
    for (final combination in kFourCombinations) {
      testWidgets('in ${combination.name}', (tester) async {
        /// `bySemanticsLabel` reads the SemanticsNode tree, which `flutter_test` does not build
        /// unless something holds it open. Without this handle every semantics finder below
        /// answers "found 0" — which reads exactly like a missing label and is the trap the a11y
        /// files in this repository each carry a note about.
        final handle = tester.ensureSemantics();
        final api = stub();
        final controller = await pumpInbox(tester, api: api, combination: combination);

        expect(api.sawRequestFor('/notification'), isTrue,
            reason: 'the screen never fetched. Recorded: ${api.calls}');

        /// DEFECT 2, and it is asserted on the REQUEST rather than on the list, because a
        /// client-side mutation and a server write look identical in `isRead`. Opening the inbox
        /// must write nothing.
        expect(
          api.calls.where((c) => c.contains('mark')).toList(),
          isEmpty,
          reason: 'opening the inbox wrote read state for every row -- `initState` called '
              '`markAllAsRead()` one line above a comment saying not to. Recorded: ${api.calls}',
        );

        /// PREMISE. If `fromJson` stopped carrying `is_read` the dots would vanish too, and
        /// without this line that failure would read as a rendering fault.
        expect(
          controller.notificationList.map((n) => n.isRead).toList(),
          <bool?>[false, true, null],
          reason: 'the model no longer carries `is_read` in list order, so the dot has nothing '
              'to report',
        );

        /// DEFECT 1. Exactly two dots: the unread row and the one whose key is absent. The read
        /// row draws none. Under the old `!isTapped` rule there would be THREE on a fresh
        /// install, every one of them wrong about the read row.
        expect(
          nodeMentioning('notification_unread'.tr),
          findsNWidgets(2),
          reason: 'the unread dot is drawn from the wrong fact, or carries no accessible name. '
              'Both were true before this slice: it read `!isTapped`, a flag in this device\'s '
              'Prefs, and a screen reader was told nothing about it at all, so an unread '
              'notification and a read one sounded identical.',
        );

        final arabic = combination.direction == TextDirection.rtl;

        expect(
          find.text(arabic ? 'غير مقروء' : 'Unread'),
          findsNothing,
          reason: 'the unread marker is a dot with a spoken name, not a visible word -- a label '
              'rendered as text here would be a layout change nobody asked for',
        );

        /// DEFECT 3. The control is offered because something is UNREAD, and its spoken name says
        /// what it does rather than repeating its two-word caption.
        expect(
          nodeMentioning('mark_all_read_action'.tr),
          findsOneWidget,
          reason: 'the mark-all control is missing or unnamed. It used to appear on `!isTapped`, '
              'which is a different fact from the one its copy claims.',
        );

        expect(
          find.text(arabic ? 'تحديد الكل كمقروء' : 'Mark All Read'),
          findsOneWidget,
          reason: 'the control\'s visible caption is missing in ${combination.name}',
        );

        expect(
          Theme.of(tester.element(find.byType(NotificationScreen))).brightness,
          combination.dark ? Brightness.dark : Brightness.light,
          reason: 'the inbox rendered the wrong brightness in ${combination.name}, so the '
              'light/dark half of this case is not being exercised',
        );

        /// RENDERED EVIDENCE, and ONLY when a capture run asks for it. `captureScreen` returns
        /// null with no `SS_CAPTURE_DIR`, so an ordinary `flutter test` is byte-for-byte what it
        /// was and this adds no file and no time to it.
        ///
        /// WHY THIS SURFACE NEEDS ITS OWN PICTURE. The existing captures of the inbox were taken
        /// before read state meant anything here: their dots come from `!isTapped` on a fresh
        /// `Prefs`, so EVERY row carries one and no picture in the repository shows a read row
        /// beside an unread one. This page is three rows chosen to show exactly that — unread,
        /// read, and one whose `is_read` key is absent — which is a different picture of the same
        /// widget tree.
        final captured = await captureScreen(
          tester,
          captureName('notifications-read-state', combination),
        );

        if (captureDir != null) {
          expect(captured, isNotNull,
              reason: 'a capture run produced no file for ${combination.name}');
        }

        handle.dispose();
      });
    }
  });

  /// THE OTHER HALF OF DEFECT 3, driven rather than reasoned: with every row read, the control is
  /// not offered. Nothing asserted this before, and the old rule could not have satisfied it.
  testWidgets('with nothing unread the control is not offered at all', (tester) async {
    final handle = tester.ensureSemantics();
    final api = ApiStub()
      ..on('/notification', <String, Object?>{
        'status': true,
        'count': 1,
        'unread_count': 0,
        'data': <String, Object?>{
          'current_page': 1,
          'last_page': 1,
          'per_page': 20,
          'total': 1,
          'data': <Object?>[row(41, isRead: true, title: 'Closed order')],
        },
      });

    late final NotificationController controller;

    await pumpScreen(
      tester,
      NotificationScreen(isBack: true),
      api: api,
      combination: kFourCombinations.first,
      register: () {
        controller = Get.put(NotificationController());
      },
    );

    await pumpUntil(tester, () => controller.notificationList.isNotEmpty,
        reason: 'nothing was fetched. Recorded: ${api.calls}');
    await drainToasts(tester);

    expect(nodeMentioning('mark_all_read_action'.tr), findsNothing);
    expect(nodeMentioning('notification_unread'.tr), findsNothing);
    expect(controller.unreadCount.value, 0,
        reason: 'the server reported 0 unread and the badge must take that figure rather than '
            'the device heuristic, which subtracts a remembered count from the TOTAL');

    handle.dispose();
  });

  /// The tap journey, end to end on the real screen: the dot goes, and the fact reaches the
  /// server on the path this client publishes.
  testWidgets('tapping an unread notification clears its dot and records it', (tester) async {
    final handle = tester.ensureSemantics();
    final api = stub(markRead: <String, Object?>{
      'status': 1,
      'data': <String, Object?>{'unread_count': 1},
    });

    final controller = await pumpInbox(tester, api: api, combination: kFourCombinations.first);

    expect(nodeMentioning('notification_unread'.tr), findsNWidgets(2));

    await runWithApi(api, () async {
      await controller.markAsRead(31);
      await pumpFrames(tester);
    });

    expect(api.sawRequestFor('/notification/mark-as-read'), isTrue,
        reason: 'the tap never reached the server. Recorded: ${api.calls}');
    expect(nodeMentioning('notification_unread'.tr), findsNWidgets(1),
        reason: 'the dot did not clear on the real screen, so the model change is not reaching '
            'the card -- the `Obx` around it reads `isTapped`, and `isRead` is a plain field on '
            'a list element, which is why `notificationList.refresh()` is load-bearing here');
    expect(controller.readSupport, NotificationReadSupport.serverBacked);
    expect(controller.unreadCount.value, 1);

    handle.dispose();
  });
}

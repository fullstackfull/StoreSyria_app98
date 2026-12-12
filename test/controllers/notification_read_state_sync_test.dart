import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/controller/notification_controller/notification_controller.dart';
import 'package:store_go_app/core/model/notification_model.dart';
import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/utils/prefer.dart';

import '../support/screen_harness.dart';

/// `P02-K12` — THE MERCHANT'S NOTIFICATION READ STATE NEVER LEFT THE DEVICE.
/// =================================================================================================
///
/// THE DEFECT, AND IT IS A DEFECT RATHER THAN A MISSING FEATURE. `store_notifications.is_read` is a
/// column the server owns; the merchant web panel writes it and its bell counts unread rows from
/// it. `Api\DashboardController::noti()` paginates whole `StoreNotification` models, so the column
/// is already on this client's wire and `NotificationData.isRead` already parses it.
///
/// `NotificationController.markAsRead` and `markAllAsRead` set `isRead = true` in the in-memory
/// list, adjusted the badge, and **made no request**. So the next `getNotifications()` — a
/// pull-to-refresh, a store switch, the next cold start — read `is_read: false` back and every
/// notification the merchant had just read was unread again. A second device never saw the first
/// one's reading. Reading a notification in the app left the web bell untouched, and clearing the
/// web bell left the app's list untouched.
///
/// **And the screen told the merchant otherwise.** The app-bar control's key is `mark_all_tapped`
/// but its rendered copy is `Mark All Read` / `تحديد الكل كمقروء` in both languages. The inbox also
/// called that writer automatically from `initState`, one line above a comment reading *"do not
/// mark everything read automatically"*.
///
/// -------------------------------------------------------------------------------------------------
///  WHY THESE CASES DRIVE THE REAL REPOSITORY THROUGH A STUBBED SERVER
/// -------------------------------------------------------------------------------------------------
///
/// A fake repository would prove the controller calls a method. It would NOT prove that the method
/// reaches a path, or which body it sends, or what the controller does with a 404 — and the whole
/// of this slice is a contract with a server endpoint that does not exist yet. `ApiStub` answers
/// the real `http` client inside `runWithApi`, so `api.calls` is the evidence that a request was
/// made at all, which is the one thing the old implementation could never have produced.
///
/// -------------------------------------------------------------------------------------------------
///  THE SEAM IS THE POINT OF HALF THESE CASES
/// -------------------------------------------------------------------------------------------------
///
/// `POST /notification/mark-as-read` and `POST /notification/mark-all-as-read` are a public API
/// addition and the server does not have them. So the client is built against them and **degrades
/// to exactly the old behaviour on a 404**: the optimistic update stays, [NotificationReadSupport]
/// latches to `deviceOnly`, and nothing is attempted again this session. A refusal — an endpoint
/// that exists and says no — is the opposite and rolls the card back, because a card left looking
/// read against a server that declined to record it is the lie this slice removes.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// One page of the list response, in the shape `noti()` really answers:
  /// `{status, data: <paginator>, count}`.
  Map<String, Object?> page({
    required List<Map<String, Object?>> rows,
    int? unreadCount,
  }) =>
      <String, Object?>{
        'status': true,
        if (unreadCount != null) 'unread_count': unreadCount,
        'count': rows.length,
        'data': <String, Object?>{
          'current_page': 1,
          'last_page': 1,
          'per_page': 20,
          'total': rows.length,
          'data': rows,
        },
      };

  Map<String, Object?> row(int id, {required bool isRead}) => <String, Object?>{
        'id': id,
        'store_id': 7,
        'type': 'order_created',
        'title': 'Order #$id',
        'message': 'A new order arrived',
        'reference_type': 'order',
        'reference_id': id,
        'is_read': isRead,
        'push_sent': true,
        'created_at': '2026-12-06T09:00:00.000000Z',
        'updated_at': '2026-12-06T09:00:00.000000Z',
      };

  /// A controller holding [rows], without running `onInit` — which would register with
  /// `StoreChangeService` and fetch. These cases are about the WRITERS.
  NotificationController controllerWith(List<Map<String, Object?>> rows) {
    final c = NotificationController();
    c.notificationList.value = <NotificationData>[
      for (final r in rows) NotificationData.fromJson(r),
    ];
    c.unreadCount.value = rows.where((r) => r['is_read'] != true).length;

    return c;
  }

  /// The decoded body of the first request whose path contains [fragment].
  Map<String, dynamic> bodyOf(List<_Sent> sent, String fragment) =>
      jsonDecode(sent.firstWhere((s) => s.path.contains(fragment)).body)
          as Map<String, dynamic>;

  group('marking one notification read', () {
    /// THE DEFECT. Deleting the `notificationRepository.markAsRead(...)` call from the controller
    /// turns this case red and leaves the optimistic-update case below green — which is exactly
    /// the pair of readings the old implementation produced, and why nothing caught it.
    test('reaches the server, on the merchant path, with the row and the store', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'message': 'ok', 'unread_count': 1},
        });
      final sent = _record(api);
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(
        api.sawRequestFor('/notification/mark-as-read'),
        isTrue,
        reason: 'markAsRead made no request at all, which is the original defect: the read state '
            'stayed on the device and the next refresh undid it. Recorded calls: ${api.calls}',
      );

      final body = bodyOf(sent, '/notification/mark-as-read');
      expect(body['notification_id'], 11);
      expect(body['store_id'], '7');
      expect(body.keys.toSet(), <String>{'store_id', 'notification_id'},
          reason: 'NotificationReadState.markOneBody is the one place this body is spelled, so an '
              'extra or renamed key here is a contract change nobody asked for');
    });

    test('the card changes immediately, before the round trip resolves', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read',
            <String, Object?>{'status': 1, 'data': <String, Object?>{}});
      final c = controllerWith(<Map<String, Object?>>[row(11, isRead: false)]);

      final pending = runWithApi(api, () => c.markAsRead(11));

      expect(c.notificationList.first.isRead, isTrue,
          reason: 'the merchant taps a card and this same gesture pushes the order detail, so a '
              'card that waits for a round trip slides off screen still looking unread');
      expect(c.unreadCount.value, 0);

      await pending;
    });

    /// The server's own unread figure wins, because it counts the whole table rather than the
    /// twenty rows this page holds.
    test('an unread_count in the answer becomes the badge', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'unread_count': 4},
        });
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.unreadCount.value, 4);
      expect(c.serverUnreadCount, 4);
      expect(c.readSupport, NotificationReadSupport.serverBacked);
    });

    /// A REFUSAL IS ROLLED BACK. `ApiResponser::error()` answers HTTP **200** with `status: 0`, so
    /// this arrives in `onSuccess` and only `apiRefused` can see it — the trap `CLAUDE.md` records
    /// and `network/result.dart` was written for. A staff member without the permission that type
    /// of notification needs is the live case.
    test('a status:0 refusal puts the card back and keeps the badge', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{
          'status': 0,
          'data': <String, Object?>{
            'message': 'You do not have permission to perform this action.',
          },
        });
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.notificationList.first.isRead, isFalse,
          reason: 'a card left looking read against a server that refused to record it is the '
              'same lie this slice exists to remove, one refusal further on');
      expect(c.unreadCount.value, 2);
      expect(c.readSupport, NotificationReadSupport.serverBacked,
          reason: 'the endpoint answered, so it exists; a refusal is not an absence');
    });

    /// THE SEAM. The endpoint does not exist on the server yet.
    test('a 404 keeps the local change, latches deviceOnly, and stops asking', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{'message': 'Not Found'},
            status: 404);
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.notificationList.first.isRead, isTrue,
          reason: 'on a server without the endpoint the app must behave exactly as it did before '
              'this slice -- a merchant watching their tap undo itself would be a regression');
      expect(c.unreadCount.value, 1);
      expect(c.readSupport, NotificationReadSupport.deviceOnly);

      final callsAfterFirst = api.calls.length;
      await runWithApi(api, () => c.markAsRead(12));

      expect(api.calls.length, callsAfterFirst,
          reason: 'once a 404 has settled the question, every later tap must stay local rather '
              'than spending a request to be told the same thing');
      expect(c.notificationList[1].isRead, isTrue);
    });

    /// THE 404 THAT IS *NOT* THE SEAM, AND THE DEFECT THE PAIR ABOVE AND BELOW COULD NOT SEE.
    ///
    /// The implemented endpoint answers 404 for an absent or unreadable row -- correct HTTP, and
    /// what the contract asks for. The latch read the status code alone, so ONE STALE NOTIFICATION
    /// ID TURNED THE FEATURE OFF FOR THE WHOLE SESSION. The discriminator is the body: this one
    /// carries the `ApiResponser` envelope, the case above carries Laravel's routing message.
    test('a 404 CARRYING THE API ENVELOPE is a refusal, not a missing endpoint', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{
          'status': 0,
          'message': 'fail',
          'data': <String, Object?>{'message': 'Notification not found.'},
        }, status: 404);
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.readSupport, isNot(NotificationReadSupport.deviceOnly),
          reason: 'a row that is gone says nothing about whether the endpoint exists; latching '
              'here is the defect, and it cost every LATER notification its server-backed write');
      expect(c.notificationList.first.isRead, isFalse,
          reason: 'the handler answered and did not record the read, so the card must not keep '
              'claiming it -- the same treatment a 403 gets');
      expect(c.unreadCount.value, 2);

      // THE HALF THAT MATTERS: the next tap still reaches the server, and still records.
      //
      // A SECOND STUB RATHER THAN A SECOND `on()` ON THE FIRST. `ApiStub`'s rules match in the
      // order they were added, so adding a 200 rule for the same fragment leaves the 404 rule
      // winning -- which is how this assertion first failed, reporting `unknown` where the fix
      // works perfectly well. The stub was right and the test was wrong.
      final healthy = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'message': 'ok', 'unread_count': 1},
        });

      await runWithApi(healthy, () => c.markAsRead(12));

      expect(healthy.sawRequestFor('/notification/mark-as-read'), isTrue,
          reason: 'one gone row must not silence the session');
      expect(c.readSupport, NotificationReadSupport.serverBacked);
      expect(c.notificationList[1].isRead, isTrue);
    });

    /// A 403 IS A REFUSAL AND MUST REACH THE MERCHANT, not only the log.
    ///
    /// `MerchantNotificationController` gates each notification TYPE on its own permission, so a
    /// staff member can legitimately be refused a row they can see. That refusal is a 403 — it
    /// arrives as [FailureReason.unauthorized], NOT through `apiRefused`, which only sees the
    /// HTTP-200-plus-`status: 0` shape. Left to the log it is the "empty success" this
    /// repository's own `denial_not_empty_success_test.dart` refuses, and that census is what
    /// caught this handler: the merchant would tap, watch the dot clear, and find it back on the
    /// next refresh with nothing said.
    test('a 403 rolls the card back and says so in the server\'s words', () async {
      final api = ApiStub()
        ..on(
          '/notification/mark-as-read',
          <String, Object?>{'message': 'Only a manager may clear order notifications.'},
          status: 403,
        );
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
      ]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.notificationList.first.isRead, isFalse);
      expect(c.unreadCount.value, 2);
      expect(c.readSupport, NotificationReadSupport.unknown,
          reason: 'a 403 says the caller may not, not that the endpoint is missing -- only a 404 '
              'latches deviceOnly');
    });

    /// The same rule on the store-wide writer, restoring exactly the rows that were unread.
    test('a 403 on mark-all restores exactly the rows that were unread', () async {
      final api = ApiStub()
        ..on('/notification/mark-all-as-read', <String, Object?>{'message': 'no'}, status: 403);
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: true),
        row(13, isRead: false),
      ]);

      await runWithApi(api, c.markAllAsRead);

      expect(
        c.notificationList.map((n) => n.isRead).toList(),
        <bool?>[false, true, false],
      );
      expect(c.unreadCount.value, 2);
    });

    /// A dropped connection is NOT an absence: the feature must not switch itself off for a
    /// merchant on a bad train.
    test('a transport failure leaves the support level alone', () async {
      final api = ApiStub()
        ..on('/notification/mark-as-read', <String, Object?>{'message': 'boom'}, status: 500);
      final c = controllerWith(<Map<String, Object?>>[row(11, isRead: false)]);

      await runWithApi(api, () => c.markAsRead(11));

      expect(c.readSupport, NotificationReadSupport.unknown);
      expect(c.notificationList.first.isRead, isTrue);
    });

    test('a row already read, and a row that is not on the page, write nothing', () async {
      final api = ApiStub();
      final c = controllerWith(<Map<String, Object?>>[row(11, isRead: true)]);

      await runWithApi(api, () async {
        await c.markAsRead(11);
        await c.markAsRead(99);
      });

      expect(api.calls, isEmpty,
          reason: 'a write with no subject proves nothing about the rows and would still move '
              'readSupport to serverBacked');
    });
  });

  group('marking everything read', () {
    /// ONE REQUEST, NOT ONE PER ROW — and the scope is the store, not the page.
    ///
    /// The list holds twenty. A merchant with sixty unread rows who "marked all read" against a
    /// client-side loop would have forty left, and the badge would say so immediately after the
    /// control claimed otherwise.
    test('is a single store-scoped request', () async {
      final api = ApiStub()
        ..on('/notification/mark-all-as-read', <String, Object?>{
          'status': 1,
          'data': <String, Object?>{'unread_count': 0},
        });
      final sent = _record(api);
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: false),
        row(13, isRead: true),
      ]);

      await runWithApi(api, c.markAllAsRead);

      expect(api.calls.where((x) => x.contains('mark-all-as-read')).length, 1);
      expect(api.sawRequestFor('/notification/mark-as-read'), isFalse,
          reason: 'mark-all must not be a loop over the single-row endpoint');

      final body = bodyOf(sent, '/notification/mark-all-as-read');
      expect(body, <String, dynamic>{'store_id': '7'});

      expect(c.notificationList.every((n) => n.isRead == true), isTrue);
      expect(c.unreadCount.value, 0);
    });

    /// The rollback restores EXACTLY the rows that were unread, and leaves the one that was
    /// already read alone — which a blanket `isRead = false` would not.
    test('a refusal restores exactly the rows that were unread', () async {
      final api = ApiStub()
        ..on('/notification/mark-all-as-read', <String, Object?>{
          'status': 0,
          'data': <String, Object?>{'message': 'refused'},
        });
      final c = controllerWith(<Map<String, Object?>>[
        row(11, isRead: false),
        row(12, isRead: true),
        row(13, isRead: false),
      ]);

      await runWithApi(api, c.markAllAsRead);

      expect(
        c.notificationList.map((n) => n.isRead).toList(),
        <bool?>[false, true, false],
      );
      expect(c.unreadCount.value, 2);
    });

    test('nothing unread means no request', () async {
      final api = ApiStub();
      final c = controllerWith(<Map<String, Object?>>[row(11, isRead: true)]);

      await runWithApi(api, c.markAllAsRead);

      expect(api.calls, isEmpty,
          reason: 'the inbox used to call this writer from initState on every open; with nothing '
              'unread that is a request that cannot change anything');
    });

    test('a 404 keeps the local change and latches deviceOnly', () async {
      final api = ApiStub()
        ..on('/notification/mark-all-as-read', <String, Object?>{'message': 'Not Found'},
            status: 404);
      final c = controllerWith(<Map<String, Object?>>[row(11, isRead: false)]);

      await runWithApi(api, c.markAllAsRead);

      expect(c.notificationList.first.isRead, isTrue);
      expect(c.unreadCount.value, 0);
      expect(c.readSupport, NotificationReadSupport.deviceOnly);
    });
  });

  group('the badge on the read path', () {
    /// THE AUTHORITATIVE FIGURE. `unread_count` is an additive key on the list response.
    test('a server unread_count becomes the badge, whatever the device remembers', () async {
      final api = ApiStub()
        ..on('/notification',
            page(rows: <Map<String, Object?>>[row(11, isRead: false)], unreadCount: 6));
      final c = NotificationController();
      // `lastSavedCount` is what the device heuristic subtracts, and in production it is loaded
      // from `Prefs` by `onInit`. These cases construct the controller directly -- `onInit`
      // registers with `StoreChangeService` and fetches -- so it is set here, which is also the
      // honest way to state the contrast: a remembered 40 is exactly the input that would make
      // the heuristic answer 0, and the server's figure wins anyway.
      c.lastSavedCount = 40;

      await runWithApi(api, () => c.getNotifications(showLoading: false));

      expect(c.unreadCount.value, 6);
      expect(c.serverUnreadCount, 6);
    });

    /// THE SEAM, AND THE HALF THAT MATTERS MOST. A server that has not been widened sends no
    /// `unread_count`, and the device heuristic must keep answering — reading the absence as `0`
    /// would clear the merchant's badge on the first refresh everywhere.
    test('an absent unread_count leaves the device heuristic in charge', () async {
      final api = ApiStub()
        ..on(
            '/notification',
            page(rows: <Map<String, Object?>>[
              row(11, isRead: false),
              row(12, isRead: false),
              row(13, isRead: false),
            ]));
      final c = NotificationController();
      c.lastSavedCount = 1;

      await runWithApi(api, () => c.getNotifications(showLoading: false));

      expect(c.serverUnreadCount, isNull);
      expect(c.unreadCount.value, 2,
          reason: 'three rows against a remembered count of one is the pre-existing heuristic: '
              'two have appeared since this device last looked. It must survive untouched, '
              'because it is the answer for every server without the additive key.');
    });
  });
}

/// A request this test recorded, body included.
///
/// `ApiStub.calls` records method and URL but not the BODY, and the body is half of what these
/// cases are asserting — the keys `NotificationReadState` spells. This wraps the stub's own rules
/// with a recording rule in front of them rather than changing the shared harness, because the
/// harness is used by a hundred other files.
class _Sent {
  _Sent(this.path, this.body);

  final String path;
  final String body;
}

List<_Sent> _record(ApiStub api) {
  final sent = <_Sent>[];
  api.onRequest = (path, body) => sent.add(_Sent(path, body));

  return sent;
}

import 'package:store_go_app/network/result.dart';

/// `P02-K12` — THE MERCHANT'S NOTIFICATION READ STATE, AND WHOSE FACT IT IS.
/// =================================================================================================
///
/// WHY THIS FILE EXISTS. `store_notifications.is_read` is a COLUMN on the server. The merchant web
/// panel reads it and writes it — `MerchantNotificationController` has a `marked()` writer and its
/// bell counts real unread rows — and `Api\DashboardController::noti()` serialises whole
/// `StoreNotification` models through `paginate(20)`, so the column is already on this client's
/// wire and `NotificationData.isRead` already parses it.
///
/// **What this app could not do was write it back, and the consequence was not cosmetic.**
/// `NotificationController.markAsRead` and `markAllAsRead` mutated the in-memory list and nothing
/// else: no request was made, so the next `getNotifications()` — a pull-to-refresh, a store switch,
/// the next cold start — re-read `is_read: false` from the server and every notification the
/// merchant had just read was unread again. A second device never saw the first device's reading at
/// all, and reading a notification in the app left the web panel's bell untouched in both
/// directions. The app had grown a whole parallel `tappedNotificationIds` set, persisted in
/// `Prefs`, to give the CARD a believable appearance.
///
/// **And the screen said so out loud.** The app-bar control's translation KEY is
/// `mark_all_tapped` — the device-local concept — but the string under it is `Mark All Read` and
/// `تحديد الكل كمقروء`. So the merchant was told the words "Mark All Read" by a control that marked
/// nothing read anywhere but in one device's `Prefs`. The key name reads as deliberate caution;
/// the rendered copy is what the merchant sees, and it was a claim the app could not keep.
///
/// The inbox ALSO called that writer automatically on open, one line above a comment that says
/// *"do not mark everything read automatically"*, which destroyed the only fact the screen exists
/// to carry — which of these have I not seen — before the merchant could read it.
///
/// The unread COUNT had the same shape one level up: `_calculateUnreadCount` subtracts a
/// device-local `last_notification_count` from the server's TOTAL row count, so it answers "how
/// many rows have appeared since this device last looked" — a different question from "how many are
/// unread", and permanently a different number from the web bell's.
///
/// -------------------------------------------------------------------------------------------------
///  THE SEAM, AND WHY IT IS AN ENUM RATHER THAN A `try`
/// -------------------------------------------------------------------------------------------------
///
/// The two write endpoints this file spells do not exist on the server yet. They are a public API
/// addition, so the client is built against them and **degrades to exactly today's behaviour when
/// they are absent**: the first `notFound` answer moves [NotificationReadSupport] to
/// [NotificationReadSupport.deviceOnly] for the rest of the session, after which no further request
/// is made and the optimistic local update is kept rather than rolled back — which is what the app
/// does today and is strictly better than a merchant watching a tap undo itself.
///
/// A refusal is NOT an absence and the two must not collapse. An endpoint that exists and says no —
/// a staff member without the permission that type of notification requires, a notification from
/// another store — is a [NotificationReadSupport.serverBacked] answer whose optimistic update is
/// **rolled back**, because a card left looking read against a server that refused to record it is
/// the lie this file exists to remove.
///
/// -------------------------------------------------------------------------------------------------
///  NULL IS AN ABSENCE, NOT A ZERO
/// -------------------------------------------------------------------------------------------------
///
/// [unreadCountIn] answers `null` when a response carries no `unread_count`, and every caller keeps
/// its existing count in that case. Reading an absent key as `0` would clear the merchant's badge
/// on the first refresh against a server that has not been widened — the shape `CLAUDE.md` records
/// as *a withheld figure rendered as `0`*, which is a dishonesty this app has already paid for once
/// on the dashboard.
class NotificationReadState {
  const NotificationReadState._();

  /// The body of a single-notification mark.
  ///
  /// SPELLED ONCE, here, for the reason `CodCollectionRequest` records: the endpoint is new, so a
  /// key rename is one edit in a model with a test rather than a hunt through a repository and a
  /// controller.
  ///
  /// `store_id` IS SENT, unlike the COD and shipment writers which deliberately send none. The
  /// difference is real: those two derive the store from the ORDER row after a policy has
  /// authorised the caller, whereas a notification is addressed to a STORE and this app can hold a
  /// merchant with several. The server must still scope the row by the authenticated caller's
  /// ownership of that store and must not trust this value as a tenant check on its own —
  /// `CLAUDE.md` records four defects from predicates built out of caller-supplied input — so it is
  /// a selector, not a credential.
  static Map<String, dynamic> markOneBody({
    required String storeId,
    required int notificationId,
  }) {
    return <String, dynamic>{
      'store_id': storeId,
      'notification_id': notificationId,
    };
  }

  /// The body of a mark-all. One key, and it is the same selector as above.
  static Map<String, dynamic> markAllBody({required String storeId}) {
    return <String, dynamic>{
      'store_id': storeId,
    };
  }

  /// The authoritative unread count a response reports, or `null` when it reports none.
  ///
  /// Read from the TOP LEVEL first and then from `data`, because the two surfaces that can carry it
  /// put it in different places: `GET /notification` answers `{status, data: <paginator>, count}`,
  /// so a count added there sits beside `count` at the top level, while the two write endpoints
  /// answer the `ApiResponser` envelope whose payload is nested under `data`.
  ///
  /// `unread` — the WEB PANEL'S OWN SPELLING — is read after both, and is not a guess at a shape
  /// nobody sends. `MerchantNotificationController::marked` is the reviewed, tenant-confined
  /// writer that the requested API addition asks the server to REUSE rather than reimplement, and
  /// it answers `{'unread': N}` with no envelope and no suffix. A thin wrapper that forwards that
  /// method's return value is both the likeliest implementation and the one least able to go wrong,
  /// so accepting its spelling costs one list entry and removes the failure mode where the endpoint
  /// lands, records the write correctly, and the badge still comes from the device heuristic
  /// because the figure arrived under the other name. `unread_count` is requested and read first,
  /// so a server sending both cannot make the badge depend on which key is found.
  ///
  /// A negative figure is rejected rather than clamped: it means the server and this reader
  /// disagree about what the key is, and keeping the previous count is more honest than displaying
  /// a number derived from a misunderstanding.
  static int? unreadCountIn(dynamic body) {
    for (final path in const <List<String>>[
      <String>['unread_count'],
      <String>['data', 'unread_count'],
      <String>['unread'],
      <String>['data', 'unread'],
    ]) {
      final value = apiValueAt(body, path);

      final parsed = value is num
          ? value.toInt()
          : (value is String ? int.tryParse(value.trim()) : null);

      if (parsed != null && parsed >= 0) return parsed;
    }

    return null;
  }

  /// What a failed write means for this session's support level.
  ///
  /// ONLY A ROUTING 404 MEANS ABSENT. Laravel matches a route before it runs any middleware, so an
  /// unrouted path answers 404 ahead of `custom.auth` — which is why the status code looked like
  /// the whole answer. A timeout, a dropped connection, a 403 and a 429 are all things a present
  /// endpoint does, and treating any of them as an absence would silently turn the feature off for
  /// a merchant on a bad train.
  ///
  /// **AND SO IS A 404 FROM THE HANDLER, WHICH IS THE CORRECTION.** The implemented endpoint
  /// answers 404 for an absent or unreadable row — correct HTTP, and what the contract asks for —
  /// so `reason` alone made **one stale notification id degrade the whole session**: a merchant
  /// tapping a row that had already been deleted server-side turned off server-backed read state
  /// for every other notification until they restarted the app, with nothing said. That is the
  /// opposite of this file's own rule, *"a refusal is NOT an absence and the two must not
  /// collapse"*, and it was this file breaking it.
  ///
  /// [carriedApiEnvelope] is the discriminator and it comes off the `Failure` the network layer
  /// built, which is the only place the body was ever visible. A handler answer carries the
  /// `ApiResponser` envelope; the router's does not. See [apiEnvelopePresent] for why the envelope
  /// is whitelisted rather than the routing shapes being listed.
  ///
  /// A body-bearing 404 therefore behaves exactly as a 403 does: the support level is left where it
  /// was, and the caller rolls its optimistic update back and shows the server's own sentence.
  static NotificationReadSupport supportAfterFailure(
    NotificationReadSupport current,
    FailureReason reason, {
    required bool carriedApiEnvelope,
  }) {
    if (reason == FailureReason.notFound && !carriedApiEnvelope) {
      return NotificationReadSupport.deviceOnly;
    }

    return current;
  }
}

/// Whether the server behind this session records notification read state.
enum NotificationReadSupport {
  /// Nothing has been written yet, so nothing is known. A write is attempted.
  unknown,

  /// A write has succeeded, so the server owns the fact. A later refusal is a refusal.
  serverBacked,

  /// The endpoint answered 404, so this build is talking to a server that does not have it.
  /// Read state stays on the device, exactly as it did before this slice, and no further request is
  /// made this session.
  deviceOnly,
}

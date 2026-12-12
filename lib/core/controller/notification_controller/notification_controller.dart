import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:store_go_app/config/repository/notification_repository.dart';
import 'package:store_go_app/core/model/notification_model.dart';
import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/core/controller/home_controller/cahe.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import 'package:store_go_app/utils/app_log.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';

class NotificationController extends GetxController
    with WidgetsBindingObserver
    implements StoreAware {

  static const String _cacheNotificationKey = 'home_notification_list_data';

  RxList<NotificationData> notificationList = <NotificationData>[].obs;
  RxBool isLoading = false.obs;

  /// P2-07-14. Empty while a request is FAILING is not the same as empty because there is
  /// nothing. `onFailure` only wrote to the log, so a merchant whose network dropped saw the
  /// "no notifications" state and concluded they had none.
  RxString errorMessage = ''.obs;
  RxInt unreadCount = 0.obs;
  NotificationModelData? notificationData;
  int? lastSavedCount;

  /// P02-K12. The two mark-as-read writers.
  ///
  /// A field rather than a `Get.find`, so a test can substitute one without a
  /// container: this controller is constructed directly by several widget
  /// tests.
  NotificationRepository notificationRepository = NotificationRepository();

  /// P02-K12. Whether the server behind this session records read state.
  ///
  /// Starts [NotificationReadSupport.unknown] and is settled by the first
  /// write. It is NOT persisted: a merchant's app can be pointed at a server
  /// that gains the endpoint between launches, and a cached "absent" would
  /// keep the feature off for ever after one 404.
  NotificationReadSupport readSupport = NotificationReadSupport.unknown;

  /// P02-K12. Set while a read-state write is in flight, so the mark-all
  /// control can show it and a second tap cannot race the first.
  RxBool isMarkingRead = false.obs;

  /// P02-K12. The server's own unread figure when it reports one.
  ///
  /// NULL MEANS THE SERVER DID NOT SAY, not zero. While it is null the device
  /// heuristic in [_calculateUnreadCount] keeps running exactly as it did
  /// before this slice; once a figure arrives it is authoritative, because it
  /// counts `is_read = false` rows across the whole table rather than the
  /// twenty this page happens to hold.
  int? serverUnreadCount;


  final RxSet<int> tappedNotificationIds = <int>{}.obs;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _loadLastSavedCount();
    _loadTappedIds();
    _loadCachedNotifications();
    StoreChangeService.instance.register(() => this);
    getNotifications();
  }

  void _loadCachedNotifications() {
    final cached =
    CacheService.get<Map<String, dynamic>>(_cacheNotificationKey);
    if (cached == null) return;
    try {
      NotificationModel model = NotificationModel.fromJson(cached);
      notificationData = model.data;
      notificationList.value = notificationData?.data ?? [];

      _applyUnreadCount(
        total: model.count ?? 0,
        authoritative: NotificationReadState.unreadCountIn(cached),
      );

      notificationList.refresh();
    } catch (_) {
      notificationData = null;
    }
  }

  @override
  void resetForStoreChange() {
    notificationList.clear();
    notificationList.refresh();
    notificationData = null;
    unreadCount.value = 0;

    CacheService.clear(_cacheNotificationKey);

    getNotifications();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  Future<void> getNotifications({bool showLoading = true}) async {
    if (showLoading && notificationList.isEmpty) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    try {
      final response = await NetworkHttps.getRequest(API.notificationUrl);

      response.fold(
        onSuccess: (data) {
          NotificationModel model = NotificationModel.fromJson(data);
          notificationData = model.data;
          notificationList.value = notificationData?.data ?? [];
          
          // حساب الإشعارات غير المقروءة بناءً على المنطق الجديد
          _applyUnreadCount(
            total: model.count ?? 0,
            authoritative: NotificationReadState.unreadCountIn(data),
          );
          
          notificationList.refresh();
          update();

          // نخزن آخر رد ناجح محلياً عشان يستخدم كبيانات فورية
          // بالمرة الجاية اللي المستخدم يفتح فيها التطبيق/الشاشة.
          CacheService.save(_cacheNotificationKey, data);
        },
        onFailure: (reason, message, errors) {
          AppLog.d('❌ فشل جلب الإشعارات: $message');
          // Only surface the failure when there is nothing cached to show: a refresh that
          // fails behind a populated list should not replace it with an error screen.
          if (notificationList.isEmpty) {
            errorMessage.value = message;
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ استثناء في جلب الإشعارات: $e');
      if (notificationList.isEmpty) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }

  int? notificationModelCount;

  /// P02-K12 — the unread badge, from the SERVER when the server says, and from the device
  /// heuristic when it does not.
  ///
  /// THE TWO ANSWER DIFFERENT QUESTIONS AND ONLY ONE OF THEM IS "UNREAD". `_calculateUnreadCount`
  /// subtracts a device-local `last_notification_count` from the TOTAL number of rows the caller
  /// may see, so it reports *how many rows have appeared since this device last looked* — which is
  /// not the quantity the web panel's bell shows, cannot agree with a second device, and resets to
  /// zero whenever the total falls. It is kept, unchanged, as the answer for a server that has not
  /// been widened yet.
  ///
  /// `authoritative` IS `unread_count`, an additive key on the list response, and `null` means the
  /// response did not carry it. Treating absence as `0` would clear a merchant's badge on the first
  /// refresh against every server that has not been widened — the dishonesty this app already
  /// removed from the dashboard once, where a withheld figure was being drawn as `0`.
  void _applyUnreadCount({required int total, required int? authoritative}) {
    notificationModelCount = total;
    serverUnreadCount = authoritative;

    if (authoritative != null) {
      unreadCount.value = authoritative;
      AppLog.d('🔔 عدد غير المقروء من السيرفر: $authoritative');
      return;
    }

    _calculateUnreadCount(total);
  }

  /// 🧮 حساب عدد الإشعارات غير المقروءة
  void _calculateUnreadCount(int currentCount) {
    notificationModelCount = currentCount;
    int lastCount = lastSavedCount ?? 0;
    int difference = currentCount - lastCount;
    unreadCount.value = difference > 0 ? difference : 0;
    
    // إذا كان العدد الحالي أصغر من المحفوظ، نحدث المحفوظ
    if (currentCount < lastCount) {
      lastSavedCount = currentCount;
      _saveLastSavedCount(currentCount);
      unreadCount.value = 0;
    }
    
    AppLog.d('🔔 عدد الإشعارات غير المقروءة: ${unreadCount.value}');
    AppLog.d('🔔 العدد الحالي من السيرفر: $currentCount');
    AppLog.d('🔔 آخر عدد محفوظ عند القراءة: $lastSavedCount');
  }

  /// 💾 حفظ آخر عدد محفوظ محلياً
  void _saveLastSavedCount(int count) {
    Prefs.setInt('last_notification_count', count);
  }

  /// 📥 تحميل آخر عدد محفوظ
  void _loadLastSavedCount() {
    lastSavedCount = Prefs.getInt('last_notification_count');
    AppLog.d('🔔 تم تحميل آخر عدد محفوظ: $lastSavedCount');
  }

  // ══════════════════════════════════════════
  // 👆 Tapped Notifications (Local Tracking)
  // ══════════════════════════════════════════

  static const String _tappedIdsKey = 'tapped_notification_ids';

  /// 📥 تحميل معرّفات الإشعارات المضغوطة من التخزين المحلي
  void _loadTappedIds() {
    final raw = Prefs.getString(_tappedIdsKey);
    if (raw.isNotEmpty) {
      final ids = raw.split(',').map((e) => int.tryParse(e.trim())).whereType<int>();
      tappedNotificationIds.addAll(ids);
    }
    AppLog.d('👆 تم تحميل الإشعارات المضغوطة: ${tappedNotificationIds.length}');
  }

  /// 💾 حفظ معرّفات الإشعارات المضغوطة
  void _saveTappedIds() {
    final raw = tappedNotificationIds.join(',');
    Prefs.setString(_tappedIdsKey, raw);
  }

  /// 👆 تسجيل أن المستخدم ضغط على هذا الإشعار
  void markNotificationTapped(int notificationId) {
    if (!tappedNotificationIds.contains(notificationId)) {
      tappedNotificationIds.add(notificationId);
      _saveTappedIds();
      AppLog.d('👆 تم تسجيل الضغط على الإشعار: $notificationId');
    }
  }

  /// P02-K12 — IS THIS NOTIFICATION READ? Asked of the LIST, so an `Obx` that calls this repaints
  /// when read state changes.
  ///
  /// THIS EXISTS BECAUSE A CORRECT MODEL CHANGE DID NOT REACH THE SCREEN, measured rather than
  /// predicted. `_buildNotificationCard` computed its read flag from the `NotificationData` it was
  /// handed, OUTSIDE the `Obx` it then returns — so after `markAsRead` the list held
  /// `[true, true, null]` and the card still drew its unread dot. It had never shown while the dot
  /// was drawn from `isNotificationTapped`, because that reads `tappedNotificationIds`, an `RxSet`,
  /// from inside the same `Obx`; moving the dot onto the authoritative fact exposed it.
  ///
  /// `length` AND `[]` ARE BOTH GOING THROUGH THE Rx VALUE GETTER on purpose. An `Iterable` walk
  /// over an `RxList` is not guaranteed to report a read, and a dependency that is not registered
  /// fails exactly the way this did: silently, with correct data behind a stale frame.
  bool isNotificationRead(int? id) {
    if (id == null) return false;

    for (int i = 0; i < notificationList.length; i++) {
      final row = notificationList[i];
      if (row.id == id) return row.isRead == true;
    }

    return false;
  }

  /// ✅ هل تم الضغط على هذا الإشعار مسبقاً؟
  bool isNotificationTapped(int notificationId) {
    return tappedNotificationIds.contains(notificationId);
  }

  /// ✅ تحديد جميع الإشعارات كمضغوطة (محلياً للمظهر البصري فقط)
  void markAllAsTapped() {
    for (var notification in notificationList) {
      if (notification.id != null) {
        tappedNotificationIds.add(notification.id!);
      }
    }
    _saveTappedIds();
    AppLog.d('✅ تم تحديد جميع الإشعارات كمضغوطة بصرياً');
  }

  /// ✅ تحديد إشعار كمقروء — P02-K12: OPTIMISTICALLY, THEN ON THE SERVER.
  ///
  /// WHAT THIS USED TO DO AND WHY IT WAS A DEFECT RATHER THAN A LIMITATION. It set
  /// `isRead = true` in the list, decremented the badge, and made no request. `is_read` is a
  /// column the server owns and the web panel writes, so the next `getNotifications()` — a
  /// pull-to-refresh, a store switch, the next cold start — read `false` back and every
  /// notification the merchant had read became unread again. Nothing in the suite could see it:
  /// the mutation is correct, the state is correct, and the fact is simply never sent.
  ///
  /// THE ORDER IS OPTIMISTIC-FIRST ON PURPOSE. The merchant is tapping a card and navigating away
  /// from it in the same gesture (`notification_screen.dart` pushes the order detail from this same
  /// `onTap`), so waiting for a round trip before changing the card would show them a card that
  /// looks unread as it slides off the screen. The write is then reconciled: a refusal rolls the
  /// card back, which is the half that makes the optimism honest.
  ///
  /// A `notFound` ANSWER IS NOT A REFUSAL. It means this build is pointed at a server without the
  /// endpoint, so the optimistic update STAYS — identical to the behaviour before this slice —
  /// [readSupport] latches to [NotificationReadSupport.deviceOnly] and nothing is attempted again
  /// this session. Every other failure keeps the update too, because a tap lost to a dropped
  /// connection is not evidence that the server said no; only an explicit refusal rolls back.
  Future<void> markAsRead(int notificationId) async {
    final int index = notificationList.indexWhere((n) => n.id == notificationId);
    if (index == -1) return;

    final bool wasRead = notificationList[index].isRead == true;
    if (wasRead) return;

    final int previousUnread = unreadCount.value;

    notificationList[index].isRead = true;
    notificationList.refresh();
    if (unreadCount.value > 0) unreadCount.value--;

    if (readSupport == NotificationReadSupport.deviceOnly) return;

    try {
      final result = await notificationRepository.markAsRead(notificationId);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            _rollBackRead(index: index, previousUnread: previousUnread);
            readSupport = NotificationReadSupport.serverBacked;
            AppLog.d('⛔ السيرفر رفض تحديد الإشعار كمقروء: ${apiMessage(data)}');
            return;
          }

          readSupport = NotificationReadSupport.serverBacked;
          _adoptServerUnreadCount(data);
        },
        onFailure: (reason, message, errors) {
          // The envelope flag is not a `fold` parameter -- `fold` hands the closure three values
          // and widening its signature would touch every failure path in the app -- so it is read
          // off the `Failure` itself, which is where the network layer put it.
          final bool handlerAnswered =
              result is Failure && (result as Failure).carriedApiEnvelope;

          readSupport = NotificationReadState.supportAfterFailure(
            readSupport,
            reason,
            carriedApiEnvelope: handlerAnswered,
          );
          _reportReadWriteFailure(reason, message, handlerAnswered, () {
            _rollBackRead(index: index, previousUnread: previousUnread);
          });
        },
      );
    } catch (e) {
      AppLog.d('❌ استثناء في تحديد الإشعار كمقروء: $e');
    }
  }

  /// Puts one card back the way it was, after a server refusal.
  void _rollBackRead({required int index, required int previousUnread}) {
    if (index < 0 || index >= notificationList.length) return;

    notificationList[index].isRead = false;
    notificationList.refresh();
    unreadCount.value = previousUnread;
  }

  /// ✅ تحديد جميع الإشعارات كمقروءة — P02-K12: on the server, for every row, not just this page.
  ///
  /// THE SCOPE IS THE WHOLE STORE AND THAT IS WHY IT CANNOT BE A LOOP OVER [notificationList].
  /// The list holds one page of twenty. A merchant with sixty unread rows who "marked all read"
  /// against a client-side loop would have forty left, and the badge — once the server reports a
  /// real `unread_count` — would say so immediately after the control claimed otherwise. One
  /// request, scoped server-side to the rows this caller may read.
  ///
  /// THE OPTIMISTIC UPDATE IS REVERSIBLE HERE TOO: the ids that were unread are remembered, so a
  /// refusal restores exactly those and no others.
  Future<void> markAllAsRead() async {
    if (isMarkingRead.value) return;

    final List<int> wereUnread = <int>[
      for (int i = 0; i < notificationList.length; i++)
        if (notificationList[i].isRead != true) i,
    ];

    /* NOTHING UNREAD IS NOTHING TO WRITE. Without this the inbox posted on every open, because
       the screen used to call this writer from `initState` -- and it would still post whenever a
       merchant tapped the control twice. A write with no subject is not harmless either: it would
       move `readSupport` to `serverBacked` off a request that proved nothing about the rows. */
    if (wereUnread.isEmpty) return;

    final int previousUnread = unreadCount.value;
    final int currentTotal =
        notificationModelCount ?? notificationData?.total ?? notificationList.length;

    for (final i in wereUnread) {
      notificationList[i].isRead = true;
    }
    notificationList.refresh();

    // The device heuristic's bookkeeping, kept because it is what answers while
    // `serverUnreadCount` is null. Harmless once the server reports a figure: the next
    // `_applyUnreadCount` overwrites the badge from the server's own number.
    lastSavedCount = currentTotal;
    _saveLastSavedCount(currentTotal);
    unreadCount.value = 0;

    if (readSupport == NotificationReadSupport.deviceOnly) return;

    isMarkingRead.value = true;

    try {
      final result = await notificationRepository.markAllAsRead();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            for (final i in wereUnread) {
              if (i < notificationList.length) notificationList[i].isRead = false;
            }
            notificationList.refresh();
            unreadCount.value = previousUnread;
            readSupport = NotificationReadSupport.serverBacked;
            AppLog.d('⛔ السيرفر رفض تحديد الكل كمقروء: ${apiMessage(data)}');
            return;
          }

          readSupport = NotificationReadSupport.serverBacked;
          _adoptServerUnreadCount(data);
        },
        onFailure: (reason, message, errors) {
          // The envelope flag is not a `fold` parameter -- `fold` hands the closure three values
          // and widening its signature would touch every failure path in the app -- so it is read
          // off the `Failure` itself, which is where the network layer put it.
          final bool handlerAnswered =
              result is Failure && (result as Failure).carriedApiEnvelope;

          readSupport = NotificationReadState.supportAfterFailure(
            readSupport,
            reason,
            carriedApiEnvelope: handlerAnswered,
          );
          _reportReadWriteFailure(reason, message, handlerAnswered, () {
            for (final i in wereUnread) {
              if (i < notificationList.length) notificationList[i].isRead = false;
            }
            notificationList.refresh();
            unreadCount.value = previousUnread;
          });
        },
      );
    } catch (e) {
      AppLog.d('❌ استثناء في تحديد جميع الإشعارات كمقروءة: $e');
    }

    isMarkingRead.value = false;
  }

  /// P02-K12 — WHAT A FAILED READ-STATE WRITE DOES, and the three cases are genuinely different.
  ///
  /// THE PERMISSION CASE IS THE ONE THAT MUST BE VISIBLE. `MerchantNotificationController` gates
  /// each notification TYPE on its own permission, and the API's refusal for a caller who may not
  /// touch a row is a **403**, which arrives here as [FailureReason.unauthorized] rather than
  /// through `apiRefused`. Left to the log, a staff member would tap, watch the dot clear, and
  /// find it back on the next refresh with nothing said — which is the "empty success" shape
  /// `denial_not_empty_success_test.dart` exists to refuse, and it caught this handler.
  /// `failureMessage` keeps the server's own words for that case, which is the only honest thing
  /// to say about somebody else's rule.
  ///
  /// A 404 IS NOT A REFUSAL and stays silent: the endpoint is simply not on this server, the local
  /// change is kept, and telling the merchant their tap failed would be false.
  ///
  /// NOR IS A DROPPED CONNECTION. The optimistic update stands and the next fetch reconciles it,
  /// so a toast on every flaky request would be noise about something that usually corrects
  /// itself. The log keeps it diagnosable.
  /// A FAILED write, reconciled.
  ///
  /// Two outcomes and the discriminator is whether a HANDLER answered, not the status code:
  ///
  ///   * `unauthorized` (401/403) — the server said no. Roll back and show its own sentence.
  ///   * a 404 **carrying the API envelope** — the row is gone or unreadable. The handler answered,
  ///     so this is a refusal and not an absence: roll back and show its sentence too. Leaving the
  ///     card looking read against a server that did not record it is the lie this whole slice
  ///     exists to remove, and a card that silently bounced back with no word reads as a bug.
  ///   * everything else — a routing 404, a timeout, a dropped connection. The optimistic update
  ///     STAYS, because a tap lost to a bad connection is not evidence that the server said no.
  ///
  /// THE RULE IS DELIBERATELY NOT WIDENED TO "any envelope is a refusal". A 422 or a 429 carrying
  /// one would then roll back as well, which nothing asked for and which this slice has no
  /// measurement of; Laravel's own throttle answer is `{"message":"Too Many Attempts."}` and
  /// carries no envelope anyway, so the widening would buy nothing and move behaviour unmeasured.
  ///
  /// `failureMessage()` IS ASKED ONLY FOR THE `unauthorized` CASE, and that is not an oversight:
  /// it returns the server's text for that reason alone and the caller's fallback for every other,
  /// so passing a `notFound` through it would print `action_not_permitted` over a perfectly good
  /// "Notification not found." The network layer already replaces a blank body with
  /// `resource_not_found`, so `message` is never empty here.
  void _reportReadWriteFailure(
    FailureReason reason,
    String message,
    bool handlerAnswered,
    void Function() rollBack,
  ) {
    AppLog.d('❌ فشل كتابة حالة القراءة: $message');

    final bool rowIsGone = reason == FailureReason.notFound && handlerAnswered;

    if (reason != FailureReason.unauthorized && !rowIsGone) return;

    rollBack();
    commonToast(
      rowIsGone ? message : failureMessage(reason, message, 'action_not_permitted'.tr),
      type: AppSnackBarType.error,
    );
  }

  /// Takes the server's `unread_count` when the response carries one, and leaves the badge alone
  /// when it does not — the same absence rule [_applyUnreadCount] applies on the read path.
  void _adoptServerUnreadCount(dynamic body) {
    final reported = NotificationReadState.unreadCountIn(body);
    if (reported == null) return;

    serverUnreadCount = reported;
    unreadCount.value = reported;
  }

  /// 🔄 تحديث العداد عند وصول إشعار جديد (من FCM)
  void incrementUnreadCount() {
    unreadCount.value++;
    AppLog.d('🔔 تم زيادة عدد الإشعارات غير المقروءة: ${unreadCount.value}');
  }

  /// 🧹 مسح بيانات الإشعارات عند تسجيل الخروج
  void clearNotificationData() {
    notificationList.clear();
    unreadCount.value = 0;
    lastSavedCount = null;
    tappedNotificationIds.clear();
    Prefs.setInt('last_notification_count', 0);
    Prefs.setString(_tappedIdsKey, '');
    AppLog.d('🧹 تم مسح بيانات الإشعارات');
  }
}

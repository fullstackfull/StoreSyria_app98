import 'package:get/get.dart';
import 'package:store_go_app/config/repository/membership_tier_repository.dart';
import 'package:store_go_app/core/model/membership_tier_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-005` / `GAP-191` — MEMBERSHIP TIERS ON THE PHONE: which segments exist, and what each one
/// shows a shopper.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and both of these doors deliberately never pass it, because this app force-clears its session on a
/// 401 and a driver's token touching a segment door would log a merchant out of everything. So the
/// transport succeeds while the operation does not, and `apiRefused(data)` is the first question
/// every closure below asks.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant that their store has no segments
/// when the request failed is a lie they would act on — by creating a duplicate of one they already
/// have. So [errorMessage] is kept separately from an empty list and the screen renders it first.
class MembershipTierController extends GetxController {
  MembershipTierController({MembershipTierRepository? repository})
      : _repository = repository ?? MembershipTierRepository();

  final MembershipTierRepository _repository;

  final Rx<MembershipSegmentPage> page = MembershipSegmentPage.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// The segment a detail read is in flight for, or 0. Per segment rather than one screen-wide flag
  /// so a merchant opening one tier can still read the list behind it.
  final RxInt openingId = 0.obs;

  bool get hasAnything => page.value.segments.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load({int pageNumber = 1}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    try {
      final response = await _repository.segments(page: pageNumber);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `Manage Customer` withheld, in which case the
            // server's own sentence is the honest thing to print. It is the same vocabulary the web
            // screen prints, so a merchant who tries the phone and then the browser is told the same
            // thing rather than nearly.
            if (!hasAnything) {
              errorMessage.value = apiMessage(
                data,
                fallback: 'membership_tiers_failed'.tr,
              );
            }
            return;
          }

          page.value = MembershipSegmentPage.fromJson(data);
        },
        onFailure: (reason, message, errors) {
          AppLog.d('membership segments fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'membership_tiers_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('membership segments fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }

  /// ONE SEGMENT'S TIER, INCLUDING THE BENEFIT PARAGRAPH THE LIST DOES NOT CARRY.
  ///
  /// Returns null when the read was refused or failed, with [detailError] holding the server's own
  /// sentence — rather than throwing, because a screen that cannot open one tier must still be able
  /// to show the list it came from.
  Future<MembershipSegment?> tier(int segmentId) async {
    if (segmentId <= 0) {
      detailError.value = 'membership_tier_failed'.tr;
      return null;
    }

    openingId.value = segmentId;
    detailError.value = '';

    MembershipSegment? segment;

    try {
      final response = await _repository.tier(segmentId);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            detailError.value =
                apiMessage(data, fallback: 'membership_tier_failed'.tr);
            return;
          }

          segment = MembershipTierDetail.fromJson(data).segment;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('membership tier fetch failed: $message');

          detailError.value = failureMessage(
            reason,
            message,
            'membership_tier_failed'.tr,
          );
        },
      );
    } catch (e) {
      AppLog.d('membership tier fetch threw: $e');

      detailError.value = 'connection_failed'.tr;
    }

    openingId.value = 0;

    return segment;
  }

  /// WRITE ONE SEGMENT'S TIER, AND REPORT WHICH WAY THE LABEL WENT.
  ///
  /// [changes] IS SENT AS GIVEN. The server reads an absent key as "leave this column alone", so this
  /// method must not fill in the fields the sheet did not touch — filling them in is precisely the
  /// defect that kept this door closed, and it would reach a shopper as a tier label disappearing
  /// from a storefront. The sheet therefore builds the map from the controls a merchant actually
  /// changed, and nothing downstream widens it.
  ///
  /// Returns null when the write was refused or failed, with [saveError] holding the server's own
  /// sentence — a refused save must leave the sheet open with the merchant's input still in it, not
  /// throw a screen away.
  Future<MembershipTierWriteResult?> saveTier(
    int segmentId,
    Map<String, dynamic> changes,
  ) async {
    if (segmentId <= 0) {
      saveError.value = 'membership_tier_save_failed'.tr;
      return null;
    }

    /* A WRITE WITH NOTHING IN IT IS NOT SENT. It would be accepted — every field would merge to its
       stored value — but it spends a round trip to tell a merchant their unchanged tier is
       unchanged, and it would make the success sentence appear for a sheet nobody edited. */
    if (changes.isEmpty) {
      return null;
    }

    savingId.value = segmentId;
    saveError.value = '';

    MembershipTierWriteResult? written;

    try {
      final response = await _repository.updateTier(segmentId, changes);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0`: `Manage Customer` withheld, a foreign segment id, a bad
            // type, or the published-with-no-name invariant. Each arrives as the server's own
            // sentence, which is the same vocabulary the web screen prints.
            saveError.value =
                apiMessage(data, fallback: 'membership_tier_save_failed'.tr);
            return;
          }

          written = MembershipTierWriteResult.fromJson(data);
        },
        onFailure: (reason, message, errors) {
          AppLog.d('membership tier write failed: $message');

          saveError.value = failureMessage(
            reason,
            message,
            'membership_tier_save_failed'.tr,
          );
        },
      );
    } catch (e) {
      AppLog.d('membership tier write threw: $e');

      saveError.value = 'connection_failed'.tr;
    }

    savingId.value = 0;

    if (written != null) {
      /* THE LIST BEHIND THE SHEET HOLDS A TIER SUMMARY PER ROW, so a successful write that did not
         refresh it would leave the merchant looking at the old label the moment the sheet closed —
         the "it saved but nothing changed" report. Patched in place from the response rather than
         re-fetched: the server has just told us the new state, and a second round trip could also
         fail and make a successful write look broken. */
      page.value = page.value.withTier(written!.segmentId, written!.tier);
    }

    return written;
  }

  /// `MKT-004` — CREATE A SEGMENT (the web UPSERT), then re-read the list from the server.
  ///
  /// [body] IS SENT AS GIVEN, like [saveTier]'s changes: the sheet builds `name`, `kind: 'static'`
  /// and the optional tier fields, and nothing downstream widens it. Returns true when the segment
  /// was saved — the list is then RELOADED rather than patched in place, because a create can change
  /// the page order (the list is ordered by name) and the server is the authority on what the store
  /// now holds; a refusal leaves [createError] holding the server's own sentence and the sheet open.
  Future<bool> createSegment(Map<String, dynamic> body) async {
    isCreating.value = true;
    createError.value = '';

    bool ok = false;

    try {
      final response = await _repository.create(body);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0`: `Manage Customer` withheld, a name too long, a published
            // tier with no public name, or a dynamic kind with no rule. The server's own sentence,
            // the same vocabulary the web create form prints.
            createError.value =
                apiMessage(data, fallback: 'membership_segment_create_failed'.tr);
            return;
          }

          ok = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('segment create failed: $message');

          createError.value = failureMessage(
            reason,
            message,
            'membership_segment_create_failed'.tr,
          );
        },
      );
    } catch (e) {
      AppLog.d('segment create threw: $e');

      createError.value = 'connection_failed'.tr;
    }

    isCreating.value = false;

    if (ok) {
      await load();
    }

    return ok;
  }

  /// `MKT-004` — DELETE A SEGMENT and its memberships, then re-read the list.
  ///
  /// Returns true when the row was removed — the list is RELOADED rather than filtered client-side,
  /// so a page that had more rows than one screen refills from the server rather than quietly
  /// shrinking. A refusal (another tenant's id → *"Segment not found."*, or `Manage Customer`
  /// withheld) leaves [deleteError] holding the server's sentence and the list untouched.
  Future<bool> deleteSegment(int segmentId) async {
    if (segmentId <= 0) {
      deleteError.value = 'membership_segment_delete_failed'.tr;
      return false;
    }

    deletingId.value = segmentId;
    deleteError.value = '';

    bool ok = false;

    try {
      final response = await _repository.remove(segmentId);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            deleteError.value =
                apiMessage(data, fallback: 'membership_segment_delete_failed'.tr);
            return;
          }

          ok = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('segment delete failed: $message');

          deleteError.value = failureMessage(
            reason,
            message,
            'membership_segment_delete_failed'.tr,
          );
        },
      );
    } catch (e) {
      AppLog.d('segment delete threw: $e');

      deleteError.value = 'connection_failed'.tr;
    }

    deletingId.value = 0;

    if (ok) {
      await load();
    }

    return ok;
  }

  /// True while a create is in flight, so the sheet can disable its submit and show a spinner.
  final RxBool isCreating = false.obs;

  /// The segment a delete is in flight for, or 0 — per segment, for [openingId]'s reason.
  final RxInt deletingId = 0.obs;

  /// The create's own failure, kept apart from the list/detail/save errors so a refused create
  /// neither blanks the list nor is mistaken for one of the other operations.
  final RxString createError = ''.obs;

  /// The delete's own failure, kept apart for the same reason.
  final RxString deleteError = ''.obs;

  /// The segment a write is in flight for, or 0 — per segment, for [openingId]'s reason.
  final RxInt savingId = 0.obs;

  /// The write's own failure, kept apart from [errorMessage] and [detailError] so a refused save
  /// neither blanks the list nor is mistaken for a failed read.
  final RxString saveError = ''.obs;

  /// The detail read's own failure, kept apart from [errorMessage] so a refused tier does not blank
  /// the list.
  final RxString detailError = ''.obs;
}

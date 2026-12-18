import 'package:get/get.dart';
import 'package:store_go_app/config/repository/segment_member_repository.dart';
import 'package:store_go_app/core/model/segment_member_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `MKT-004` — A STATIC SEGMENT'S MEMBERS ON THE PHONE: list, add (via the customer picker), remove.
///
/// A REFUSAL ARRIVES AT `onSuccess` (`ApiResponser::error()` is HTTP 200 `status:0`; never a 401 on
/// this family), so `apiRefused(data)` is the first question every closure asks — most often
/// `Manage Customer` withheld, or a dynamic segment refusing a hand-added member. ERROR BEFORE EMPTY:
/// a failed list read leaves [errorMessage] set and the screen renders it rather than a false "no
/// members yet".
class SegmentMembersController extends GetxController {
  SegmentMembersController({
    required this.segmentId,
    SegmentMemberRepository? repository,
  }) : _repository = repository ?? SegmentMemberRepository();

  final int segmentId;
  final SegmentMemberRepository _repository;

  final Rx<SegmentMembersPage> page = SegmentMembersPage.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// The customer a write (add/remove) is in flight for, or 0; keeps the row's own spinner local.
  final RxInt busyCustomerId = 0.obs;

  /// The add/remove failure, kept apart from the list error so a refused write does not blank the list.
  final RxString writeError = ''.obs;

  bool get hasData => page.value.segmentId > 0;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.members(segmentId);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            errorMessage.value = apiMessage(data, fallback: 'segment_members_failed'.tr);
            return;
          }
          page.value = SegmentMembersPage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ segment members load: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'segment_members_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ segment members load threw: $e');
      errorMessage.value = 'segment_members_failed'.tr;
    } finally {
      isLoading.value = false;
    }
  }

  /// Returns true when the customer was added (the list is then reloaded). A refusal (a dynamic
  /// segment, a foreign customer, `Manage Customer` withheld) leaves [writeError] with the server's
  /// own sentence.
  Future<bool> addMember(int customerId) =>
      _write(customerId, () => _repository.addMember(segmentId, customerId), 'segment_member_add_failed'.tr);

  /// Returns true when the customer was removed (the list is then reloaded).
  Future<bool> removeMember(int customerId) =>
      _write(customerId, () => _repository.removeMember(segmentId, customerId), 'segment_member_remove_failed'.tr);

  /// [fallback] is ALREADY TRANSLATED by the caller — the `.tr` is at the literal call site above, so
  /// the dynamic-call ledger (`every_tr_key_resolves_test`) stays exact; a variable `.tr` here would
  /// be a non-literal key the census cannot resolve.
  Future<bool> _write(int customerId, Future<Result<Map<String, dynamic>>> Function() call, String fallback) async {
    busyCustomerId.value = customerId;
    writeError.value = '';

    bool ok = false;

    try {
      final result = await call();
      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            writeError.value = apiMessage(data, fallback: fallback);
            return;
          }
          ok = true;
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ segment member write: $reason $message');
          writeError.value = failureMessage(reason, message, fallback);
        },
      );
    } catch (e) {
      AppLog.d('❌ segment member write threw: $e');
      writeError.value = 'connection_failed'.tr;
    }

    busyCustomerId.value = 0;

    if (ok) {
      await load();
    }

    return ok;
  }
}

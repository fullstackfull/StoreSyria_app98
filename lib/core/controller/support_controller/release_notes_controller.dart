import 'package:get/get.dart';
import 'package:store_go_app/config/repository/release_notes_repository.dart';
import 'package:store_go_app/core/model/release_note_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `GAP-1045` / ruling `J46` -- the release-notes screen's state.
///
/// -----------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE.
///
/// `result.dart` records the measurement: `ApiResponser::error()` on the Laravel
/// side answers HTTP **200** with `{"status": 0}` by default -- 401 has to be
/// passed explicitly and mostly is not, because this app force-logs-out on any
/// 401. So the transport succeeds and the operation does not, and 14 `onSuccess`
/// closures in this app showed a green success toast anyway. `apiRefused(data)`
/// is the first thing the closure below asks.
///
/// The server refuses this endpoint for a non-merchant principal -- a shopper's
/// or a driver's token passes its `custom.auth` middleware while the panel guard
/// stays null -- so a refusal here is a real state, not a hypothetical.
///
/// -----------------------------------------------------------------------------
/// ERROR BEFORE EMPTY, which is this app's own rule and the reason `errorMessage`
/// exists separately from an empty list. A failed fetch also leaves the list
/// empty, so a merchant whose network dropped would otherwise be told the
/// platform has published nothing -- and "nothing has changed in the product"
/// is a statement a merchant would believe and act on.
class ReleaseNotesController extends GetxController {
  final ReleaseNotesRepository _repository = ReleaseNotesRepository();

  final RxList<ReleaseNote> notes = <ReleaseNote>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    getReleaseNotes();
  }

  Future<void> getReleaseNotes() async {
    if (notes.isEmpty) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    try {
      final response = await _repository.getReleaseNotes();

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0`. See the class docblock.
            if (notes.isEmpty) {
              errorMessage.value = apiMessage(
                data,
                fallback: 'release_notes_failed'.tr,
              );
            }
            return;
          }

          final model = ReleaseNotesModel.fromJson(data);

          notes.value = model.notes;
          notes.refresh();
        },
        onFailure: (reason, message, errors) {
          AppLog.d('release notes fetch failed: $message');

          if (notes.isEmpty) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'release_notes_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('release notes fetch threw: $e');

      if (notes.isEmpty) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }
}

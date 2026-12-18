import 'package:get/get.dart';
import 'package:store_go_app/config/repository/order_follow_up_repository.dart';
import 'package:store_go_app/core/model/order_follow_up_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `ORD-009` — THE "NEEDS FOLLOW-UP" CENTRE ON THE PHONE: every order waiting on the merchant, and
/// the reason each one is.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked. A
/// refusal is most often `no_store` (an operator who named none) or `not_authorised`.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant nothing is waiting when the request
/// failed is a lie they would act on — they would stop checking. So [errorMessage] is kept separately
/// from a readable empty centre and the screen renders the error first.
class OrderFollowUpController extends GetxController {
  OrderFollowUpController({OrderFollowUpRepository? repository})
      : _repository = repository ?? OrderFollowUpRepository();

  final OrderFollowUpRepository _repository;

  final Rx<FollowUpView> view = FollowUpView.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasData => view.value.readable;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the follow-up centre. [page]/[perPage] page the list; the server clamps `per_page`.
  Future<void> load({int? page, int? perPage}) async {
    if (!hasData) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.followUp(page: page, perPage: perPage);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — the server's own sentence is the honest thing to print.
            errorMessage.value = apiMessage(data, fallback: 'order_follow_up_failed'.tr);
            if (!hasData) {
              view.value = FollowUpView.empty();
            }
            return;
          }

          view.value = FollowUpView.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadOrderFollowUp onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'order_follow_up_failed'.tr);
          if (!hasData) {
            view.value = FollowUpView.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadOrderFollowUp Error: $e');
      errorMessage.value = 'order_follow_up_failed'.tr;
      if (!hasData) {
        view.value = FollowUpView.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}

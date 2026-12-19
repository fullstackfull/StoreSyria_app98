import 'package:get/get.dart';
import 'package:store_go_app/config/repository/subscription_invoice_repository.dart';
import 'package:store_go_app/core/model/subscription_invoice.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `SAAS-001` — THE SUBSCRIPTION INVOICES ON THE PHONE: the immutable record of every settled plan
/// payment, read-only, writing nothing.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's token touching an admin door would log a merchant out of everything. So the transport
/// succeeds while the operation does not, and `apiRefused(data)` is the first question asked.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant they have no invoices when the
/// request failed is a lie they would act on, so [errorMessage] is kept separate from a readable
/// empty list and the screen renders the error first.
class SubscriptionInvoiceController extends GetxController {
  SubscriptionInvoiceController({SubscriptionInvoiceRepository? repository})
      : _repository = repository ?? SubscriptionInvoiceRepository();

  final SubscriptionInvoiceRepository _repository;

  final Rx<SubscriptionInvoiceList> invoices = SubscriptionInvoiceList.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  // The single invoice opened in full, and its own load state.
  final Rxn<SubscriptionInvoice> selected = Rxn<SubscriptionInvoice>();
  final RxBool isLoadingDetail = false.obs;
  final RxString detailError = ''.obs;

  bool get hasAnything => invoices.value.invoices.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the invoice list.
  Future<void> load() async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.list();

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `Manage Plan` withheld. The server's own
            // sentence is the honest thing to print; it is the same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'subscription_invoices_failed'.tr);
            if (!hasAnything) {
              invoices.value = SubscriptionInvoiceList.empty();
            }
            return;
          }

          invoices.value = SubscriptionInvoiceList.fromData(apiValueAt(data, ['data']));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadSubscriptionInvoices onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'subscription_invoices_failed'.tr);
          if (!hasAnything) {
            invoices.value = SubscriptionInvoiceList.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadSubscriptionInvoices Error: $e');
      errorMessage.value = 'subscription_invoices_failed'.tr;
      if (!hasAnything) {
        invoices.value = SubscriptionInvoiceList.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Open one invoice in full by its number. Clears any previous selection first so the sheet never
  /// shows a stale document while the next one loads.
  Future<void> openInvoice(String number) async {
    selected.value = null;
    detailError.value = '';
    isLoadingDetail.value = true;

    try {
      final result = await _repository.show(number);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            detailError.value = apiMessage(data, fallback: 'subscription_invoices_failed'.tr);
            return;
          }

          final invoice = apiValueAt(data, ['data', 'invoice']);
          if (invoice is Map) {
            selected.value = SubscriptionInvoice.fromJson(Map<String, dynamic>.from(invoice));
          } else {
            detailError.value = 'subscription_invoices_failed'.tr;
          }
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ openSubscriptionInvoice onFailure: $reason $message');
          detailError.value = failureMessage(reason, message, 'subscription_invoices_failed'.tr);
        },
      );
    } catch (e) {
      AppLog.d('❌ openSubscriptionInvoice Error: $e');
      detailError.value = 'subscription_invoices_failed'.tr;
    } finally {
      isLoadingDetail.value = false;
    }
  }
}

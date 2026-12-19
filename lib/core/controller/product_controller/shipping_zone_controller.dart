import 'package:get/get.dart';
import 'package:store_go_app/config/repository/shipping_zone_repository.dart';
import 'package:store_go_app/core/model/shipping_zone_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `SHIP-ZONES(a)` — THE STORE'S SHIPPING ZONES ON THE PHONE: the regions a store ships to and the
/// methods each region offers, read-only.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed explicitly
/// and this door deliberately never passes it, because this app force-clears its session on a 401 and
/// a driver's or shopper's token touching an admin door would log a merchant out of everything. So the
/// transport succeeds while the operation does not, and `apiRefused(data)` is the first question asked.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant they ship to no regions when the
/// request failed is a lie they would act on. So [errorMessage] is kept separately from a readable
/// empty list and the screen renders the error first.
class ShippingZoneController extends GetxController {
  ShippingZoneController({ShippingZoneRepository? repository})
      : _repository = repository ?? ShippingZoneRepository();

  final ShippingZoneRepository _repository;

  final Rx<ShippingZonePage> page = ShippingZonePage.empty().obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  bool get hasAnything => page.value.zones.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  /// Load the zones. [perPage] and [pageNumber] page the read; the server clamps them.
  Future<void> load({int? perPage, int? pageNumber}) async {
    if (!hasAnything) {
      isLoading.value = true;
    }
    errorMessage.value = '';

    try {
      final result = await _repository.shippingZones(perPage: perPage, page: pageNumber);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often an operator with no store selected, or a staff
            // member who lacks `Manage Shipping Zone`. The server's own sentence is the honest thing
            // to print; it is the same vocabulary the web screen prints.
            errorMessage.value = apiMessage(data, fallback: 'shipping_zones_failed'.tr);
            if (!hasAnything) {
              page.value = ShippingZonePage.empty();
            }
            return;
          }

          page.value = ShippingZonePage.fromData(jsonMap(apiValueAt(data, ['data'])));
        },
        onFailure: (reason, message, validationErrors) {
          AppLog.d('❌ loadShippingZones onFailure: $reason $message');
          errorMessage.value = failureMessage(reason, message, 'shipping_zones_failed'.tr);
          if (!hasAnything) {
            page.value = ShippingZonePage.empty();
          }
        },
      );
    } catch (e) {
      AppLog.d('❌ loadShippingZones Error: $e');
      errorMessage.value = 'shipping_zones_failed'.tr;
      if (!hasAnything) {
        page.value = ShippingZonePage.empty();
      }
    } finally {
      isLoading.value = false;
    }
  }
}

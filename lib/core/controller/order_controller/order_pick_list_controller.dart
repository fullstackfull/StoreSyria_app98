import 'package:get/get.dart';
import 'package:store_go_app/config/repository/order_pick_list_repository.dart';
import 'package:store_go_app/core/model/order_pick_list_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `ORD-008` — THE WAREHOUSE WAVE ON A PHONE.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// Every refusal this door can answer with is `ApiResponser::error()`'s HTTP **200** with
/// `{"status": 0}` and the WEB TWIN'S OWN SENTENCE — *"You do not have permission to view this."*,
/// *"No store is selected."*, *"Choose at least one order to pick."* So the transport succeeds while
/// the operation does not, and `apiRefused(data)` is the first question the closure below asks.
///
/// **NEVER A 401.** This app force-clears its session on one, so a 401 here would log a merchant out
/// of the whole app because a driver's token touched an order document.
///
/// -----------------------------------------------------------------------------------------------
/// "NOTHING TO PICK" AND "THE REQUEST FAILED" ARE DIFFERENT ANSWERS, AND SO IS "SOME IDS WERE DROPPED"
/// -----------------------------------------------------------------------------------------------
///
/// The server DROPS an id it cannot serve — another tenant's, a deleted order, a duplicate, anything
/// past its ceiling — rather than refusing the whole wave, and sends the count back as `refused`. So
/// there are three states a screen must keep apart:
///
///   * the request failed, which is [errorMessage] — a picker told "nothing to fetch" when the
///     network dropped will walk away from a wave of real orders;
///   * every requested id was dropped, which is the *"Choose at least one order to pick."* refusal
///     and carries `refused` in its data;
///   * the wave is real and SOME ids were dropped, which is [PickListWave.someWereDropped] — the
///     most dangerous of the three to swallow, because the screen looks correct and is short.
class OrderPickListController extends GetxController {
  OrderPickListController({
    OrderPickListRepository? repository,
    List<int> orderIds = const <int>[],
  })  : _repository = repository ?? OrderPickListRepository(),
        requested = orderIds.toList(growable: false);

  final OrderPickListRepository _repository;

  /// The ids the merchant chose, exactly as they were handed over. Kept so the screen can state what
  /// was ASKED FOR beside what came back; `refused` alone would not say which number it is short of.
  final List<int> requested;

  final Rx<PickListWave> wave = PickListWave.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// The count of dropped ids reported with a FULL refusal — i.e. when nothing came back at all.
  /// Separate from [PickListWave.refused], which describes a wave that did.
  final RxInt refusedWhenEmpty = 0.obs;

  bool get hasAnything => wave.value.skus.isNotEmpty;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    if (!hasAnything) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    try {
      final response = await _repository.wave(requested);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            if (!hasAnything) {
              errorMessage.value = apiMessage(
                data,
                fallback: 'pick_list_failed'.tr,
              );

              // THE REFUSAL'S OWN `refused` FIGURE. The "choose at least one order" branch carries
              // it, because every id the merchant named may have been dropped — a wave of another
              // tenant's orders answers exactly here — and a screen that printed only the sentence
              // would leave a merchant believing they had selected nothing.
              refusedWhenEmpty.value = _refusedFrom(data);
            }
            return;
          }

          wave.value = PickListWave.fromJson(data);
          refusedWhenEmpty.value = 0;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('pick list fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'pick_list_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('pick list fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }

  /// `refused` off a REFUSAL envelope, wherever the transport put the body.
  int _refusedFrom(Map<String, dynamic> data) {
    final Object? inner = data['data'];
    final Map<String, dynamic> body =
        inner is Map<String, dynamic> ? inner : data;

    final Object? refused = body['refused'];

    if (refused is int) return refused;
    if (refused is num) return refused.toInt();

    return int.tryParse(refused?.toString().trim() ?? '') ?? 0;
  }
}

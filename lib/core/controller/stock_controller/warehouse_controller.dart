import 'package:get/get.dart';
import 'package:store_go_app/config/repository/warehouse_repository.dart';
import 'package:store_go_app/core/model/warehouse_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `INV-001` / `INV-002` / `INV-003` — the warehouse screen's state, reads and
/// writes.
///
/// TWO CALLS AND NOT ONE, because the server declares two doors for a measured
/// reason: the list is one cheap row set and the breakdown asks the service for
/// one breakdown per product. They are fetched together on open so the screen
/// has both before it paints, and a later page of the breakdown does NOT refetch
/// the list.
///
/// **THE THREE OUTCOMES ARE KEPT APART, AND THAT IS THE WHOLE DESIGN HERE.**
/// `ApiResponser::error()` answers HTTP **200** with `status: 0`, so a refusal
/// and a success arrive down the same pipe — and three different facts arrive as
/// `status: 0`:
///
///   1. **not permitted** — the server's own sentence,
///   2. **no store selected** — an operator who has chosen no merchant,
///   3. **not installed** — the dimension's migration has not been run, which is
///      a property of the INSTALLATION and not of this merchant.
///
/// All three are reported in the SERVER's words ({@link errorMessage}), never
/// flattened into one generic sentence. A screen that printed "could not load"
/// for the third would send a merchant hunting a network fault that is not
/// there, and one that rendered an empty list would tell them they have no
/// warehouses. `denial_not_empty_success_test` is the census that would
/// otherwise catch this controller writing a reason nothing reads.
class WarehouseController extends GetxController {
  WarehouseController({WarehouseRepository? repository, this.productId})
    : _repository = repository ?? WarehouseRepository();

  final WarehouseRepository _repository;

  /// Set when the screen was opened from one product, so the breakdown is that
  /// product's rather than the whole catalogue's.
  final int? productId;

  final Rx<WarehouseList> list = WarehouseList.empty.obs;
  final Rx<WarehouseStockPage> stock = WarehouseStockPage.empty.obs;

  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;

  /// The reason a load was refused, in the server's own words where it gave any.
  final RxString errorMessage = ''.obs;

  /// Whether the warehouse dimension exists on this installation at all. False
  /// is a legitimate answer on a healthy production server.
  final RxBool installed = true.obs;

  /// A write is in flight. SEPARATE FROM [isLoading] because the two mean
  /// different things to the screen: a load replaces the list, a write must
  /// leave it on screen and only disable the button that started it.
  final RxBool isSaving = false.obs;

  /// **THE REASON A WRITE WAS REFUSED, IN THE SERVER'S OWN WORDS.**
  ///
  /// Kept apart from [errorMessage] so a refused SAVE cannot be mistaken for a
  /// failed LOAD — the list on screen is still good, and blanking it would tell
  /// the merchant the opposite. This project has paid for the alternative
  /// already: the segment tier door's first Flutter half wrote the server's
  /// sentence into a field no view read, so five different refusals — the
  /// permission, a foreign row, a bad type, the invariant and a dropped
  /// connection — all printed one generic *"could not save"*. The census that
  /// catches that shape is `denial_not_empty_success_test`, whose own docblock
  /// forbids widening its safe set to admit a new file.
  final RxString writeMessage = ''.obs;

  /// What the last write actually did, in the server's words, for the screen to
  /// confirm. Empty when nothing has been written this session.
  final RxString writeSuccess = ''.obs;

  bool get hasAnything =>
      list.value.warehouses.isNotEmpty || stock.value.products.isNotEmpty;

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

    /* THE LIST FIRST AND THE BREAKDOWN AFTER, sequentially rather than in
       parallel: both doors evaluate the same gate, so a refusal from the first
       is the refusal of the second, and firing the second anyway would spend a
       request to be told the same thing twice. */
    final bool served = await _loadList();

    if (served) {
      await _loadStock(page: 1, append: false);
    }

    isLoading.value = false;
  }

  /// The next page of the breakdown, appended. A no-op while one is in flight or
  /// when the server has said this is the last page — a list that asks for page
  /// 4 of 3 gets an empty answer and looks like a failure.
  Future<void> loadMore() async {
    if (isLoadingMore.value || isLoading.value) return;
    if (!stock.value.hasMore) return;

    isLoadingMore.value = true;

    await _loadStock(page: stock.value.page + 1, append: true);

    isLoadingMore.value = false;
  }

  Future<bool> _loadList() async {
    try {
      final response = await _repository.warehouses();

      bool served = false;

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            _refused(data, fallback: 'warehouses_failed'.tr);
            return;
          }

          final WarehouseList answer = WarehouseList.fromJson(data);

          list.value = answer;
          installed.value = answer.installed;
          served = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('warehouse list fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'warehouses_failed'.tr,
            );
          }
        },
      );

      return served;
    } catch (e) {
      AppLog.d('warehouse list fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }

      return false;
    }
  }

  Future<void> _loadStock({required int page, required bool append}) async {
    try {
      final response = await _repository.stock(
        page: page,
        productId: productId,
      );

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            _refused(data, fallback: 'warehouse_stock_failed'.tr);
            return;
          }

          final WarehouseStockPage answer = WarehouseStockPage.fromJson(data);

          stock.value = append ? stock.value.followedBy(answer) : answer;
          installed.value = answer.installed;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('warehouse stock fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'warehouse_stock_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('warehouse stock fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }
  }

  /// SET how many of one product sit in one warehouse.
  ///
  /// **A `quantity` OF `0` IS SENT AS `0` AND IS A REAL OPERATION.** It clears
  /// the allocation; the server answers `status: 1` and the row disappears from
  /// the breakdown. A client that treated it as "nothing to send" would leave a
  /// shelf claiming units it does not hold.
  ///
  /// Answers whether the write was ACCEPTED, so a sheet can close on true and
  /// stay open with [writeMessage] showing on false.
  Future<bool> allocate({
    required int productId,
    required int warehouseId,
    required int quantity,
    int variantId = 0,
  }) => _write(
    () => _repository.allocate(
      productId: productId,
      warehouseId: warehouseId,
      quantity: quantity,
      variantId: variantId,
    ),
    fallback: 'warehouse_allocate_failed'.tr,
    confirmation: 'warehouse_allocate_done'.tr,
  );

  /// MOVE units from one of this store's warehouses to another.
  ///
  /// THE DEFAULT WAREHOUSE IS A LEGITIMATE SOURCE AND DESTINATION, unlike
  /// [allocate] — its figure is the derived remainder, which a move changes on
  /// its own and a stored figure would corrupt. The screen must therefore not
  /// filter the default out of a move's pickers.
  Future<bool> transfer({
    required int productId,
    required int fromWarehouseId,
    required int toWarehouseId,
    required int quantity,
    int variantId = 0,
  }) => _write(
    () => _repository.transfer(
      productId: productId,
      fromWarehouseId: fromWarehouseId,
      toWarehouseId: toWarehouseId,
      quantity: quantity,
      variantId: variantId,
    ),
    fallback: 'warehouse_transfer_failed'.tr,
    confirmation: 'warehouse_transfer_done'.tr,
  );

  /// `INV-001` PLACE CRUD — CREATE a warehouse (a PLACE, not the stock in it).
  ///
  /// The server makes a store's FIRST warehouse its default whatever [isDefault]
  /// asks, so this forwards the flag rather than deciding it. Answers whether the
  /// create was ACCEPTED, so a form can close on true and stay open with
  /// [writeMessage] on false.
  Future<bool> createPlace({
    required String name,
    String? code,
    String? address,
    int priority = 0,
    bool isActive = true,
    bool isDefault = false,
  }) => _writePlace(
    () => _repository.createWarehouse(
      name: name,
      code: code,
      address: address,
      priority: priority,
      isActive: isActive,
      isDefault: isDefault,
    ),
    fallback: 'warehouse_place_save_failed'.tr,
    confirmation: 'warehouse_place_created'.tr,
  );

  /// RENAME / re-flag one of this store's warehouses.
  ///
  /// [isActive] is sent on every call because its absence is how the server
  /// takes a place out of service; [isDefault] is only ever sent as true,
  /// because the server offers no way to clear the last default.
  Future<bool> updatePlace({
    required int warehouseId,
    required String name,
    String? code,
    String? address,
    int priority = 0,
    bool isActive = true,
    bool isDefault = false,
  }) => _writePlace(
    () => _repository.updateWarehouse(
      warehouseId: warehouseId,
      name: name,
      code: code,
      address: address,
      priority: priority,
      isActive: isActive,
      isDefault: isDefault,
    ),
    fallback: 'warehouse_place_save_failed'.tr,
    confirmation: 'warehouse_place_updated'.tr,
  );

  /// REMOVE one of this store's warehouses.
  ///
  /// The server refuses the default while another exists — its figure is the
  /// derived remainder — and names that refusal, which the sheet/dialog surfaces
  /// from [writeMessage].
  Future<bool> deletePlace({required int warehouseId}) => _writePlace(
    () => _repository.deleteWarehouse(warehouseId: warehouseId),
    fallback: 'warehouse_place_remove_failed'.tr,
    confirmation: 'warehouse_place_removed'.tr,
  );

  /// THE ONE WRITE PATH THE THREE PLACE DOORS TAKE.
  ///
  /// A place write answers the LIST envelope (the shape [WarehouseList] parses),
  /// so [list] is repainted from the write's OWN answer with no refetch — the
  /// server sends the post-write warehouses precisely so the app need not ask
  /// again. The breakdown page IS then refreshed, because a DELETE moves the
  /// removed place's allocations into the default's remainder, which changes the
  /// per-product figures the stock section shows; that is one request, not two,
  /// and the list is already current from the write.
  Future<bool> _writePlace(
    Future<Result<Map<String, dynamic>>> Function() call, {
    required String fallback,
    required String confirmation,
  }) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = '';

    bool accepted = false;

    try {
      final response = await call();

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            writeMessage.value = apiMessage(data, fallback: fallback);

            if (data['data'] is Map &&
                (data['data'] as Map).containsKey('installed')) {
              installed.value = (data['data'] as Map)['installed'] == true;
            }

            return;
          }

          final WarehouseList answer = WarehouseList.fromJson(data);

          list.value = answer;
          installed.value = answer.installed;
          writeSuccess.value = apiMessage(data, fallback: confirmation);
          accepted = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('warehouse place write failed: $message');
          writeMessage.value = failureMessage(reason, message, fallback);
        },
      );
    } catch (e) {
      AppLog.d('warehouse place write threw: $e');
      writeMessage.value = 'connection_failed'.tr;
    }

    /* THE BREAKDOWN IS REFRESHED AFTER A PLACE WRITE SUCCEEDS, so a removed
       warehouse's units are shown where they actually went (the default's
       remainder). The list is already current from the write's own answer. */
    if (accepted) {
      await _loadStock(page: 1, append: false);
    }

    isSaving.value = false;

    return accepted;
  }

  /// THE ONE WRITE PATH BOTH STOCK DOORS TAKE.
  ///
  /// Two methods calling one body rather than two bodies, for the reason the
  /// server's own controller gives for sharing its gate: two places to handle a
  /// refusal is two places for the handling to drift, and the HANDLING is what
  /// the `status: 0`-on-HTTP-200 envelope makes easy to get wrong.
  ///
  /// **THE PAGE IS REPAINTED FROM THE WRITE'S OWN ANSWER AND NOT BY REFETCHING.**
  /// The server sends the post-write figures precisely so the app need not ask
  /// again; asking would spend a request and could answer a page that has since
  /// moved.
  Future<bool> _write(
    Future<Result<Map<String, dynamic>>> Function() call, {
    required String fallback,
    required String confirmation,
  }) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = '';

    bool accepted = false;

    try {
      final response = await call();

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            /* THE SERVER'S SENTENCE, NOT A GENERIC ONE. Each refusal has its
               own — the default warehouse is derived, the shelf would exceed
               the total, that depot does not hold that many — and they send a
               merchant to different places. */
            writeMessage.value = apiMessage(data, fallback: fallback);

            if (data['data'] is Map &&
                (data['data'] as Map).containsKey('installed')) {
              installed.value = (data['data'] as Map)['installed'] == true;
            }

            return;
          }

          final WarehouseWriteResult result = WarehouseWriteResult.fromJson(
            data,
          );

          stock.value = stock.value.withWrite(result);
          installed.value = result.installed;

          /* THE SERVER'S OWN CONFIRMATION WHERE IT GAVE ONE. `ApiResponser`
             puts a sentence on a success too, and printing ours over theirs
             would mean a merchant reading one of two different confirmations
             depending on which half of the stack was updated last. */
          writeSuccess.value = apiMessage(data, fallback: confirmation);
          accepted = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('warehouse write failed: $message');
          writeMessage.value = failureMessage(reason, message, fallback);
        },
      );
    } catch (e) {
      AppLog.d('warehouse write threw: $e');
      writeMessage.value = 'connection_failed'.tr;
    }

    isSaving.value = false;

    return accepted;
  }

  /// A `status: 0` body. THE REASON IS KEPT even when rows are already on
  /// screen: a merchant who pulls to refresh and is refused must be told why,
  /// and the rows they can see are the ones from before the refusal rather than
  /// evidence that nothing went wrong.
  void _refused(Map<String, dynamic> data, {required String fallback}) {
    errorMessage.value = apiMessage(data, fallback: fallback);

    /* THE PAYLOAD'S OWN FLAG IS READ EVEN ON A REFUSAL, because "not installed"
       travels as one: the screen then explains the installation instead of
       offering a retry that cannot succeed. */
    if (data['data'] is Map && (data['data'] as Map).containsKey('installed')) {
      installed.value =
          '${(data['data'] as Map)['installed']}' == 'true' ||
          (data['data'] as Map)['installed'] == true;
    }
  }
}

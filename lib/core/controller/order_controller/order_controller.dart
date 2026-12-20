import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:store_go_app/config/repository/order_repository.dart';
import 'package:store_go_app/config/repository/search_repository.dart';
import 'package:store_go_app/core/model/cod_collection.dart';
import 'package:store_go_app/core/model/order_shipment.dart';
import 'package:store_go_app/core/model/order_exchange.dart';
import 'package:store_go_app/core/model/order_returns.dart';
import 'package:store_go_app/core/model/order_status_report.dart';
import 'package:store_go_app/core/model/order_detail_model.dart';
import 'package:store_go_app/core/model/order_model.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/core/model/payment_model.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/core/controller/home_controller/cahe.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import '../../model/create_order_model.dart';
import '../../model/customer_model.dart';
import '../../model/top_order_model.dart';

import 'package:store_go_app/utils/app_log.dart';
import 'package:store_go_app/network/result.dart';

enum OrderListMode { normal, search }

class OrderLineItem {
  final Rx<ProductData?> product = Rx<ProductData?>(null);
  final TextEditingController qtyController = TextEditingController(text: '1');
  final TextEditingController priceController = TextEditingController();

  void dispose() {
    qtyController.dispose();
    priceController.dispose();
  }
}

class OrderController extends GetxController implements StoreAware {
  static const String _cacheOrderKey = 'home_order_list_data';
  final RxString currencySymbol = ''.obs;

  // ==================== Dependencies ====================
  final TextEditingController searchController = TextEditingController();
  final SearchRepository searchRepository = SearchRepository();
  final OrderRepository orderRepository = OrderRepository();
  final OrderDetailRepository orderDetailRepository = OrderDetailRepository();
  final RxList<OrderData> searchResults = <OrderData>[].obs;
  final Rx<OrderListMode> listMode = OrderListMode.normal.obs;

  // ==================== Models ====================
  OrderModel? orderModel;
  OrderDetailModel? orderDetailModel;
  OrderDetailData? orderDetail;

  // ==================== Reactive Variables ====================
  RxList<OrderData> orderList = <OrderData>[].obs;

  RxBool isDataAvailable = false.obs;
  RxBool isAssigningDelivery = false.obs;
  RxDouble extTax = 0.0.obs;
  RxInt selectedStatus = 0.obs;
  RxInt currantPage = 1.obs;
  RxBool isScroll = true.obs;
  RxBool isLoading = false.obs;
  RxBool isLoadingMore = false.obs;
  RxBool isSearching = false.obs;
  RxBool isDetailLoading = false.obs;
  RxString errorMessage = ''.obs;
  RxBool orderNotFound = false.obs;
  RxList<OrderData> topOrderList = <OrderData>[].obs;
  RxBool isLoadingTopOrders = false.obs;

  // ==================== Loading States ====================
  RxBool isLoadingOrders = false.obs;
  RxBool isLoadingMoreOrders = false.obs;
  RxBool isSearchingOrders = false.obs;
  RxBool isLoadingOrderDetails = false.obs;
  RxBool isUpdatingOrderStatus = false.obs;
  /// ORD-008. A FLAG OF ITS OWN, not a reuse of `isUpdatingOrderStatus`: the two write
  /// different things (that one `orders.delivered_status`, this one a separate stage table),
  /// and sharing a flag would disable the status sheet's confirm button while a pick was in
  /// flight and vice versa.
  RxBool isUpdatingFulfilmentStage = false.obs;
  /// `P04-FL-03` / `J57`. A FLAG OF ITS OWN, for the reason the one above gives: this writes
  /// `cod_collection_events` and never `orders`, and sharing a flag with the status sheet would
  /// disable one workflow while the other was in flight.
  RxBool isRecordingCodCollection = false.obs;
  /// `INV-008`. TWO MORE FLAGS OF THEIR OWN, for the reason the two above give: recording a parcel
  /// and moving a parcel's state are different writes against a separate pair of tables, and
  /// sharing a flag would disable one control while the other was in flight. They are separate from
  /// EACH OTHER too, because a merchant legitimately dispatches one parcel while recording the next.
  RxBool isRecordingShipment = false.obs;
  RxBool isMovingShipmentState = false.obs;

  /// `RET-003` / `RET-004`. Loading the exchange position and recording one are separate writes
  /// against a separate surface, so they carry their own flags for the reason the shipment flags do.
  RxBool isLoadingExchanges = false.obs;
  RxBool isRecordingExchange = false.obs;

  /// THE EXCHANGE POSITION OF THE ORDER THE EXCHANGE SCREEN IS SHOWING, so the list refreshes in
  /// place when a new exchange is recorded. Null until a load, and `ExchangePosition.empty()` fails
  /// closed (no form offered) on an unreadable answer -- see the model header.
  final Rx<ExchangePosition?> exchangePosition = Rx<ExchangePosition?>(null);

  /// `RET-002`. The return-inspection worklist screen is a separate read, so it carries its own flag.
  RxBool isLoadingReturns = false.obs;

  /// `RET-002`. True while a verdict is being recorded, so the control can disable itself and a
  /// merchant cannot double-send the same verdict.
  RxBool isRecordingReturnVerdict = false.obs;

  /// THE RETURN-INSPECTION WORKLIST ON SCREEN. Null until a load; `OrderReturnWorklist.empty()` fails
  /// closed (not available, no orders) on an unreadable answer -- see the model header.
  final Rx<OrderReturnWorklist?> returnWorklist = Rx<OrderReturnWorklist?>(null);

  /// `ANA-002`. The order-status count screen is a separate read, so it carries its own flag.
  RxBool isLoadingStatusReport = false.obs;

  /// `ANA-002`. The order count by status on screen. Null until a load; `OrderStatusReport.empty()`
  /// fails closed (`readable == false`, no counts) on an unreadable answer -- see the model header.
  final Rx<OrderStatusReport?> statusReport = Rx<OrderStatusReport?>(null);

  /// `ANA-002`. The period the status screen last asked for: empty for all time, or an
  /// `AnalyticsPeriod` key. Kept so the screen can show which window it is reading.
  final RxString statusReportPeriod = ''.obs;

  /// THE LAST RECORDED COLLECTION FOR THE ORDER ON SCREEN, so the detail screen can show a
  /// PENDING collection as pending -- owner ruling `J270`: *"An unconfirmed collection may remain
  /// pending, but must not be represented as settled."*
  ///
  /// **SESSION STATE, AND NO LONGER THE ONLY SOURCE -- CORRECTED 2026-12-05.** This paragraph said
  /// *"`api/admin/vieworder` carries no key about a cash collection ... so there is nothing to
  /// re-read and this is forgotten when the app restarts or the merchant opens another order"*, and
  /// went on to explain that adding one *"is a public API contract change, which CLAUDE.md §2 puts
  /// in the escalate-to-owner set"*. **THE OWNER APPROVED IT ON 2026-12-05** (`P04-FL-03`), so the
  /// detail payload now carries ten `cod_*` keys and
  /// [OrderDetailData.codCollection] is the AUTHORITATIVE state -- drawn by the order detail
  /// screen's cash-collection tile and asserted by `test/screens/cod_collection_state_tile_test
  /// .dart`.
  ///
  /// THIS FIELD IS KEPT, AND NOT AS A LEFTOVER. It is still the only thing that knows about a
  /// collection recorded SINCE the last detail fetch -- between the write and the next
  /// `vieworder` -- which is exactly the window the recording sheet reopens in. The server state is
  /// the authority once it has been fetched; this is the fallback until then, and its absence still
  /// claims nothing.
  final Rxn<CodCollectionOutcome> lastCodCollection = Rxn<CodCollectionOutcome>();

  RxBool isCreatingOrderNote = false.obs;
  RxBool isDeletingOrderNote = false.obs;
  RxBool isUpdatingOrderNote = false.obs;
  RxBool isDeletingOrder = false.obs;
  RxBool isCreatingOrder = false.obs;

  // ==================== Create Order (Tab 1) : الزبون + الدفع ====================
  Rx<CustomerData?> selectedCustomer = Rx<CustomerData?>(null);

  /// العنصر المختار من دروب داون طرق الدفع (يستخدم فقط لعرض/تحديد القيمة بالدروب داون)
  Rx<PaymentMethod?> selectedPaymentMethod = Rx<PaymentMethod?>(null);

  /// القيمة الحقيقية يلي بترسل للباك اند (مثلاً "cod")
  RxString paymentType = ''.obs;

  /// نص حالة الدفع يلي بيترسل كـ String: "Paid" أو "Unpaid"
  RxString paymentStatus = 'Unpaid'.obs;

  final TextEditingController noteController = TextEditingController();

  // ==================== Create Order (Tab 2) : المنتجات ====================
  RxList<OrderLineItem> orderLineItems = <OrderLineItem>[].obs;

  void addLineItem() {
    orderLineItems.add(OrderLineItem());
  }

  void removeLineItem(int index) {
    if (index < 0 || index >= orderLineItems.length) return;
    if (orderLineItems.length == 1) return;
    orderLineItems[index].dispose();
    orderLineItems.removeAt(index);
  }

  void onProductSelected(int index, ProductData product) {
    if (index < 0 || index >= orderLineItems.length) return;
    final line = orderLineItems[index];
    line.product.value = product;
    line.priceController.text = product.price?.toString() ?? '0';
    if (line.qtyController.text.trim().isEmpty) {
      line.qtyController.text = '1';
    }
  }

  Timer? _orderSearchDebounce;

  void clearOrderSearch() {
    _orderSearchDebounce?.cancel();

    searchController.clear();
    searchResults.clear();

    isSearching.value = false;
    isSearchingOrders.value = false;

    errorMessage.value = '';

    listMode.value = OrderListMode.normal;
    isScroll.value = true;
  }

  double get productsTotal {
    double total = 0;
    for (final line in orderLineItems) {
      final qty = int.tryParse(line.qtyController.text.trim()) ?? 0;
      final price = double.tryParse(line.priceController.text.trim()) ?? 0;
      total += qty * price;
    }
    return total;
  }

  // ==================== Create Order (Tab 3) : الشحن ====================
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController addressController = TextEditingController();

  /// المدينة المختارة من الدروب داون (API)
  RxString selectedCityId = ''.obs;
  RxString selectedCityName = ''.obs;
  final RxList<OrderData> filteredOrderList = <OrderData>[].obs;
  final TextEditingController deliveryPriceController = TextEditingController();
  final TextEditingController taxPriceController = TextEditingController();

  // حقول موجودة بالباك اند لكن ما ظاهرة بالتصميم الجديد -> بترسل فاضية
  final TextEditingController cityController = TextEditingController();
  final TextEditingController stateController = TextEditingController();
  final TextEditingController countryController = TextEditingController();
  final TextEditingController postcodeController = TextEditingController();

  void fillShippingFromCustomer(CustomerData customer) {
    final fullName = customer.customerInfo?.name?.trim() ?? '';

    if (fullName.isNotEmpty) {
      final parts = fullName.split(RegExp(r'\s+'));

      firstNameController.text = parts.first;
      lastNameController.text = parts.length > 1
          ? parts.sublist(1).join(' ')
          : '';
    } else {
      firstNameController.clear();
      lastNameController.clear();
    }
    emailController.text = customer.email?.trim() ?? '';
    phoneController.text = customer.customerInfo?.mobile?.trim() ?? '';
    addressController.text = customer.address?.trim() ?? '';
    selectedCityName.value = customer.city?.trim() ?? '';
  }

  void resetCreateOrderForm() {
    selectedCustomer.value = null;
    selectedPaymentMethod.value = null;
    paymentType.value = '';
    paymentStatus.value = 'Unpaid';
    noteController.clear();

    for (final line in orderLineItems) {
      line.dispose();
    }
    orderLineItems.clear();
    orderLineItems.add(OrderLineItem());

    firstNameController.clear();
    lastNameController.clear();
    emailController.clear();
    phoneController.clear();
    addressController.clear();
    selectedCityId.value = '';
    selectedCityName.value = '';
    deliveryPriceController.clear();
    taxPriceController.clear();

    cityController.clear();
    stateController.clear();
    countryController.clear();
    postcodeController.clear();
  }

  Future<bool> createOrderData({required List<dynamic> productList}) async {
    isCreatingOrder.value = true;

    bool success = false;

    try {
      final products = orderLineItems.map((line) {
        return OrderProductRequest(
          productId: line.product.value?.id ?? 0,
          quantity: int.tryParse(line.qtyController.text.trim()) ?? 1,
          price: double.tryParse(line.priceController.text.trim()) ?? 0,
        );
      }).toList();

      final request = CreateOrderRequest(
        customerId: selectedCustomer.value!.id ?? 0,
        products: products,
        paymentType: paymentType.value,
        paymentStatus: paymentStatus.value,
        deliveryPrice:
            double.tryParse(deliveryPriceController.text.trim()) ?? 0,
        taxPrice: double.tryParse(taxPriceController.text.trim()) ?? 0,
        firstName: firstNameController.text.trim(),
        lastName: lastNameController.text.trim(),
        email: emailController.text.trim(),
        telephone: phoneController.text.trim(),
        address: addressController.text.trim(),
        stateId: selectedCityId.value,
        countryId: 215,
        postcode: postcodeController.text.trim(),
        additionalNote: noteController.text.trim(),
      );

      final result = await orderRepository.createOrder(request: request);

      result.fold(
        onSuccess: (data) {
          /* WS K. The backend refuses at HTTP 200, so a refusal lands HERE and not in `onFailure`. Without this the merchant got a green success toast — and, worse, the local state below was mutated as though the write had happened. */
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_create_order'.tr),
            );
            return;
          }

          success = true;
          commonToast(
            type: AppSnackBarType.success,
            'order_created_successfully'.tr,
          );
          resetCreateOrderForm();
          resetPagination();
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            message.isNotEmpty ? message : 'failed_to_create_order'.tr,
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(type: AppSnackBarType.error, 'failed_to_create_order'.tr);
      AppLog.d('❌ createOrderData Error: $e');
    } finally {
      isCreatingOrder.value = false;
    }

    return success;
  }

  // ==================== Lifecycle ====================

  @override
  void onInit() {
    super.onInit();
    resetPagination();
    _loadCachedOrders();
    getTopOrderData();

    if (orderLineItems.isEmpty) {
      orderLineItems.add(OrderLineItem());
    }

    StoreChangeService.instance.register(() => this);
  }

  void _loadCachedOrders() {
    final cached = CacheService.get<Map<String, dynamic>>(_cacheOrderKey);
    if (cached == null) return;
    try {
      orderModel = OrderModel.fromJson(cached);
      orderList.value = orderModel?.data?.data ?? [];
      currantPage.value = orderModel?.data?.currentPage ?? 1;
      isScroll.value = currantPage.value < (orderModel?.data?.lastPage ?? 1);
      isDataAvailable.value = orderList.isNotEmpty;
    } catch (_) {
      orderModel = null;
    }
  }

  @override
  void resetForStoreChange() {
    orderModel = null;
    orderList.clear();
    CacheService.clear(_cacheOrderKey);
    selectedStatus.value = 0;
    resetPagination();
    getOrderData(1);
  }

  @override
  void onClose() {
    _orderSearchDebounce?.cancel();
    searchController.dispose();
    noteController.dispose();
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    addressController.dispose();
    deliveryPriceController.dispose();
    taxPriceController.dispose();
    cityController.dispose();
    stateController.dispose();
    countryController.dispose();
    postcodeController.dispose();
    _orderSearchDebounce?.cancel();
    searchController.dispose();
    for (final line in orderLineItems) {
      line.dispose();
    }
    super.onClose();
  }

  // ==================== Helpers ====================

  void resetPagination() {
    currantPage.value = 1;
    isScroll.value = true;
    errorMessage.value = '';
  }

  String _getStatusText(int status) {
    switch (status) {
      case 0:
        return 'pending'.tr;
      case 1:
        return 'delivered'.tr;
      case 2:
        return 'cancel'.tr;
      case 3:
        return 'return'.tr;
      case 4:
        return 'confirmed'.tr;
      case 5:
        return 'picked_up'.tr;
      case 6:
        return 'shipped'.tr;
      default:
        return 'unknown'.tr;
    }
  }

  Future<bool> assignOrderToDelivery({
    required String deliveryBoyId,
    required String orderId,
  }) async {
    if (isAssigningDelivery.value) return false;
    isAssigningDelivery.value = true;

    try {
      final response = await orderRepository.assignOrderToDelivery(
        data: {'delivery_boy': deliveryBoyId, 'order_id': orderId},
      );

      bool success = false;

      response.fold(
        onSuccess: (data) {
          if (data['status'] == 'success' || data['status'] == 1) {
            success = true;
            commonToast(
              type: AppSnackBarType.success,
              data['message']?.toString() ?? 'order_assigned_successfully'.tr,
            );
          } else {
            commonToast(
              type: AppSnackBarType.error,
              data['message']?.toString() ?? 'something_went_wrong'.tr,
            );
          }
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(type: AppSnackBarType.error, message);
        },
      );

      return success;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'something_went_wrong'.tr);
      return false;
    } finally {
      isAssigningDelivery.value = false;
    }
  }

  // ==================== Orders List & Pagination ====================

  Future<void> getOrderData(
    int page, {
    int? deliveredStatus,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    if (listMode.value != OrderListMode.normal) return;

    if (page > 1 && isLoadingMoreOrders.value) return;
    if (page > 1 && !isScroll.value) return;

    final isDateFilterActive = fromDate != null || toDate != null;

    if (page == 1) {
      isLoadingOrders.value = true;

      // إذا طلب عادي بدون date filter
      if (!isDateFilterActive) {
        orderList.clear();
      }

      // إذا date filter
      // لا نمسح orderList لأنها القائمة الأصلية
      if (isDateFilterActive) {
        filteredOrderList.clear();
      }

      currantPage.value = 1;
    } else {
      isLoadingMoreOrders.value = true;
    }

    try {
      final result = await orderRepository.getOrderData(
        page,
        deliveredStatus: deliveredStatus,
        fromDate: fromDate,
        toDate: toDate,
      );

      result.fold(
        onSuccess: (data) {
          final model = OrderModel.fromJson(data);
          final newItems = model.data?.data ?? [];
          final targetList = isDateFilterActive ? filteredOrderList : orderList;

          final existingIds = targetList.map((e) => e.id).toSet();

          for (final item in newItems) {
            if (!existingIds.contains(item.id)) {
              targetList.add(item);
            }
          }

          if (!isDateFilterActive) {
            orderModel = model;
          }

          currantPage.value = page;

          final lastPage = model.data?.lastPage ?? page;

          isScroll.value = page < lastPage;

          isDataAvailable.value = targetList.isNotEmpty;

          // Cache فقط للقائمة العادية بدون date filter
          if (page == 1 &&
              deliveredStatus == null &&
              fromDate == null &&
              toDate == null) {
            orderModel = model;
            CacheService.save(_cacheOrderKey, data);
          }
        },
        onFailure: (reason, message, validationErrors) {
          // A PERMISSION REFUSAL IS NOT A LOAD FAILURE. `orderlist` is permission-gated now
          // (P2-07-13), so a staff member without `Manage Order`/`Show Order` gets a 403 -- and
          // telling them the orders "failed to load" invites them to retry something that will
          // never work.
          final shown = failureMessage(
            reason,
            message,
            'failed_to_load_orders'.tr,
          );
          errorMessage.value = shown;
          commonToast(type: AppSnackBarType.error, shown);
        },
      );
    } catch (e) {
      errorMessage.value = 'unexpected_error_loading_orders'.tr;

      commonToast(
        type: AppSnackBarType.error,
        'unexpected_error_loading_orders'.tr,
      );

      AppLog.d('❌ getOrderData Error: $e');
    } finally {
      if (page == 1) {
        isLoadingOrders.value = false;
      } else {
        isLoadingMoreOrders.value = false;
      }
    }
  }

  Future<void> getTopOrderData() async {
    isLoadingTopOrders.value = true;
    try {
      final result = await orderRepository.getTopOrdersData();
      result.fold(
        onSuccess: (data) {
          final model = TopOrderModel.fromJson(data);
          final items = model.data?.topOrders ?? [];
          /* WS K. The envelope's symbol, which is the only place the backend
             sends it. Without this the strip rendered "1250.00 null". */
          topOrderList.value = items
              .map(
                (e) => e.toOrderData(
                  fallbackCurrencySymbol: model.data?.currencySymbol,
                ),
              )
              .toList();
        },
        onFailure: (reason, message, validationErrors) {
          // `Top_orders` is permission-gated too -- same reasoning as above.
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'failed_to_load_orders'.tr),
          );
        },
      );
    } catch (e) {
      commonToast(
        type: AppSnackBarType.error,
        'unexpected_error_loading_orders'.tr,
      );
      AppLog.d('❌ getTopOrderData Error: $e');
    } finally {
      isLoadingTopOrders.value = false;
    }
  }

  // ==================== Search ====================

  Future<void> searchOrderData({required String name}) async {
    final query = name.trim();

    if (query.isEmpty) {
      clearOrderSearch();
      return;
    }

    listMode.value = OrderListMode.search;

    isSearching.value = true;
    isSearchingOrders.value = true;

    searchResults.clear();
    errorMessage.value = '';
    isScroll.value = false;

    try {
      final result = await searchRepository.getSearchData(
        type: "order",
        name: query,
      );

      result.fold(
        onSuccess: (data) {
          searchResults.clear();

          final responseData = data['data'];

          if (responseData is List) {
            for (final item in responseData) {
              if (item is! Map<String, dynamic>) continue;
              searchResults.add(OrderData.fromJson(item));
            }
          }
        },
        onFailure: (reason, message, validationErrors) {
          searchResults.clear();
          final shown = failureMessage(
            reason,
            message,
            'failed_to_search_orders'.tr,
          );
          errorMessage.value = shown;
          commonToast(type: AppSnackBarType.error, shown);
        },
      );
    } catch (e) {
      searchResults.clear();
      errorMessage.value = 'failed_to_search_orders'.tr;
      commonToast(type: AppSnackBarType.error, 'failed_to_search_orders'.tr);

      AppLog.d('❌ searchOrderData Error: $e');
    } finally {
      isSearching.value = false;
      isSearchingOrders.value = false;
    }
  }

  void onOrderSearchChanged(String value) {
    _orderSearchDebounce?.cancel();

    final query = value.trim();

    if (query.length < 3) {
      if (query.isEmpty && listMode.value == OrderListMode.search) {
        clearOrderSearch();
      }

      return;
    }

    _orderSearchDebounce = Timer(const Duration(milliseconds: 600), () {
      searchOrderData(name: query);
    });
  }
  // ==================== Order Details ====================

  Future<void> getOrderDetailData(String orderId) async {
    isLoadingOrderDetails.value = true;
    orderDetail = null;
    extTax.value = 0.0;
    errorMessage.value = '';
    orderNotFound.value = false;

    try {
      final result = await orderDetailRepository.getOrderDetailData(orderId);

      result.fold(
        onSuccess: (data) {
          /* WS K. `apiValueAt` rather than the hand-written `is! Map` guard this used
             to carry. The old form was SAFE -- the type test short-circuited the
             subscript -- but only because both sat on ONE LINE, which is the only
             shape `no_unguarded_nested_subscript_test` can recognise. `dart format`
             reflowed it across three lines while formatting this file and the ratchet
             fired, correctly: a guard a formatter can silently separate from the read
             it protects is not a guard anybody should rely on. The helper walks the
             path and type-checks every level, so there is nothing left to separate. */
          if (data['status'] != 1 || apiValueAt(data, ['data', 'id']) == null) {
            orderNotFound.value = true;
            return;
          }
          orderDetailModel = OrderDetailModel.fromJson(data);
          orderDetail = orderDetailModel?.data;
          currencySymbol.value =
              orderDetail?.currencySymbol ?? currencySymbol.value;

          // if (orderDetail?.tax != null) {
          //   double totalTax = 0;
          //   for (final tax in orderDetail!.tax!) {
          //     totalTax += double.tryParse(tax.amountstring ?? "0") ?? 0;
          //   }
          //   extTax.value = totalTax;
          // }
        },
        onFailure: (reason, message, validationErrors) {
          errorMessage.value = 'failed_to_load_order_details'.tr;
          commonToast(
            type: AppSnackBarType.error,
            'failed_to_load_order_details'.tr,
          );
        },
      );
    } catch (e) {
      errorMessage.value = 'failed_to_process_order_details'.tr;
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_process_order_details'.tr,
      );
      AppLog.d('❌ getOrderDetailData Error: $e');
    } finally {
      isLoadingOrderDetails.value = false;
    }
  }

  // ==================== Update Order Status ====================

  /// `P04-FL-03`. OPTIONAL: HANDLE THE SERVER'S REFUSAL YOURSELF, AND OFFER THE REMEDY.
  ///
  /// WHY A HOOK RATHER THAN A RICHER RETURN TYPE. This method answers a `bool` to two call sites in
  /// `payment_status_bottom_sheet.dart`, and widening the return type would change both plus every
  /// future caller for the benefit of one. The hook is additive: a caller that passes nothing
  /// behaves exactly as before.
  ///
  /// IT RETURNS WHETHER IT HANDLED THE REFUSAL. `true` means the caller has put the server's
  /// sentence in front of the merchant itself -- in a dialog that also offers the way to fix it --
  /// so this method skips its own toast rather than saying the same thing twice. `false` or no
  /// callback at all leaves the toast exactly where it was.
  ///
  /// IT IS NOT CALLED FOR A TRANSPORT FAILURE. A refused write and a failed request are different
  /// facts: the first has a sentence from the server that names a rule, the second has nothing to
  /// act on, and offering "record the cash collection" to a merchant whose request never arrived
  /// would be inventing a diagnosis.
  Future<bool> updateOrderStatus({
    required String productOrderId,
    required int deliveredStatus,
    required String paymentStatus,
    String? note,
    bool Function(String message)? onRefused,
  }) async {
    isUpdatingOrderStatus.value = true;
    final cleanId = productOrderId.startsWith('#')
        ? productOrderId.substring(1)
        : productOrderId;

    bool success = false;

    try {
      final result = await orderRepository.updateOrderStatus(
        productOrderId: cleanId,
        deliveredStatus: deliveredStatus,
        paymentStatus: paymentStatus,
        note: note,
      );

      await result.fold(
        onSuccess: (data) async {
          /* WS K. The backend refuses at HTTP 200, so a refusal lands HERE and not in `onFailure`. Without this the merchant got a green success toast — and, worse, the local state below was mutated as though the write had happened. */
          if (apiRefused(data)) {
            success = false;

            final String refusal = apiMessage(
              data,
              fallback: 'failed_to_update_order_status'.tr,
            );

            /* `P04-FL-03`. The caller may present the refusal itself, with the remedy beside it.
               When it does, this does not toast the same sentence a second time. */
            if (onRefused?.call(refusal) ?? false) return;

            commonToast(
              type: AppSnackBarType.error,
              refusal,
            );
            return;
          }

          success = true;

          if (orderDetail != null) {
            orderDetail!.orderStatus = deliveredStatus;
            orderDetail!.orderStatusText = _getStatusText(deliveredStatus);
          }

          resetPagination();
          await getOrderData(1);
          commonToast(
            type: AppSnackBarType.success,
            'order_status_updated_successfully'.tr,
          );
        },
        onFailure: (reason, message, validationErrors) async {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            'failed_to_update_order_status'.tr,
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_update_order_status'.tr,
      );
      AppLog.d('❌ updateOrderStatus Error: $e');
    } finally {
      isUpdatingOrderStatus.value = false;
    }

    return success;
  }

  // ==================== Fulfilment Stage (ORD-008) ====================

  /// Move one order to [stage], which must be one of `FulfilmentStage.sequence`.
  ///
  /// THE SERVER IS THE AUTHORITY AND ITS REFUSAL IS SHOWN VERBATIM. `api/admin/orders/
  /// fulfilment-stage` answers HTTP 200 with `status: 0` and one of four sentences saying WHICH
  /// rule refused -- an unrecognised stage, a skipped step, a stage the order is already in, or a
  /// closed order. So a refusal lands in `onSuccess`, exactly as `updateOrderStatus` above
  /// documents, and `apiRefused` is what tells it from a success. Without that check the merchant
  /// would get a green toast AND the local state below would be mutated as though the write had
  /// happened.
  ///
  /// THE LOCAL STATE IS UPDATED FROM THE SERVER'S OWN ANSWER, not from the requested stage. The
  /// response carries `fulfilment_stage` and the two timestamps as the store of record holds them
  /// after the write, so reading them back is what keeps the screen honest if the server ever
  /// lands somewhere other than where it was asked to.
  ///
  /// `order_status` IS DELIBERATELY NOT TOUCHED. The endpoint never writes `orders`, and it says so
  /// on the wire; re-reading `orderStatus` from the response would be the one place this workflow
  /// could accidentally start claiming the order status had moved.
  Future<bool> updateFulfilmentStage({
    required int orderId,
    required String stage,
    String? warehouseId,
  }) async {
    isUpdatingFulfilmentStage.value = true;
    bool success = false;

    try {
      final result = await orderRepository.updateFulfilmentStage(
        orderId: orderId,
        stage: stage,
        warehouseId: warehouseId,
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(
                data,
                fallback: 'failed_to_update_fulfilment_stage'.tr,
              ),
            );
            return;
          }

          success = true;

          if (orderDetail != null) {
            orderDetail!.fulfilmentStage =
                apiValueAt(data, ['data', 'fulfilment_stage'])?.toString() ?? stage;
            orderDetail!.fulfilmentStageLabel =
                apiValueAt(data, ['data', 'fulfilment_stage_label'])?.toString();
            orderDetail!.fulfilmentPickedAt =
                apiValueAt(data, ['data', 'fulfilment_picked_at'])?.toString();
            orderDetail!.fulfilmentPackedAt =
                apiValueAt(data, ['data', 'fulfilment_packed_at'])?.toString();
          }

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'fulfilment_stage_updated'.tr),
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          // `failureMessage` keeps the SERVER's wording for an `unauthorized` reason, which is
          // what a 403 from `OrderPolicy` is -- a staff member without `Manage Order` is told they
          // lack the right rather than that the update "failed".
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(
              reason,
              message,
              'failed_to_update_fulfilment_stage'.tr,
            ),
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_update_fulfilment_stage'.tr,
      );
      AppLog.d('❌ updateFulfilmentStage Error: $e');
    } finally {
      isUpdatingFulfilmentStage.value = false;
    }

    return success;
  }

  // ==================== COD Cash Collection (`P04-FL-03` / `J57`) ====================

  /// Record the verified cash collection for one COD order.
  ///
  /// WHAT A MERCHANT CAN DO BECAUSE OF THIS. `P04-COD-01` promoted `cod_collection_events`, which
  /// turned `CodSettlementRule`'s gate on and closed the payment-status door this app has always
  /// used. Without this method a merchant is refused the Paid transition with *"Record the cash
  /// collection before marking this order paid."* in an app that has nowhere to record one --
  /// which is the locked door owner ruling `J57` refused in terms.
  ///
  /// IT RETURNS THE SERVER'S OWN OUTCOME AND NEVER ASSUMES IT. A recorded collection is not
  /// automatically a settlement: a merchant-entered COURIER collection stays **pending** until
  /// that courier confirms it through `Api\CodCourierConfirmationController`, and `J270` forbids
  /// representing that as settled. So the response's `settles` and `settlement_pending_reason`
  /// are read back from the store of record and surfaced, and [CodCollectionOutcome] fails CLOSED
  /// when it cannot read them.
  ///
  /// THE REFUSAL LANDS IN `onSuccess`, as every write on this API does: `ApiResponser::error()`
  /// answers HTTP **200** with `{status: 0}`, so `apiRefused` is what tells a refusal from a
  /// success and `apiMessage` prints the server's own sentence -- which here names the field and
  /// the rule, and is the only thing that lets a merchant fix their own entry.
  ///
  /// A POLICY DENIAL IS A 403 AND LANDS IN `onFailure`, where `failureMessage` keeps the server's
  /// wording for an `unauthorized` reason: a staff member without `Manage Order` is told they lack
  /// the right rather than that the recording "failed". **No 401 is introduced on this path** --
  /// this app force-clears its session on any 401, so one here would sign a merchant out for
  /// pressing a button they were not allowed to press.
  Future<CodCollectionOutcome?> recordCodCollection({
    required CodCollectionRequest request,
  }) async {
    isRecordingCodCollection.value = true;
    CodCollectionOutcome? outcome;

    try {
      final result = await orderRepository.recordCodCollection(request: request);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_record_cod_collection'.tr),
            );
            return;
          }

          outcome = CodCollectionOutcome.fromResponse(data);
          lastCodCollection.value = outcome;

          /// TWO SENTENCES, CHOSEN BY THE SERVER'S ANSWER AND NOT BY THE REQUEST. `J270`. A
          /// collection that settles may now be marked paid; one that does not is pending a
          /// courier's confirmation, and telling the merchant it was "recorded" alone would let
          /// them read it as settled -- which is what the ruling forbids.
          commonToast(
            type: outcome!.settles
                ? AppSnackBarType.success
                : AppSnackBarType.warning,
            outcome!.settles
                ? 'cod_collection_recorded_and_settles'.tr
                : 'cod_collection_recorded_pending'.tr,
          );
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(
              reason,
              message,
              'failed_to_record_cod_collection'.tr,
            ),
          );
        },
      );
    } catch (e) {
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_record_cod_collection'.tr,
      );
      AppLog.d('❌ recordCodCollection Error: $e');
    } finally {
      isRecordingCodCollection.value = false;
    }

    return outcome;
  }

  // ==================== Recorded Shipments (`INV-008`) ====================

  /// Record one parcel against an order: which lines, and how many units of each.
  ///
  /// THE SERVER IS THE AUTHORITY ON THE BOUND AND ITS REFUSAL IS SHOWN VERBATIM. The remaining
  /// figures this app draws its ceilings from are an AFFORDANCE: `api/admin/orders/shipment`
  /// recomputes what the order has left inside a transaction holding a row lock on the order,
  /// accounting for cancelled, returned and exchanged units, and answers HTTP 200 with `status: 0`
  /// and one of thirteen sentences saying WHICH rule refused. So a refusal lands in `onSuccess`,
  /// exactly as `updateOrderStatus` documents, and `apiRefused` is what tells it from a success.
  /// Without that check a merchant would get a green toast AND the local state below would be
  /// mutated as though a parcel had been recorded -- which is how an unshipped parcel is reported
  /// as gone.
  ///
  /// THE LOCAL STATE IS REPLACED FROM THE SERVER'S OWN ANSWER, never from the request. The response
  /// carries the whole shipping position -- the parcels, the per-line remainder and the
  /// reconciliation verdict -- as the store of record holds it AFTER the write, through the same
  /// shaper the read endpoint uses. Recomputing it here would be a second derivation that drifts
  /// the first time the server learns about a new way units leave an order.
  ///
  /// `order_status` IS DELIBERATELY NOT TOUCHED. The endpoint never writes `orders`, and it says so
  /// on the wire; re-reading `orderStatus` from the response would be the one place this workflow
  /// could accidentally start claiming the order status had moved.
  Future<bool> recordOrderShipment({required ShipmentRecordRequest request}) async {
    isRecordingShipment.value = true;
    bool success = false;

    try {
      final result = await orderRepository.recordOrderShipment(request: request);

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_record_shipment'.tr),
            );
            return;
          }

          success = true;
          _adoptShipmentPosition(data);

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'shipment_recorded'.tr),
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          // `failureMessage` keeps the SERVER's wording for an `unauthorized` reason, which is what
          // a 403 from `OrderPolicy` is -- a staff member without `Manage Order` is told they lack
          // the right rather than that the recording "failed".
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'failed_to_record_shipment'.tr),
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(type: AppSnackBarType.error, 'failed_to_record_shipment'.tr);
      AppLog.d('❌ recordOrderShipment Error: $e');
    } finally {
      isRecordingShipment.value = false;
    }

    return success;
  }

  /// Move one parcel one legal step: dispatch it, deliver it, or cancel it.
  ///
  /// THE MOVE IS A CONDITIONAL UPDATE ON THE SERVER (`where('state', $from)`), which answers
  /// *"that shipment was changed by somebody else"* when it affected no row -- so two phones cannot
  /// both move one parcel out of `draft`. This app offers only the moves
  /// `ShipmentStates.targetsFrom` permits, and the server still decides.
  ///
  /// THE WHOLE POSITION IS RE-READ FROM THE RESPONSE, not just the parcel: cancelling a parcel
  /// RELEASES its units, so the per-line remainder and the order-level fulfilment both change with
  /// the move, and a screen that updated only the state chip would offer a merchant a ceiling that
  /// was one cancellation out of date.
  Future<bool> updateOrderShipmentState({
    required int orderId,
    required int shipmentId,
    required String state,
  }) async {
    isMovingShipmentState.value = true;
    bool success = false;

    try {
      final result = await orderRepository.updateOrderShipmentState(
        orderId: orderId,
        shipmentId: shipmentId,
        state: state,
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_update_shipment'.tr),
            );
            return;
          }

          success = true;
          _adoptShipmentPosition(data);

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'shipment_updated'.tr),
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'failed_to_update_shipment'.tr),
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(type: AppSnackBarType.error, 'failed_to_update_shipment'.tr);
      AppLog.d('❌ updateOrderShipmentState Error: $e');
    } finally {
      isMovingShipmentState.value = false;
    }

    return success;
  }

  /// Replace the order on screen's shipping position with the one the SERVER just reported.
  ///
  /// ONE READER FOR BOTH WRITES, because the two endpoints answer with the same seven keys through
  /// the same server-side shaper. Two copies of this would be the place where one write started
  /// updating the remainder and the other did not.
  ///
  /// IT IS GUARDED BY `readable`, AND THAT GUARD IS THE POINT. `ShipmentPosition.fromJson` fails
  /// CLOSED: a response whose keys are missing -- an older server, a payload the driver re-decoded
  /// oddly -- parses as `unreadable` with a remainder of ZERO, and adopting that would blank a
  /// screen that had just shown the merchant real parcels. So an unreadable answer leaves what was
  /// there and the next detail refresh resolves it, rather than the write appearing to delete the
  /// order's whole shipping history.
  void _adoptShipmentPosition(dynamic data) {
    if (orderDetail == null) return;

    final payload = apiValueAt(data, ['data']);

    if (payload is! Map) return;

    final position = ShipmentPosition.fromJson(Map<String, dynamic>.from(payload));

    if (!position.readable) return;

    orderDetail!.shipments = position;
  }

  // ==================== Order Exchanges (RET-003 / RET-004) ====================

  String _lang() => Get.locale?.languageCode ?? 'en';

  /// Load the exchanges recorded against [orderId], plus whether the record form should be offered.
  ///
  /// THE WHOLE POSITION COMES FROM THE SERVER and is held in [exchangePosition] so the list and the
  /// form gate refresh together. A refused READ (a staff member without `Manage Order`, a foreign
  /// order) is surfaced as a toast and leaves the position empty, which fails closed: no form.
  Future<ExchangePosition?> loadOrderExchanges(int orderId) async {
    isLoadingExchanges.value = true;

    try {
      final result = await orderRepository.getOrderExchanges(
        orderId: orderId,
        lang: _lang(),
      );

      ExchangePosition? position;

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'exchanges_failed'.tr),
            );
            return;
          }

          final payload = apiValueAt(data, ['data']);
          if (payload is Map) {
            position = ExchangePosition.fromJson(Map<String, dynamic>.from(payload));
            exchangePosition.value = position;
          }
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'exchanges_failed'.tr),
          );
        },
      );

      return position;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'exchanges_failed'.tr);
      AppLog.d('❌ loadOrderExchanges Error: $e');
      return null;
    } finally {
      isLoadingExchanges.value = false;
    }
  }

  /// Load the return-inspection worklist for the merchant's store.
  ///
  /// THE WHOLE WORKLIST COMES FROM THE SERVER and is held in [returnWorklist]. A refused read (a
  /// staff member without `Manage Order`, an operator with no store selected, a shopper's or
  /// driver's token) is surfaced as a toast and leaves the worklist empty, which fails closed. The
  /// store is resolved server-side from the principal; nothing about the store is sent.
  Future<OrderReturnWorklist?> loadOrderReturns({
    int? returnState,
    int page = 1,
    int perPage = 25,
  }) async {
    isLoadingReturns.value = true;

    try {
      final result = await orderRepository.getOrderReturns(
        lang: _lang(),
        returnState: returnState,
        page: page,
        perPage: perPage,
      );

      OrderReturnWorklist? worklist;

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'returns_failed'.tr),
            );
            returnWorklist.value = OrderReturnWorklist.empty();
            return;
          }

          final payload = apiValueAt(data, ['data']);
          if (payload is Map) {
            worklist = OrderReturnWorklist.fromJson(Map<String, dynamic>.from(payload));
            returnWorklist.value = worklist;
          }
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'returns_failed'.tr),
          );
          returnWorklist.value = OrderReturnWorklist.empty();
        },
      );

      return worklist;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'returns_failed'.tr);
      AppLog.d('❌ loadOrderReturns Error: $e');
      returnWorklist.value = OrderReturnWorklist.empty();
      return null;
    } finally {
      isLoadingReturns.value = false;
    }
  }

  /// `ANA-002` — load the order count by status for the merchant's store.
  ///
  /// THE COUNT COMES FROM THE SERVER and is held in [statusReport]. A refused read (a staff member
  /// without `Manage Order Reports`, an operator with no store selected, a shopper's or driver's
  /// token) is surfaced as a toast and leaves the report unreadable, which fails closed. The store is
  /// resolved server-side from the principal; nothing about the store is sent. [period] is OPT-IN:
  /// null (or empty) counts all time; an `AnalyticsPeriod` key narrows the window.
  Future<OrderStatusReport?> loadOrderStatusReport({String? period}) async {
    isLoadingStatusReport.value = true;
    statusReportPeriod.value = period ?? '';

    try {
      final result = await orderRepository.getOrderStatusReport(
        lang: _lang(),
        period: period,
      );

      OrderStatusReport? report;

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'order_status_report_failed'.tr),
            );
            statusReport.value = OrderStatusReport.empty();
            return;
          }

          final payload = apiValueAt(data, ['data']);
          if (payload is Map) {
            report = OrderStatusReport.fromData(Map<String, dynamic>.from(payload));
            statusReport.value = report;
          } else {
            statusReport.value = OrderStatusReport.empty();
          }
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'order_status_report_failed'.tr),
          );
          statusReport.value = OrderStatusReport.empty();
        },
      );

      return report;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'order_status_report_failed'.tr);
      AppLog.d('❌ loadOrderStatusReport Error: $e');
      statusReport.value = OrderStatusReport.empty();
      return null;
    } finally {
      isLoadingStatusReport.value = false;
    }
  }

  /// Record one exchange, returning the recorded row on success and null on any refusal.
  ///
  /// THE ENGINE IS THE AUTHORITY. This forwards the merchant's inputs and reads back the row the
  /// server recorded -- the difference, the direction and the settlement state are the server's, not
  /// recomputed here. A refusal (`apiRefused`) shows the server's own sentence; the caller keeps the
  /// form open so the merchant can correct it. On success the position is reloaded so the new row
  /// appears in the list.
  Future<ExchangeRecord?> recordOrderExchange(ExchangeRecordRequest request) async {
    isRecordingExchange.value = true;
    ExchangeRecord? recorded;

    try {
      final result = await orderRepository.recordOrderExchange(
        request: ExchangeRecordRequest(
          orderId: request.orderId,
          productId: request.productId,
          replacementPrice: request.replacementPrice,
          variantId: request.variantId,
          replacementProductId: request.replacementProductId,
          replacementVariantId: request.replacementVariantId,
          replacementShippingCharge: request.replacementShippingCharge,
          units: request.units,
          notes: request.notes,
          lang: _lang(),
        ),
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'exchange_record_failed'.tr),
            );
            return;
          }

          final payload = apiValueAt(data, ['data']);
          if (payload is Map) {
            recorded = ExchangeRecord.fromJson(Map<String, dynamic>.from(payload));
          }

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'exchange_recorded'.tr),
          );
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'exchange_record_failed'.tr),
          );
        },
      );

      if (recorded != null) {
        await loadOrderExchanges(request.orderId);
      }

      return recorded;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'exchange_record_failed'.tr);
      AppLog.d('❌ recordOrderExchange Error: $e');
      return null;
    } finally {
      isRecordingExchange.value = false;
    }
  }

  /// `RET-002` — record one returned line's inspection verdict, returning the recorded row on success
  /// and null on any refusal.
  ///
  /// THE ENGINE IS THE AUTHORITY. This forwards the merchant's choice and reads back the row the
  /// server recorded -- whether the line may return to sale and the resulting condition are the
  /// server's answers, never recomputed here. A refusal (`apiRefused`: a staff member without
  /// `Manage Order`, another tenant's order, an unknown verdict, a line not on the order) shows the
  /// server's own sentence and records nothing. The caller reloads the worklist on a non-null return
  /// so the line's new condition appears; the store is resolved server-side from the order, nothing
  /// about it is sent.
  Future<RecordedReturnVerdict?> recordReturnInspection({
    required int orderId,
    required int productId,
    required String verdict,
    int variantId = 0,
    int? units,
    String? notes,
  }) async {
    isRecordingReturnVerdict.value = true;
    RecordedReturnVerdict? recorded;

    try {
      final result = await orderRepository.recordReturnInspection(
        orderId: orderId,
        productId: productId,
        verdict: verdict,
        variantId: variantId,
        units: units,
        notes: notes,
        lang: _lang(),
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'returns_verdict_failed'.tr),
            );
            return;
          }

          final payload = apiValueAt(data, ['data']);
          if (payload is Map) {
            recorded = RecordedReturnVerdict.fromJson(Map<String, dynamic>.from(payload));
          }

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'returns_verdict_recorded'.tr),
          );
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'returns_verdict_failed'.tr),
          );
        },
      );

      return recorded;
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'returns_verdict_failed'.tr);
      AppLog.d('❌ recordReturnInspection Error: $e');
      return null;
    } finally {
      isRecordingReturnVerdict.value = false;
    }
  }

  // ==================== Create Order Note ====================

  Future<bool> createOrderNote({
    required int orderId,
    required String noteType,
    required String note,
  }) async {
    isCreatingOrderNote.value = true;
    bool success = false;

    try {
      final result = await orderRepository.createNote(
        orderId: orderId,
        noteType: noteType,
        note: note,
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_add_order_note'.tr),
            );
            return;
          }

          success = true;
          commonToast(
            type: AppSnackBarType.success,
            'order_note_added_successfully'.tr,
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            'failed_to_add_order_note'.tr,
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(type: AppSnackBarType.error, 'failed_to_add_order_note'.tr);
      AppLog.d('❌ createOrderNote Error: $e');
    } finally {
      isCreatingOrderNote.value = false;
    }

    return success;
  }

  // ==================== Delete Order Note ====================

  Future<bool> deleteOrderNote({
    required int orderId,
    required int noteId,
  }) async {
    isDeletingOrderNote.value = true;
    bool success = false;

    try {
      final result = await orderRepository.deleteNote(
        orderId: orderId,
        noteId: noteId,
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_delete_order_note'.tr),
            );
            return;
          }

          success = true;
          commonToast(
            type: AppSnackBarType.success,
            'order_note_deleted_successfully'.tr,
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            'failed_to_delete_order_note'.tr,
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_delete_order_note'.tr,
      );
      AppLog.d('❌ deleteOrderNote Error: $e');
    } finally {
      isDeletingOrderNote.value = false;
    }

    return success;
  }

  // ==================== Update Order Note (ORD-005) ====================

  /// Correct the wording of a note the merchant typed. The server rewrites only
  /// the text — note_type is not sent — and refuses anyone but the author, so a
  /// refusal carries the server's own sentence.
  Future<bool> updateOrderNote({
    required int noteId,
    required String note,
  }) async {
    isUpdatingOrderNote.value = true;
    bool success = false;

    try {
      final result = await orderRepository.updateNote(
        noteId: noteId,
        note: note,
      );

      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_update_order_note'.tr),
            );
            return;
          }

          success = true;
          commonToast(
            type: AppSnackBarType.success,
            'order_note_updated_successfully'.tr,
          );
        },
        onFailure: (reason, message, validationErrors) {
          success = false;
          commonToast(
            type: AppSnackBarType.error,
            'failed_to_update_order_note'.tr,
          );
        },
      );
    } catch (e) {
      success = false;
      commonToast(
        type: AppSnackBarType.error,
        'failed_to_update_order_note'.tr,
      );
      AppLog.d('❌ updateOrderNote Error: $e');
    } finally {
      isUpdatingOrderNote.value = false;
    }

    return success;
  }

  // ==================== Delete Order ====================

  Future<void> deleteOrderData({required String orderId}) async {
    isDeletingOrder.value = true;

    try {
      final result = await orderRepository.deleteOrderData(orderId);

      result.fold(
        onSuccess: (data) {
          /* WS K, AND THIS IS THE WORST OF THE FOURTEEN. The line below takes the
             order off the list the merchant is looking at. For a refused delete
             that meant watching the row disappear and finding it still there on
             the next refresh — the app disagreeing with the server about whether
             an order exists. */
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_delete_order'.tr),
            );
            return;
          }

          commonToast(
            type: AppSnackBarType.success,
            'order_deleted_successfully'.tr,
          );
          orderList.removeWhere((element) => element.id.toString() == orderId);
          isDataAvailable.value = orderList.isNotEmpty;
          resetPagination();
          getOrderData(1);
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(type: AppSnackBarType.error, 'failed_to_delete_order'.tr);
        },
      );
    } catch (e) {
      commonToast(type: AppSnackBarType.error, 'failed_to_delete_order'.tr);
      AppLog.d('❌ deleteOrderData Error: $e');
    } finally {
      isDeletingOrder.value = false;
    }
  }

  void fillCustomerShippingData(CustomerData customer, List<CityModel> cities) {
    fillShippingFromCustomer(customer);

    final customerStateName = (customer.city ?? '').trim().toLowerCase();

    final matchedCity = cities.firstWhereOrNull(
      (city) => city.name.trim().toLowerCase() == customerStateName,
    );

    if (matchedCity != null) {
      selectedCityId.value = matchedCity.id.toString();
      selectedCityName.value = matchedCity.name;
    } else {
      selectedCityId.value = '';
      selectedCityName.value = customer.city ?? '';
    }
  }
}

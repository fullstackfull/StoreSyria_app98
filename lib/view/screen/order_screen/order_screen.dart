import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/helper.dart';
import 'package:store_go_app/view/widget/app_dialog.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import '../../../core/controller/delivery_boy/delivery_boy_controller.dart';
import '../../../core/model/order_model.dart';
import '../../new_widgets/delivery_boy_bottom_sheet.dart';
import '../../new_widgets/filter_tabs.dart';
import '../../new_widgets/payment_status_bottom_sheet.dart';
import '../../new_widgets/search_widget.dart';
import '../../new_widgets/shimmer.dart';
import '../../new_widgets/top_orders.dart';
import '../../widget/common_appbar_widget.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/date_filter.dart';
import 'create_order_screen.dart';
import 'order_pick_list_screen.dart';
import 'order_returns_screen.dart';
import 'order_status_report_screen.dart';
import 'order_follow_up_screen.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/utils/text_style.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen>
    with AutomaticKeepAliveClientMixin {
  final OrderController orderController = Get.find<OrderController>();

  late ScrollController scrollController;

  bool _isFirstLoad = true;

  final DeliveryBoyController deliveryBoyController =
      Get.isRegistered<DeliveryBoyController>()
      ? Get.find<DeliveryBoyController>()
      : Get.put(DeliveryBoyController());

  DateTimeRange? selectedDateRange;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();

    scrollController = ScrollController();

    scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_isFirstLoad) {
        _isFirstLoad = false;

        await Future.wait([
          _fetchInitialData(),
          orderController.getTopOrderData(),
        ]);
      }
    });
    if (deliveryBoyController.deliveryBoyList.isEmpty) {
      deliveryBoyController.getDeliveryBoysData();
    }
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();

    super.dispose();
  }

  // ============================================================
  // Scroll / Pagination
  // ============================================================

  void _onScroll() {
    if (orderController.listMode.value != OrderListMode.normal) {
      return;
    }

    if (!orderController.isScroll.value) return;
    if (!scrollController.hasClients) return;

    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200) {
      if (orderController.isLoadingMoreOrders.value) return;

      final nextPage = orderController.currantPage.value + 1;

      orderController.getOrderData(
        nextPage,
        deliveredStatus: orderController.selectedStatus.value == 0
            ? null
            : orderController.selectedStatus.value - 1,
        fromDate: selectedDateRange?.start,
        toDate: selectedDateRange?.end,
      );
    }
  }

  // ============================================================
  // Initial / Refresh Data
  // ============================================================

  Future<void> _fetchInitialData({
    int? deliveredStatus,
    bool useDateFilter = true,
  }) async {
    orderController.listMode.value = OrderListMode.normal;

    orderController.currantPage.value = 1;
    orderController.isScroll.value = true;

    orderController.searchResults.clear();

    final hasDateFilter = useDateFilter && selectedDateRange != null;

    // لا تمسح القائمة الأصلية إذا عم نجيب date-filtered data
    if (hasDateFilter) {
      orderController.filteredOrderList.clear();
    } else {
      orderController.orderList.clear();
    }

    await orderController.getOrderData(
      1,
      deliveredStatus: deliveredStatus,
      fromDate: hasDateFilter ? selectedDateRange?.start : null,
      toDate: hasDateFilter ? selectedDateRange?.end : null,
    );
  }

  int? _assignedId(OrderData order) {
    final raw = order.deliveryBoyId?.toString().trim();
    if (raw == null || raw.isEmpty || raw == '0') return null;
    return int.tryParse(raw);
  }

  String? _deliveryBoyName(int? id) {
    if (id == null) return null;
    return deliveryBoyController.deliveryBoyList
        .firstWhereOrNull((d) => d.id?.toString() == id.toString())
        ?.name;
  }

  Future<void> _assignDelivery(OrderData order) async {
    if (orderController.isAssigningDelivery.value) return;
    final currentId = _assignedId(order);

    final picked = await DeliveryBoyPickerBottomSheet.show(
      context,
      selectedId: currentId,
    );
    if (picked?.id == null || picked!.id == currentId) return;

    final ok = await orderController.assignOrderToDelivery(
      deliveryBoyId: picked.id.toString(),
      orderId: order.id.toString(),
    );
    if (ok) {
      order.deliveryBoyId = picked.id.toString();
      orderController.orderList.refresh();
      orderController.filteredOrderList.refresh();
      orderController.searchResults.refresh();
    }
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },
      child: Scaffold(
        appBar: simpleAppBar(
          title: "orders".tr,
          isBold: true,
          // P2-04-10 / P2-07-13. HIDDEN AND REFUSED, not one or the other.
          //
          // `api/admin/createOrderViaApi` had NO permission check at all — tenancy was its only
          // control — so a staff member with no order permission could create a real order with
          // a real price and payment status. It refuses with 403 now. Hiding the button is the
          // other half: without it that employee fills the entire form and is turned away at
          // submit, which is the "offered but refused" shape this requirement exists to end.
          //
          // `mayOffer`, not `may`: a client shipped ahead of its backend receives no permission
          // list, and gating strictly would hide order creation from merchants against a server
          // that does not gate it. The server is the control; this is the courtesy.
          label: MerchantPermissions.current.mayOffer(Permissions.manageOrder)
              ? "new_order".tr
              : null,
          onNewLabelTap: () {
            Get.to(() => const CreateOrderScreen());
          },
          // RET-002 — the return-inspection worklist. Offered (not strictly gated) on the same
          // `Manage Order` permission its server door requires; the server is the control. The
          // worklist is store-level, so it is an app-bar entry rather than a per-order one.
          actions: <Widget>[
            // ORD-009 — the "needs follow-up" centre, offered on `Manage Order` (the same permission
            // its server door requires; the server is the control). Store-level, so it is an app-bar
            // entry rather than a per-order one.
            if (MerchantPermissions.current.mayOffer(Permissions.manageOrder))
              IconButton(
                key: const Key('orders-follow-up-entry'),
                tooltip: "order_follow_up_entry".tr,
                icon: const Icon(Icons.flag_outlined),
                color: AppColor.themeNavyBlueColor,
                onPressed: () => Get.to(() => const OrderFollowUpScreen()),
              ),
            // RET-002 — the return-inspection worklist, offered on `Manage Order`.
            if (MerchantPermissions.current.mayOffer(Permissions.manageOrder))
              IconButton(
                key: const Key('orders-returns-entry'),
                tooltip: "returns_entry".tr,
                icon: const Icon(Icons.assignment_return_outlined),
                color: AppColor.themeNavyBlueColor,
                onPressed: () => Get.to(() => const OrderReturnsScreen()),
              ),
            // ANA-002 — the order-status count report, offered on `Manage Order Reports` (its own
            // server permission, not `Manage Order`); the server is the control. Store-level, so it is
            // an app-bar entry rather than a per-order one.
            if (MerchantPermissions.current.mayOffer(Permissions.manageOrderReports))
              IconButton(
                key: const Key('orders-status-report-entry'),
                tooltip: "order_status_report_entry".tr,
                icon: const Icon(Icons.bar_chart_outlined),
                color: AppColor.themeNavyBlueColor,
                onPressed: () => Get.to(() => const OrderStatusReportScreen()),
              ),
          ],
        ),
        backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cLight,
        /// THE HEADER IS INSIDE THE SCROLL VIEW, NOT ABOVE IT.
        ///
        /// The status tabs and the search field used to be fixed children above
        /// `Expanded(list)`, and `Scaffold` shrinks its body by `MediaQuery.viewInsets.bottom`.
        /// This screen's keyboard is not hypothetical -- it is the search field in that very
        /// header. MEASURED at 320x568 with a 300dp keyboard: the column had 174.1dp and the
        /// tabs-plus-search took 127.0 at the default text size, 134.0 at 1.3 and 149.0 at 2.0,
        /// so the RESULTS of the query being typed were left 47.1, 40.1 and **25.1dp** against a
        /// 151.2dp order card -- less than the 45.9dp "all orders" header that precedes them.
        /// Nothing overflowed, so no exception and no status check could have found it.
        ///
        /// With the header as a `SliverToBoxAdapter` the fixed part of the body is 0dp and the
        /// merchant can scroll the tabs and the field away to read what they searched for.
        ///
        /// ONE `RefreshIndicator`, where each state used to carry its own; it now covers the
        /// header too. `scrollController` -- which drives `_onScroll` pagination -- moves to the
        /// `CustomScrollView` and so is attached in every state, not only the loaded one.
        body: RefreshIndicator(
          backgroundColor: Colors.white,
          onRefresh: _refreshOrders,
          child: CustomScrollView(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    // ==================================================
                    // STATUS TABS
                    // ==================================================

                    Obx(() {
                      return orderStatusTabsWidget(
                        context: context,
                        selectedIndex: orderController.selectedStatus.value,
                        onChanged: (index) {
                          orderController.selectedStatus.value = index;

                          setState(() {
                            selectedDateRange = null;
                          });

                          if (index == 0) {
                            _fetchInitialData(
                              deliveredStatus: null,
                              useDateFilter: false,
                            );
                          } else {
                            _fetchInitialData(
                              deliveredStatus: index - 1,
                              useDateFilter: false,
                            );
                          }
                        },
                      );
                    }),

                    verticalSpace(16.h),

                    // ==================================================
                    // SEARCH
                    // ==================================================
                    SizedBox(
                      width: double.infinity,
                      child: SearchRowWidget(
                        context: context,
                        controller: orderController.searchController,
                        hint: 'search'.tr,
                        onChanged: (value) {
                          if (value.trim().length >= 3) {
                            setState(() {
                              selectedDateRange = null;
                            });
                          }
                          orderController.onOrderSearchChanged(value);
                        },
                        onClear: () {
                          orderController.clearOrderSearch();
                        },
                      ),
                    ),

                    // `ORD-008` -- THE WAREHOUSE WAVE.
                    //
                    // FOUR SIBLING ORDER DOCUMENTS SHIP ON THE WEB -- the invoice, the shipping
                    // label, the per-order packing list and this wave -- AND THIS APP HAD ONLY THE
                    // INVOICE. `order.pick_list` is a web GET returning a Blade keyed on
                    // `?orders[]=`, so a merchant standing in their own warehouse holding a phone
                    // had no way to see which SKUs a batch of orders needs.
                    //
                    // THE SELECTION IS THE FILTER, AND THAT IS A DECISION RATHER THAN A SHORTCUT.
                    // The web board carries a checkbox per row; this takes the orders the merchant
                    // has ALREADY narrowed to with the status tabs, the search field and the date
                    // filter directly above it. A warehouse wave is "pick everything that is
                    // processing", which is exactly what those controls express -- and a
                    // multi-select mode layered onto this screen would be a second selection state
                    // beside three filters that already answer the same question.
                    //
                    // THE CEILING IS NOT ENFORCED HERE. `PickList::MAX_ORDERS` travels back on
                    // every answer and the screen prints both it and the server's `refused` count,
                    // so a merchant whose filter holds more orders than one wave allows is TOLD
                    // the number rather than handed a silently short list. A client-side cap would
                    // be a second copy of the server's limit, and the copy is the one that drifts.
                    Obx(() {
                      final visible = orderController.listMode.value ==
                              OrderListMode.search
                          ? orderController.searchResults
                          : selectedDateRange != null
                              ? orderController.filteredOrderList
                              : orderController.orderList;

                      final ids = visible
                          .map((o) => o.id ?? 0)
                          .where((id) => id > 0)
                          .toList(growable: false);

                      // NOTHING TO PICK FROM MEANS NO CONTROL. An empty wave would answer
                      // "Choose at least one order to pick." -- a true sentence that tells a
                      // merchant nothing they did not already know from an empty list.
                      if (ids.isEmpty) return const SizedBox.shrink();

                      // `mayOffer`, NOT `may`: a client shipped ahead of its backend receives no
                      // permission list, and gating strictly would hide the wave from merchants
                      // against a server that does not gate it. The server is the control -- the
                      // door asks `Show Order`, operator first -- and this is the courtesy, which
                      // is the same reasoning the `new_order` label above records.
                      if (!MerchantPermissions.current
                          .mayOffer(Permissions.showOrder)) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: EdgeInsetsDirectional.only(bottom: 16.h),
                        child: _pickListRow(isDark, ids),
                      );
                    }),

                    // ==================================================
                    // ORDERS
                    // ==================================================
                    ],
                  ),
                ),
              ),

              // Every branch below returns a SLIVER; a box widget here is a runtime error in
              // `RenderViewport`, not a layout oddity.
              Obx(() {
                  final isSearchMode =
                      orderController.listMode.value == OrderListMode.search;

                  final orderList = isSearchMode
                      ? orderController.searchResults
                      : selectedDateRange != null
                      ? orderController.filteredOrderList
                      : orderController.orderList;

                  final topOrders = orderController.topOrderList;

                  final isLoadingOrders = orderController.isLoadingOrders.value;

                  final isSearchingOrders =
                      orderController.isSearchingOrders.value;

                  final hasTopOrders = !isSearchMode && topOrders.isNotEmpty;

                  // ==================================================
                  // MAIN LOADING
                  // ==================================================

                  if ((isLoadingOrders || isSearchingOrders) &&
                      orderList.isEmpty) {
                    return const SliverFillRemaining(
                      hasScrollBody: true,
                      child: ShimmerList(
                        leading: ShimmerLeading.none,
                        lines: 3,
                      ),
                    );
                  }
                  // ==================================================
                  // ERROR
                  // ==================================================

                  if (orderController.errorMessage.isNotEmpty &&
                      orderList.isEmpty &&
                      !isLoadingOrders &&
                      !isSearchingOrders) {
                    /// `hasScrollBody: true`, AND THE FALSE FORM IS A CRASH. That form asks
                    /// its child for `getMaxIntrinsicHeight`, and `ErrorState`/`EmptyState` are
                    /// each a `CustomScrollView` of their own: measured
                    /// `RenderViewport does not support returning intrinsic dimensions` out of
                    /// `performLayout`. The nesting is unchanged from the `ListView` this
                    /// replaced; what goes is the `screenHeight * .6`, which was 340dp of
                    /// content in a 148.9dp viewport with the keyboard up.
                    return SliverFillRemaining(
                      hasScrollBody: true,
                      child: ErrorState(
                        message: orderController.errorMessage.value,
                        onRetry: () {
                          _fetchInitialData();
                        },
                      ),
                    );
                  }

                  // ==================================================
                  // EMPTY STATE
                  // ==================================================

                  if (orderList.isEmpty &&
                      !isLoadingOrders &&
                      !isSearchingOrders) {
                    return SliverFillRemaining(
                      hasScrollBody: true,
                      child: EmptyState(
                        message: "no_orders_found".tr,
                        icon: Icons.receipt_long_outlined,
                      ),
                    );
                  }

                  final itemCount =
                      (hasTopOrders ? 1 : 0) + // Top Orders
                      1 + // All Orders Header
                      orderList.length +
                      (orderController.isScroll.value ? 1 : 0);

                  return SliverList.builder(
                      itemCount: itemCount,
                      itemBuilder: (context, index) {
                        // ==================================================
                        // TOP ORDERS
                        // ==================================================

                        if (hasTopOrders && index == 0) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(bottom: 10.h),
                                child: Text(
                                  "top_orders".tr,
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColor.themeNavyBlueColor,
                                  ),
                                ),
                              ),

                              SizedBox(
                                height: 173.h,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: topOrders.length,
                                  separatorBuilder: (context, index) {
                                    return SizedBox(width: 10.w);
                                  },
                                  itemBuilder: (context, topIndex) {
                                    final order = topOrders[topIndex];

                                    return topOrderCardWidget(
                                      context: context,
                                      orderId: order.productOrderId ?? '',
                                      date: dateFormatted(
                                        date: order.orderDate ?? '',
                                        formatType: formatForDateTime(
                                          FormatType.dateTime2,
                                        ),
                                      ),
                                      maskedName:
                                          order.userName == 'Deleted Customer'
                                          ? 'deleted_customer'.tr
                                          : (order.userName?.isEmpty ?? true)
                                          ? 'no_name'.tr
                                          : order.userName ?? '',
                                      price:
                                          '${order.finalPrice} ${order.currencySymbol ?? ''}'
                                              .trim(),
                                      primaryBadgeLabel: order.deliveredStatus,
                                      secondaryBadgeLabel: order.paymentStatus,
                                      // P02-K8 / G8. The strip was the one surface left silent:
                                      // the list card below it drew the chip for the same order.
                                      orderSource: order.orderSource,
                                      onTap: () {
                                        Get.to(
                                          () => OrderDetailScreen(
                                            orderId: order.id.toString(),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                ),
                              ),

                              verticalSpace(16.h),
                            ],
                          );
                        }

                        final headerIndex = hasTopOrders ? 1 : 0;

                        if (index == headerIndex) {
                          return Padding(
                            // GAP-1080: the list's own heading sat flush at x=0 (its first glyph
                            // clipped by the surface edge, the left stroke of "All Orders" in LTR,
                            // the right edge in RTL), because `sectionHeaderWithFilterWidget` has no
                            // internal horizontal inset and the list items supply their own x=20.w
                            // gutter from inside `allOrdersListItemWidget`. Match that gutter here
                            // rather than inside the shared widget, so the products-screen call
                            // site is unaffected. Symmetric, so it is correct in LTR and RTL alike.
                            padding: EdgeInsets.only(
                              left: 20.w,
                              right: 20.w,
                              bottom: 15.h,
                            ),
                            child: sectionHeaderWithFilterWidget(
                              isFilter: true,
                              num: isSearchMode
                                  ? orderController.searchResults.length
                                  : selectedDateRange != null
                                  ? orderController.filteredOrderList.length
                                  : orderController.orderModel?.data?.total ??
                                        0,
                              context: context,
                              title: "all_orders".tr,

                              filterLabel: selectedDateRange != null
                                  ? "${dateFormatted(date: selectedDateRange!.start.toString(), formatType: formatForDateTime(FormatType.date))} - ${dateFormatted(date: selectedDateRange!.end.toString(), formatType: formatForDateTime(FormatType.date))}"
                                  : "filter_by_date".tr,

                              onFilterTap: () async {
                                if (isSearchMode) {
                                  orderController.clearOrderSearch();
                                }

                                final range = await showDateRangeBottomSheet(
                                  context: context,
                                  initialRange: selectedDateRange,
                                  onReset: () {
                                    setState(() {
                                      selectedDateRange = null;
                                    });

                                    orderController.filteredOrderList.clear();

                                    orderController.currantPage.value = 1;
                                    orderController.isScroll.value = true;
                                    orderController.isDataAvailable.value =
                                        orderController.orderList.isNotEmpty;
                                  },
                                );

                                if (range != null) {
                                  setState(() {
                                    selectedDateRange = range;
                                  });

                                  await _fetchInitialData(
                                    deliveredStatus:
                                        orderController.selectedStatus.value ==
                                            0
                                        ? null
                                        : orderController.selectedStatus.value -
                                              1,
                                  );
                                }
                              },
                            ),
                          );
                        }

                        // ==================================================
                        // ORDER LIST INDEX
                        // ==================================================

                        final orderStartIndex = hasTopOrders ? 2 : 1;
                        final listIndex = index - orderStartIndex;

                        // ==================================================
                        // PAGINATION LOADER
                        // ==================================================

                        if (listIndex == orderList.length) {
                          return Padding(
                            padding: EdgeInsets.symmetric(vertical: 20.h),
                            child: Center(
                              child: orderController.isLoadingMoreOrders.value
                                  ? CircularProgressIndicator(
                                      color: AppColor.themeNavyBlueColor,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          );
                        }

                        if (listIndex < 0 || listIndex >= orderList.length) {
                          return const SizedBox.shrink();
                        }

                        final order = orderList[listIndex];

                        return Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: allOrdersListItemWidget(
                            isAssigned: _assignedId(order) != null,
                            deliveryBoyName: _deliveryBoyName(
                              _assignedId(order),
                            ),
                            changeText3: 'assign_delivery_boy'.tr,
                            changeFun3: () => _assignDelivery(order),
                            showChangeAction: true,
                            method: order.paymentType,
                            showChangeAction2: true,
                            context: context,
                            changeText: "change_payment_status".tr,
                            changeText2: "change_order_status".tr,
                            changeFun2: () {
                              OrderStatusBottomSheet.show<OrderData>(
                                context,
                                order,

                                getOrderStatus: (model) =>
                                    model.deliveredStatus ?? 0,

                                getProductOrderId: (model) =>
                                    model.productOrderId ?? '',

                                getPaymentStatus: (model) =>
                                    model.paymentStatus ?? '',

                                setOrderStatus: (model, newStatus) {
                                  model.deliveredStatus = newStatus;
                                },

                                setOrderStatusText: (model, newStatusText) {},

                                onUpdated: () {
                                  orderController.orderList.refresh();
                                },
                              );
                            },
                            changeFun: () {
                              showPaymentStatusBottomSheet<OrderData>(
                                context,
                                order,
                                getPaymentStatus: (model) =>
                                    model.paymentStatus ?? '',
                                getProductOrderId: (model) =>
                                    model.productOrderId ?? '',
                                getDeliveredStatus: (model) =>
                                    model.deliveredStatus ?? 0,
                                setPaymentStatus: (model, newStatus) {
                                  model.paymentStatus = newStatus;
                                },
                                onUpdated: () {
                                  orderController.orderList.refresh();
                                },
                                /// `P04-FL-03` / `J57`. The numeric `orders.id` and the order's
                                /// own total, which the cash-collection remedy needs -- see
                                /// `showPaymentStatusBottomSheet`.
                                getOrderId: (model) => model.id,
                                getOrderTotal: (model) => model.finalPrice,
                              );
                            },
                            orderId: order.productOrderId ?? '',
                            date: dateFormatted(
                              date: order.orderDate!,
                              formatType: formatForDateTime(
                                FormatType.dateTime2,
                              ),
                            ),
                            maskedName: order.userName == 'Deleted Customer'
                                ? 'deleted_customer'.tr
                                : (order.userName?.isEmpty ?? true)
                                ? 'no_name'.tr
                                : order.userName ?? '',
                            price:
                                "${order.finalPrice} ${order.currencySymbol ?? ''}"
                                    .trim(),
                            secondaryBadgeLabel: "${order.paymentStatus}",
                            primaryBadgeLabel: order.deliveredStatus,
                            // P02-K8 / G8. The raw column, straight from the list response --
                            // `OrderList` serialises whole `Order` models, so it is already
                            // here. The card decides whether it names anything.
                            orderSource: order.orderSource,
                            onTap: () => Get.to(
                              () => OrderDetailScreen(
                                orderId: order.id.toString(),
                              ),
                            ),
                            viewFun: () => Get.to(
                              () => OrderDetailScreen(
                                orderId: order.id.toString(),
                              ),
                            ),
                            deleteFun: () {
                              AppDialog.showCustomDialog(
                                message: "deleteOrder",
                                lottieAsset: 'assets/lottie/delete_icon.json',
                                iconColor: AppColor.cRedText,
                                confirmColor: AppColor.cRedText,
                                context: context,
                                onConfirm: () =>
                                    orderController.deleteOrderData(
                                      orderId: order.id.toString(),
                                    ),
                              );
                            },
                          ),
                        );
                      },
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _refreshOrders() async {
    if (orderController.listMode.value == OrderListMode.search) {
      final query = orderController.searchController.text.trim();

      if (query.isNotEmpty) {
        await orderController.searchOrderData(name: query);
      }

      return;
    }

    await Future.wait([
      _fetchInitialData(
        deliveredStatus: orderController.selectedStatus.value == 0
            ? null
            : orderController.selectedStatus.value - 1,
      ),
      orderController.getTopOrderData(),
    ]);
  }

  /// THE CONTROL THAT OPENS THE WAVE, naming how many orders it covers.
  ///
  /// THE COUNT IS IN THE LABEL ON PURPOSE. The selection is the screen's own filter, so a merchant
  /// has to be able to see what they are about to pick for BEFORE opening it -- a bare "Pick list"
  /// would be a control whose scope is invisible until the next screen.
  Widget _pickListRow(bool isDark, List<int> ids) {
    return Material(
      color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.r),
        onTap: () => Get.to(() => OrderPickListScreen(orderIds: ids)),
        child: Container(
          // 48, NOT 44, AND NOT SCALED. `screen_accessibility_guidelines_test` measures the
          // SEMANTICS node against Flutter's own `Size(48, 48)` guideline in logical pixels, and it
          // caught this row at `Size(320.0, 44.0)` -- `44.h` resolves to 44.0 on the harness
          // surface, so a `ScreenUtil` height here is a target that passes on one device and fails
          // the guideline on another. `kMinInteractiveDimension` is the framework's own constant
          // and is what the check compares against.
          constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(
              color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 18.r,
                color: isDark ? DarkThemeColor.cPrimary : AppColor.blueColor,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  'pick_list_for_orders'.trParams(<String, String>{
                    'count': ids.length.toString(),
                  }),
                  style: pSemiBold14.copyWith(
                    color: isDark ? DarkThemeColor.cText : AppColor.cText,
                  ),
                ),
              ),
              // NO DIRECTION IS PINNED: a fixed `chevron_right` points the wrong way in Arabic, so
              // the glyph is chosen from the RESOLVED direction.
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left
                    : Icons.chevron_right,
                size: 20.r,
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

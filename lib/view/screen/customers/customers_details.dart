import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/routes/routes.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../../core/controller/customers/customer_controller.dart';
import '../../../core/controller/order_controller/order_controller.dart';
import '../../../core/model/customer_orders_model.dart';
import '../../new_widgets/customer_contact.dart';
import '../../new_widgets/payment_status_bottom_sheet.dart';
import '../../new_widgets/shimmer.dart';
import '../../new_widgets/top_orders.dart';
import '../../widget/app_dialog.dart';
import '../order_screen/order_detail_screen.dart';

class CustomerDetailsScreen extends StatefulWidget {
  final String customerId;
  const CustomerDetailsScreen({super.key, required this.customerId});
  @override
  State<CustomerDetailsScreen> createState() => _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends State<CustomerDetailsScreen> {
  final CustomerController customerController = Get.find<CustomerController>();
  final OrderController orderController = Get.find<OrderController>();
  late final ScrollController scrollController;
  bool _isOrdersExpanded = false;
  final GlobalKey _firstOrderKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    scrollController = ScrollController();
    scrollController.addListener(_onScroll);
    customerController.clearCustomerOrders();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      customerController.getCustomerOrdersData(customerId: widget.customerId, page: 1);
    });
  }

  void _onScroll() {
    if (!scrollController.hasClients) return;
    if (!_isOrdersExpanded) return;
    if (!customerController.isCustomerOrdersScroll.value) return;
    if (customerController.isCustomerOrdersPageLoading.value) return;
    final position = scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 250) {
      final nextPage = customerController.customerOrdersCurrentPage.value + 1;
      customerController.getCustomerOrdersData(customerId: widget.customerId, page: nextPage);
    }
  }

  Future<void> _refresh() async {
    customerController.clearCustomerOrders();
    await customerController.getCustomerOrdersData(customerId: widget.customerId, page: 1);
  }

  void _openAllOrders() {
    setState(() {
      _isOrdersExpanded = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final anchorContext = _firstOrderKey.currentContext;
      if (anchorContext != null) {
        Scrollable.ensureVisible(anchorContext, duration: const Duration(milliseconds: 300), curve: Curves.easeOut, alignment: 0.05);
      }
      if (customerController.isCustomerOrdersScroll.value && !customerController.isCustomerOrdersPageLoading.value && scrollController.hasClients && scrollController.position.maxScrollExtent - scrollController.position.pixels < 400) {
        final nextPage = customerController.customerOrdersCurrentPage.value + 1;
        customerController.getCustomerOrdersData(customerId: widget.customerId, page: nextPage);
      }
    });
  }

  void _closeAllOrders() {
    setState(() {
      _isOrdersExpanded = false;
    });
  }

  Widget _orderItem(CustomerOrder order, CustomerProfile? customer) {
    return allOrdersListItemWidget(
      showChangeAction: true,
      showChangeAction2: true,
      context: context,
      changeText: "change_payment_status".tr,
      changeText2: "change_order_status".tr,
      changeFun2: () {
        OrderStatusBottomSheet.show<CustomerOrder>(
          context,
          order,
          getOrderStatus: (model) => model.orderStatus ?? 0,
          getProductOrderId: (model) => model.orderId.toString(),
          getPaymentStatus: (model) => model.paymentStatus ?? 'unpaid'.tr,
          setOrderStatus: (model, newStatus) {
            model.orderStatus = newStatus;
          },
          setOrderStatusText: (model, newStatusText) {},
          onUpdated: () {
            orderController.orderList.refresh();
            customerController.customerOrdersList.refresh();
          },
        );
      },
      changeFun: () {
        showPaymentStatusBottomSheet<CustomerOrder>(
          context,
          order,
          getPaymentStatus: (model) => model.paymentStatus ?? 'unpaid'.tr,
          getProductOrderId: (model) => model.orderId.toString(),
          getDeliveredStatus: (model) => model.orderStatus ?? 0,
          setPaymentStatus: (model, newStatus) {
            model.paymentStatus = newStatus;
          },
          onUpdated: () {
            orderController.orderList.refresh();
            customerController.customerOrdersList.refresh();
          },
          /// `P04-FL-03` / `J57`. Wired here too, so a merchant working from a CUSTOMER's order
          /// list is not the one surface where a refused COD settlement is a dead end.
          getOrderId: (model) => model.id,
          getOrderTotal: (model) => model.finalPrice,
        );
      },
      orderId: order.orderId.toString(),
      date: "",
      maskedName: customer?.name ?? "",
      /// `P02-K8` / parity gap `G8`. This call site passed nothing, which draws the same as null:
      /// the card has carried the chip since G8's list limb closed, and a customer's order
      /// history was simply never handed the value. It is the server's `order_source`, from the
      /// same `Order::order_detail()` payload the order DETAIL screen reads, so one additive key
      /// lights both surfaces and neither can show a source the other hides.
      orderSource: order.orderSource,
      price: "${order.finalPrice} ${orderController.currencySymbol.value}",
      secondaryBadgeLabel: order.paymentStatus,
      primaryBadgeLabel: 0,
      onTap: () {
        Get.to(() => OrderDetailScreen(orderId: order.id.toString()));
      },
      viewFun: () {
        Get.to(() => OrderDetailScreen(orderId: order.id.toString()));
      },
      deleteFun: () {
        AppDialog.showCustomDialog(
          message: "delete_order".tr,
          lottieAsset: 'assets/lottie/delete_icon.json',
          iconColor: AppColor.cRedText,
          confirmColor: AppColor.cRedText,
          context: context,
          onConfirm: () async {
            await orderController.deleteOrderData(orderId: order.id.toString());
            customerController.customerOrdersList.removeWhere((item) => item.id == order.id);
            customerController.customerOrdersList.refresh();
          },
        );
      },
    );
  }

  bool _hasValue(String? value) {
    return value != null && value.trim().isNotEmpty;
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? DarkThemeColor.cBackGround : const Color(0xFFF5F6F8);
    return Scaffold(
      appBar: simpleAppBar(
        isBack: true,
        isBold: false,
        title: 'customer_details'.tr,
        label: "new_order".tr,
        onNewLabelTap: () {
          Get.toNamed(AppRoutes.addOrder, arguments: {
            'customerId': int.tryParse(widget.customerId),
            'isFromCustomerDetails': true,
          });
        },
      ),
      backgroundColor: bgColor,
      body: SafeArea(
        child: Obx(() {
          if (customerController.isCustomerOrdersLoading.value && customerController.customerOrdersList.isEmpty) {
            return const ShimmerDetails(sections: 2);
          }
          if (customerController.customerOrdersErrorMessage.isNotEmpty && customerController.customerOrdersList.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * .6,
                    child: Center(
                      child: ErrorState(
                        message: customerController.customerOrdersErrorMessage.value,
                        onRetry: _refresh,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          final customer = customerController.customerProfile.value;
          final hasOrders = customerController.customerOrdersList.isNotEmpty;

          if (customer == null) {
            return const ShimmerDetails(sections: 2);
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _customerHeader(customer: customer, isDark: isDark, showOrdersSection: hasOrders)),

                if (_isOrdersExpanded && hasOrders)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 0),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (context, index) {
                          final currentOrder = customerController.customerOrdersList[index];
                          return Padding(
                            key: index == 0 ? _firstOrderKey : null,
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: _orderItem(currentOrder, customer),
                          );
                        },
                        childCount: customerController.customerOrdersList.length,
                      ),
                    ),
                  ),

                if (_isOrdersExpanded && hasOrders && customerController.isCustomerOrdersScroll.value && customerController.isCustomerOrdersPageLoading.value)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 20.h),
                      child: Center(
                        child: SizedBox(width: 24.w, height: 24.w, child: CircularProgressIndicator(color: AppColor.themeNavyBlueColor, strokeWidth: 2.w)),
                      ),
                    ),
                  ),

                if (!hasOrders)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 150.h,
                      child: Center(
                        child: EmptyState(
                            message: 'no_orders_found'.tr,
                            iconSize: 50.w,
                            icon: Icons.shopping_bag_outlined),
                      ),
                    ),
                  ),

                SliverToBoxAdapter(
                    child: _personalDataSection(customer: customer, isDark: isDark)),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(20.w),
                    child: AppButton(
                      backgroundColor: AppColor.cRedText,
                      text: 'delete_Customer'.tr,
                      radius: 20.r,
                      onPressed: () {
                        AppDialog.showCustomDialog(
                          context: context,
                          title: 'delete'.tr,
                          message: 'deleteCustomer'.tr,
                          lottieAsset: 'assets/lottie/delete_icon.json',
                          confirmColor: Colors.red,
                          onConfirm: () async {
                            await customerController.deleteCustomerData(customerId: widget.customerId.toString());
                            Get.back();
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _customerHeader({required CustomerProfile customer, required bool isDark, required bool showOrdersSection}) {
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final latestOrder = customerController.customerOrdersList.isNotEmpty ? customerController.customerOrdersList.first : null;
    return Column(
      children: [
        _card(
          isDark: isDark,
          margin: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(customer.name ?? 'no_name'.tr, style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800, color: textColor), maxLines: 1, overflow: TextOverflow.ellipsis),
              SizedBox(height: 14.h),
              /// P05-08 — THE TWO FIGURES FROM THE FINANCIAL RECORD, UNDER THE PANEL'S NAMES FOR
              /// THEM: `Payments collected` and `Net retained after refunds`. The headline figure
              /// IS this customer's lifetime value -- `PHASE-05-METRIC-DEFINITIONS.md` §15.3
              /// defines it as collected payments over an unbounded window -- and the server's own
              /// `payments_collected_note` says so on screen, in the merchant's language. What it
              /// is not is a figure this client gets to name by itself; see `_ledgerGroup`.
              ///
              /// This slot printed `customer.totalSpend` under `'total_payments'.tr` -- "Total
              /// Payments" / "إجمالي المدفوعات". That is the name of a DIFFERENT figure.
              /// `total_spend` is ORDER VALUE; money actually collected is
              /// `ledger.payments_collected`, which the server has been sending and this client
              /// has been dropping. So the merchant was reading order value as money received.
              ///
              /// Nothing moved server-side: `total_spend`, its saved segments and the API key are
              /// unchanged, and it is still rendered below -- under its own name.
              ..._ledgerGroup(customer: customer, textColor: textColor, subColor: subColor),
              SizedBox(height: 18.h),
              Row(
                children: [
                  Expanded(child: _summaryStat(icon: Icons.shopping_bag_outlined, label: 'orders'.tr, value: '${customer.orders ?? customerController.customerOrdersList.length}', textColor: textColor, subColor: subColor)),
                  Expanded(flex: 2,child: _summaryStat(icon: Icons.bar_chart_rounded, label: 'order_cost_avg'.tr, value: customer.aov ?? '0', textColor: textColor, subColor: subColor)),
                ],
              ),

              /// ORDER VALUE, under its own name, with the server's own hint for it.
              /// `order_value_note` arrives in BOTH branches of `customerLedgerPayload()`, so it
              /// is here even when the two money figures are withheld.
              ..._orderValueRow(customer: customer, textColor: textColor, subColor: subColor),
            ],
          ),
        ),
        if (latestOrder != null && showOrdersSection) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 8.h),
            // P2-07 RTL: AlignmentDirectional, so an Arabic heading sits at the
            // START of the row rather than being pinned to the physical left.
            child: Align(alignment: AlignmentDirectional.centerStart, child: Text('latest_order'.tr, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: textColor))),
          ),
          if (!_isOrdersExpanded) Padding(padding: EdgeInsets.symmetric(horizontal: 20.w), child: _orderItem(latestOrder, customer)),
          // A BARE `Text` IN A `GestureDetector` IS A 20dp TARGET, AND THIS ONE OPENS THE ORDER
          // LIST. Measured at all three sizes: 113x20 at 360x800 and 101x18 at 320x568, against a
          // 48dp minimum -- the only control on this screen that reveals the rest of the
          // customer's orders. The box below GROWS the target around the same text; the outer
          // padding came down from 12 to 2 so the block as a whole gains 8dp rather than 28, and
          // `HitTestBehavior.opaque` makes the grown box answer taps that miss the glyphs.
          Padding(
            padding: EdgeInsets.symmetric(vertical: 2.h),
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _isOrdersExpanded ? _closeAllOrders : _openAllOrders,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                      minWidth: kMinInteractiveDimension),
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: Text(
                          _isOrdersExpanded ?
                          'hide_orders'.tr :
                          '${'view_all_orders'.tr} (${customerController.customerOrdersModel?.data?.pagination?.total ?? customerController.customerOrdersList.length})',
                          style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: AppColor.themeNavyBlueColor)
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _personalDataSection({required CustomerProfile customer, required bool isDark}) {
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 8.h),
          // P2-07 RTL: see the note on the 'latest_order' heading above.
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text('personal_data'.tr, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: textColor))),
        ),
        _card(
          isDark: isDark,
          margin: EdgeInsets.fromLTRB(20.w, 0, 20.w, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_hasValue(customer.name)) _dataRow(label: 'name'.tr, value: customer.name!, textColor: textColor, subColor: subColor),
              if(_hasValue(customer.defaultAddress?.stateName)) _dataRow(label: 'city'.tr, value: customer.defaultAddress!.stateName!, textColor: textColor, subColor: subColor),
              if (_hasValue(customer.defaultAddress?.address)) _dataRow(label: 'address'.tr, value: customer.defaultAddress!.address!, textColor: textColor, subColor: subColor),
              if (_hasValue(customer.mobile)) _dataRow(label: 'phone'.tr, value: customer.mobile!, textColor: textColor, subColor: subColor),
              if (_hasValue(customer.email)) _dataRow(label: 'email'.tr, value: customer.email!, textColor: textColor, subColor: subColor),
              if (_hasValue(customer.mobile) || _hasValue(customer.email)) ...[
                SizedBox(height: 14.h),
                CustomerContactActions(
                  phone: customer.mobile,
                  email: customer.email,
                  isDark: isDark,
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 8.h),
      ],
    );
  }

  Widget _card({required bool isDark, required Widget child, EdgeInsetsGeometry? margin, VoidCallback? onTap}) {
    final content = Container(
      margin: margin ?? EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: child,
    );
    if (onTap == null) return content;
    // The card's own `child` carries the words; what was missing is that some of these cards
    // open something and most do not, and nothing distinguished the two.
    return Semantics(
      button: true,
      child: InkWell(
          borderRadius: BorderRadius.circular(16.r), onTap: onTap, child: content),
    );
  }

  /// P05-08 — THE TWO LEDGER FIGURES AS A GROUP, under the panel's own heading for them.
  ///
  /// THE LABELS ARE THE WEB PANEL'S AND NOT THIS CLIENT'S, which is the 2026-12-03 change here.
  /// The collected figure was labelled `lifetime_value` -- "Lifetime value" / "القيمة الدائمة" --
  /// a name no web surface uses. That was not a shade of wording: `order_value_note`, printed a
  /// few lines below by the server, NAMES the figure that answers *what is this customer worth*
  /// by the panel's label for it ("A customer's lifetime value is the **Payments collected**
  /// figure" / "القيمة الدائمة للزبون هي رقم **المدفوعات المُحصَّلة**"), so the screen sent the
  /// merchant to read a figure whose name was nowhere on it. The figure, the key and the value
  /// are untouched; only the name is. `lifetime value` is still SAID on screen, by the server's
  /// own `payments_collected_note`, which is where the definition belongs.
  ///
  /// AND `net_retained` IS NOW RENDERED. It has shipped in the payload since `GAP-156` and this
  /// client parsed it and drew nothing, so the only money on screen was the figure that INCLUDES
  /// amounts later refunded, with no sign that a smaller net one existed. They are different
  /// metrics -- the owner instruction quoted in the web's `timeline.blade.php` is "never silently
  /// label either one as the other" -- which is why they sit under one heading with two names
  /// rather than reading as two views of one quantity.
  ///
  /// NULL IS NOT ZERO, AND THIS IS THE WHOLE POINT OF THE METHOD. `ledger.available` is false
  /// when a figure was WITHHELD -- no ledger row, or money in several currencies, which the
  /// server lists in the note and never adds together, and it is false if EITHER figure is
  /// unreadable. The slot this replaced ended in `?? '0'`, which would state "this customer paid
  /// nothing" in the most confident form the screen has. So when the figure is withheld the
  /// WORD is a neutral "Not shown" and the server's own sentence is printed under it.
  ///
  /// THE NOTE AND THE PERIOD ARE THE SERVER'S STRINGS, never translated here: they are composed
  /// per customer and name the other currencies and the amounts involved, so there is no fixed
  /// string to put in `ar.dart` and a client-side copy would be a second, drifting statement of
  /// a rule that already exists once. `ar`/`en` carry only the LABELS.
  List<Widget> _ledgerGroup({
    required CustomerProfile customer,
    required Color textColor,
    required Color subColor,
  }) {
    final ledger = customer.ledger;
    final shown = ledger.hasPaymentsCollected;

    return <Widget>[
      /// WHERE THESE TWO NUMBERS COME FROM, which is what keeps them apart from the order-value
      /// figure further down. The panel prints the same heading over the same pair.
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          'from_the_financial_record'.tr,
          style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: subColor),
        ),
      ),
      SizedBox(height: 6.h),
      Row(
        children: [
          Icon(Icons.trending_up_rounded, size: 16.sp, color: subColor),
          SizedBox(width: 6.w),
          Flexible(
            child: Text(
              'payments_collected'.tr,
              style: TextStyle(fontSize: 13.sp, color: subColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (ledger.period != null) ...[
            SizedBox(width: 6.w),
            Flexible(
              child: Text(
                ledger.period!,
                style: TextStyle(fontSize: 11.sp, color: subColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
      SizedBox(height: 4.h),
      Text(
        shown ? ledger.paymentsCollected! : 'figure_withheld'.tr,
        style: TextStyle(
          fontSize: shown ? 26.sp : 18.sp,
          fontWeight: FontWeight.w800,
          // A withheld figure is not a number and must not be dressed as one.
          color: shown ? textColor : subColor,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      if (ledger.paymentsCollectedNote != null) ...[
        SizedBox(height: 6.h),
        Text(
          ledger.paymentsCollectedNote!,
          style: TextStyle(fontSize: 11.sp, color: subColor, height: 1.45),
        ),
      ],

      /// `orders: 0` BESIDE A NON-ZERO FIGURE IS LEGITIMATE and is surfaced rather than hidden.
      /// The customer has no order of their own; the money comes from guest orders billed to
      /// their email address. A merchant who cannot see why the two numbers disagree will assume
      /// one of them is broken, so the attribution is named.
      if (ledger.explainsZeroOrders) ...[
        SizedBox(height: 8.h),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: subColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.alternate_email_rounded, size: 11.sp, color: textColor),
                SizedBox(width: 4.w),
                Flexible(
                  child: Text(
                    'attributed_by_billing_email'.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],

      /// NET RETAINED, the second figure from the same records and the smaller one whenever
      /// anything was given back. Secondary in size, not in standing: a merchant reading
      /// *collected* alone cannot tell how much of it the store still has.
      ///
      /// DRAWN ONLY WHEN THE SERVER HAS SOMETHING TO SAY ABOUT IT -- a figure, or the sentence
      /// explaining why there is none. A row that carries no `ledger` object at all (an older
      /// server, or a shape this client does not recognise) gets no retained block, because
      /// "Not shown" under a heading the server never sent would be this client inventing a
      /// refusal; the collected headline above already states, once, that the money is not
      /// available.
      if (ledger.hasNetRetained || ledger.netRetainedNote != null)
        ..._figureBlock(
          label: 'net_retained_after_refunds'.tr,
          value: ledger.hasNetRetained ? ledger.netRetained : null,
          note: ledger.netRetainedNote,
          textColor: textColor,
          subColor: subColor,
        ),
    ];
  }

  /// A secondary money figure: its name, the figure or the refusal, and the server's sentence.
  ///
  /// `value == null` IS A REFUSAL AND RENDERS AS A WORD, never as a zero -- the same rule the
  /// headline follows, in the same subdued ink, for the same reason: `0.00` would state that
  /// nothing was kept, which is not what an unreadable figure means.
  List<Widget> _figureBlock({
    required String label,
    required String? value,
    required String? note,
    required Color textColor,
    required Color subColor,
    double gap = 14,
  }) {
    final shown = value != null && value.isNotEmpty;

    return <Widget>[
      SizedBox(height: gap.h),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          label,
          style: TextStyle(fontSize: 12.sp, color: subColor),
        ),
      ),
      SizedBox(height: 2.h),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          shown ? value : 'figure_withheld'.tr,
          style: TextStyle(
            fontSize: shown ? 16.sp : 14.sp,
            fontWeight: FontWeight.w700,
            color: shown ? textColor : subColor,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      if (note != null) ...[
        SizedBox(height: 4.h),
        Text(note, style: TextStyle(fontSize: 11.sp, color: subColor, height: 1.45)),
      ],
    ];
  }

  /// P05-08 — ORDER VALUE keeps its shipped meaning, its API key and its saved segments. Only
  /// its NAME on this screen changes, from the payments wording it never earned.
  List<Widget> _orderValueRow({
    required CustomerProfile customer,
    required Color textColor,
    required Color subColor,
  }) {
    final value = customer.totalSpend;

    /// OMITTED RATHER THAN REFUSED, and that is the one way this figure differs from the two
    /// above. `total_spend` absent from the response means the server did not send it, not that
    /// something was withheld -- there is nothing to explain, so there is no "Not shown".
    if (value == null || value.isEmpty) return const <Widget>[];

    return _figureBlock(
      label: 'order_value'.tr,
      value: value,
      note: customer.ledger.orderValueNote,
      textColor: textColor,
      subColor: subColor,
      gap: 16,
    );
  }

  Widget _summaryStat({required IconData icon, required String label, required String value, required Color textColor, required Color subColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32.w,
          height: 32.w,
          margin: EdgeInsets.only(top: 2.h),
          decoration: BoxDecoration(color: AppColor.themeNavyBlueColor.withValues(alpha: .1), borderRadius: BorderRadius.circular(8.r)),
          child: Icon(icon, size: 16.sp, color: AppColor.themeNavyBlueColor),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,style: TextStyle(fontSize: 12.sp ,color: subColor), maxLines: 1, overflow: TextOverflow.ellipsis),
              SizedBox(height: 2.h),
              Text(value, style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: textColor), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dataRow({required String label, required String value, required Color textColor, required Color subColor}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 100.w, child: Text(label, style: TextStyle(fontSize: 13.sp, color: subColor))),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w700, color: textColor))),
        ],
      ),
    );
  }
}
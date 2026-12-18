import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/helper.dart';
import 'package:store_go_app/utils/store_syria_brand.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/screen/order_screen/invoice_pdf_view.dart';
import 'package:store_go_app/view/screen/order_screen/order_exchange_screen.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import '../../../core/controller/delivery_boy/delivery_boy_controller.dart';
import '../../../core/model/cod_collection.dart';
import '../../../core/model/fulfilment_stage.dart';
import '../../../core/model/return_window.dart';
import '../../../core/model/order_detail_model.dart';
import '../../../core/model/order_bundle_line.dart';
import '../../../core/model/order_customisation_line.dart';
import '../../../core/model/order_shipment.dart';
import '../../../core/model/shopper_shipment_view.dart';
import '../../../utils/plural.dart';
import '../../../core/model/order_source.dart';
import '../../new_widgets/customer_contact.dart';
import '../../new_widgets/top_orders.dart' show orderSourceChip;
import '../../new_widgets/delivery_boy_bottom_sheet.dart';
import '../../new_widgets/order_shipment_bottom_sheet.dart';
import '../../new_widgets/order_status_badge.dart';
import '../../new_widgets/payment_status_bottom_sheet.dart';
import '../../new_widgets/shimmer.dart';
import '../../widget/app_dialog.dart';
import '../../widget/common_snak_bar_widget.dart';
import '../../widget/error_empty_state.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final OrderController orderController = Get.find<OrderController>();
  final DeliveryBoyController deliveryBoyController =
  Get.isRegistered<DeliveryBoyController>()
      ? Get.find<DeliveryBoyController>()
      : Get.put(DeliveryBoyController());


  final RxnString pickedDeliveryId = RxnString();
  final RxnString pickedDeliveryName = RxnString();

  @override
  void initState() {
    super.initState();
    orderController.extTax.value = 0.0;
    WidgetsBinding.instance.addPostFrameCallback((_) => getData());
    if (deliveryBoyController.deliveryBoyList.isEmpty) {
      deliveryBoyController.getDeliveryBoysData();
    }
  }

  void getData() {
    orderController.getOrderDetailData(widget.orderId);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme
        .of(context)
        .brightness == Brightness.dark;

    final bgColor =
    isDark ? DarkThemeColor.cBackGround : const Color(0xFFF7F8FA);

    final cardBg =
    isDark ? DarkThemeColor.cCardBackground : Colors.white;

    final borderColor = isDark
        ? DarkThemeColor.cBorder
        : const Color(0xFFE8EAF0);

    final primaryText =
    isDark ? Colors.white : AppColor.cText;

    final secondaryText =
    isDark ? Colors.grey.shade400 : const Color(0xFF7B8190);

    final accentColor = AppColor.cGreenFont;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: simpleAppBar(
        title: "order_details".tr,
        isBack: true,
        label: null,
        onNewLabelTap: () {},
      ),
      body: SafeArea(
        child: Obx(() {
          if (orderController.isLoadingOrderDetails.value) {
            return const ShimmerDetails(sections: 4, rowsPerSection: 4);
          }

          if (orderController.orderNotFound.value) {
            return EmptyState(
              message: "order_not_found_desc".tr,
              icon: Icons.receipt_long_outlined,
              actionWidget: TextButton.icon(
                onPressed: () => Get.back(),
                icon: Icon(
                  Icons.arrow_back,
                  size: 24.sp,
                  color: AppColor.themeNavyBlueColor,
                ),
                label: Text(
                  "back".tr,
                  style: pSemiBold14.copyWith(fontSize: 18.sp),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColor.themeNavyBlueColor,
                  padding: EdgeInsets.symmetric(
                      horizontal: 20.w, vertical: 12.h),
                ),
              ),
            );
          }

          if (orderController.errorMessage.isNotEmpty &&
              orderController.orderDetail == null) {
            return ErrorState(
              message: orderController.errorMessage.value,
              onRetry: getData,
            );
          }

          if (orderController.orderDetail == null) {
            return EmptyState(
              message: "no_details_found".tr,
              icon: Icons.info_outline,
            );
          }

          final detail = orderController.orderDetail!;

          return RefreshIndicator(
            onRefresh: () async {
              await orderController.getOrderDetailData(widget.orderId);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16.w,
                16.h,
                16.w,
                30.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
// ─────────────────────────────
// ORDER HEADER
// ─────────────────────────────
                  _buildOrderHeader(
                    detail: detail,
                    cardBg: cardBg,
                    borderColor: borderColor,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                    accentColor: accentColor,
                    isDark: isDark,
                  ),

                  verticalSpace(14.h),

// ─────────────────────────────
// INVOICE BUTTON
// ─────────────────────────────
                  _buildInvoiceButton(
                    context: context,
                    detail: detail,
                    cardBg: cardBg,
                    borderColor: borderColor,
                    accentColor: accentColor,
                  ),

                  verticalSpace(26.h),

// ─────────────────────────────
// PRODUCTS
// ─────────────────────────────
                  _sectionTitle(
                    title: "order_items".tr,
                    icon: Icons.shopping_bag_outlined,
                    color: accentColor,
                  ),

                  verticalSpace(12.h),

                  _buildProductsCard(
                    detail: detail,
                    cardBg: cardBg,
                    borderColor: borderColor,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                    accentColor: accentColor,
                  ),

                  verticalSpace(26.h),

// ─────────────────────────────
// PAYMENT SUMMARY
// ─────────────────────────────
                  _buildPaymentSummary(
                    detail: detail,
                    accentColor: accentColor,
                  ),

                  verticalSpace(26.h),

// ─────────────────────────────
// SHIPPING & BILLING
// ─────────────────────────────
                  _sectionTitle(
                    title: "shipping_info".tr,
                    icon: Icons.local_shipping_outlined,
                    color: accentColor,
                  ),

                  verticalSpace(12.h),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: infoSectionCard(
                          title: "shipping_info".tr,
                          icon: Icons.local_shipping_outlined,
                          data: {
                            "name".tr:
                            detail.deliveryInformations?.name ?? "",
                            "phone".tr:
                            detail.deliveryInformations?.phone ?? "",
                            "city".tr:
                            detail.deliveryInformations?.city ?? "",
                            "address".tr:
                            "${detail.deliveryInformations?.state ??
                                ""} - ${detail.deliveryInformations?.country ??
                                ""}",
                          },
                          isDark: isDark,
                          secondaryText: secondaryText,
                          primaryText: primaryText,
                          accentColor: accentColor,
                          cardBg: cardBg,
                          borderColor: borderColor,
                        ),
                      ),
                      horizontalSpace(12.w),
                      Expanded(
                        child: infoSectionCard(
                          title: "billing_info".tr,
                          icon: Icons.receipt_long_outlined,
                          data: {
                            "Name":
                            detail.billingInformations?.name ?? "",
                            "Email":
                            detail.billingInformations?.email ?? "",
                            "City":
                            detail.billingInformations?.state ?? "",
                            "Address":
                            detail.billingInformations?.address ?? "",
                          },
                          isDark: isDark,
                          secondaryText: secondaryText,
                          primaryText: primaryText,
                          accentColor: accentColor,
                          cardBg: cardBg,
                          borderColor: borderColor,
                        ),
                      ),
                    ],
                  ),

                  verticalSpace(14.h),

                  CustomerContactActions(
                    phone: detail.deliveryInformations?.phone,
                    email: detail.billingInformations?.email,
                    isDark: isDark,
                  ),

                  verticalSpace(26.h),

// ─────────────────────────────
// NOTES
// ─────────────────────────────
                  _buildNotesSection(
                    context,
                    detail,
                    isDark,
                    secondaryText,
                    primaryText,
                    accentColor,
                    borderColor,
                    cardBg,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

// ═══════════════════════════════════════════
// ORDER HEADER
// ═══════════════════════════════════════════

  Widget _buildOrderHeader({
    required OrderDetailData detail,
    required Color cardBg,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    /// ORD-008, FOUND BY MEASURING RATHER THAN BY READING -- and the measurement is in
    /// `test/a11y/fulfilment_stage_tile_contrast_test.dart`, which rasterises this header.
    ///
    /// The header's four tile titles are 12sp regular in `secondaryText`, which in LIGHT mode is
    /// `#7B8190`. On the tinted tile fill that composites to `#F4FBFD`, and the pair measures
    /// **3.73:1** -- under SC 1.4.3's 4.5:1 for text this size. On the white card behind the
    /// `order_id` and summary labels it is **3.90:1**, which fails too. So the fulfilment-stage
    /// tile could not have been given a legible title without either differing from its three
    /// siblings or repairing them, and a mismatched grey beside an unreadable one is the worse of
    /// the two.
    ///
    /// `#5B6273` is the same hue family one step darker: **5.83:1** on the tile fill and
    /// **6.11:1** on the card. DARK MODE IS UNTOUCHED -- `Colors.grey.shade400` on the dark card
    /// already measures clear, and darkening a label on a dark surface would make it worse, which
    /// is the mistake `status_pill_contrast_test.dart` records a draft making with fills.
    ///
    /// SCOPED TO THIS HEADER ON PURPOSE. `secondaryText` is used by the products card, the payment
    /// summary, the address cards and the notes section too; changing it in `build` would repaint
    /// the whole screen inside a fulfilment-stage commit. Those are named, not fixed, and so is the
    /// `accentColor`-on-its-own-tint "assign" chip below -- see the contrast test's negative
    /// control for its number.
    final Color headerLabel =
        isDark ? secondaryText : const Color(0xFF5B6273);

    final serverId = (detail.deliveryBoyId ?? detail.deliveryId)?.toString().trim();    final hasServerId =
        serverId != null && serverId.isNotEmpty && serverId != '0';
    final deliveryId = pickedDeliveryId.value ?? (hasServerId ? serverId : null);
    final isAssigned = deliveryId != null;
    const unassignedColor = Color(0xFFE65100);
    final assignedId = isAssigned ? int.tryParse(deliveryId) : null;
    // Compare as strings: the id can come back as int or "6".
    final listName = deliveryBoyController.deliveryBoyList
        .firstWhereOrNull((d) => d.id?.toString() == deliveryId)
        ?.name;
    final assignedName = (listName != null && listName.trim().isNotEmpty)
        ? listName
        : pickedDeliveryName.value;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(
          color: borderColor.withValues(alpha: .75),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .045),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─────────────────────────────
          // TOP
          // ─────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentColor.withValues(alpha: .16),
                      accentColor.withValues(alpha: .06),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(15.r),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: accentColor,
                  size: 24.sp,
                ),
              ),

              horizontalSpace(12.w),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "order_id".tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: headerLabel,
                      ),
                    ),

                    SizedBox(height: 5.h),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            detail.orderId ?? "-",
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                              height: 1.25,
                              letterSpacing: .1,
                            ),
                          ),
                        ),

                        SizedBox(width: 6.w),

                        /// P2.5-A11Y -- THE COPY CONTROL HAD NO NAME and was 32dp. It is
                        /// icon-only, so a screen reader announced nothing at all beside the
                        /// order id it copies. The plate keeps its 32; the box carries the
                        /// target.
                        Semantics(
                          button: true,
                          label: 'copy_order_id'.tr,
                          child: SizedBox(
                            width: kMinInteractiveDimension,
                            height: kMinInteractiveDimension,
                            child: Center(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(
                                  text: detail.orderId ?? "",
                                ),
                              );

                              commonToast(
                                'order_id_copied'.tr,
                                type: AppSnackBarType.info,
                              );
                            },
                            borderRadius:
                            BorderRadius.circular(9.r),
                            child: Container(
                              width: 32.w,
                              height: 32.w,
                              decoration: BoxDecoration(
                                color:
                                accentColor.withValues(alpha: .08),
                                borderRadius:
                                BorderRadius.circular(9.r),
                                border: Border.all(
                                  color:
                                  accentColor.withValues(alpha: .12),
                                ),
                              ),
                              child: Icon(
                                Icons.copy_rounded,
                                size: 16.sp,
                                color: accentColor,
                              ),
                            ),
                          ),
                        ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    /* `P02-K8` / parity gap `G8` -- WHICH PATH CREATED THIS ORDER, on the DETAIL
                       screen. The merchant web names it on both its order board and its order
                       page; this app named it on the list and nowhere else, so the same fact
                       appeared and disappeared as the merchant moved one tap deeper.

                       THE SAME CHIP AS THE LIST CARD'S, not a lookalike. `orderSourceChip` carries
                       the measured contrast pair (14.10:1 light, 11.25:1 dark) and the vocabulary
                       comes from `OrderSource.labelFor`, which is the server's own naming rule --
                       so the two surfaces cannot drift into two words for one thing.

                       AN ABSENT SOURCE COSTS NOTHING: no chip, no spacing, nothing. That covers
                       an order older than the column AND a server that does not send the key yet,
                       which is the same rendering and deliberately so. The server defines no
                       `SOURCE_UNKNOWN`, and a chip reading "Unknown" would present an absence as
                       a record. */
                    if (OrderSource.labelFor(detail.orderSource) != null) ...[
                      SizedBox(height: 7.h),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: orderSourceChip(
                          label: OrderSource.labelFor(detail.orderSource)!,
                          ink: primaryText,
                          tint: secondaryText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: 16.h),

          // ─────────────────────────────
          // ORDER STATUS
          // ─────────────────────────────
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 12.w,
              vertical: 10.h,
            ),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: .045),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: accentColor.withValues(alpha: .09),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.local_shipping_outlined,
                    size: 16.sp,
                    color: accentColor,
                  ),
                ),

                SizedBox(width: 9.w),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        "delivery_status".tr,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: headerLabel,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        // TRANSLATED CLIENT-SIDE, from the integer, not printed from the
                        // server's string. `order_status_text` arrives already rendered in
                        // whatever locale the API resolved -- and the admin API does NOT run
                        // `SetLocate` (bootstrap/app.php:36 appends it to the `web` group only),
                        // so it is the application default rather than this merchant's language.
                        // An Arabic merchant therefore read `Pending` on an otherwise Arabic
                        // screen. `getOrderLabel` maps the integer the same response already
                        // carries, which is locale-independent by construction.
                        StatusBadgeHelper.getOrderLabel(detail.orderStatus ?? 0),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),

                CommonStatusBadge(
                  type: StatusBadgeType.order,
                  orderStatus: detail.orderStatus,
                  // `customLabel` SHORT-CIRCUITS the badge's own translation
                  // (order_status_badge.dart:470), so passing the server's string here defeated
                  // `getOrderLabel` entirely. Omitted so the badge translates the integer.
                  showArrow: true,
                  onTap: () {
                    OrderStatusBottomSheet.show<OrderDetailData>(
                      context,
                      detail,
                      getOrderStatus: (model) =>
                      model.orderStatus ?? 0,
                      getProductOrderId: (model) =>
                      model.orderId ?? '',
                      getPaymentStatus: (model) =>
                      model.paymentStatus ?? 'Unpaid',
                      setOrderStatus: (model, newStatus) {
                        model.orderStatus = newStatus;
                      },
                      setOrderStatusText: (model, newStatusText) {
                        model.orderStatusText = newStatusText;
                      },
                      onUpdated: () {
                        setState(() {});
                      },
                    );
                  },
                ),
              ],
            ),
          ),

          SizedBox(height: 16.h),

          // ─────────────────────────────
          // FULFILMENT STAGE (ORD-008)
          // ─────────────────────────────
          _buildFulfilmentStageTile(
            detail: detail,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
            isDark: isDark,
          ),

          SizedBox(height: 16.h),

          // ─────────────────────────────
          // RECORDED SHIPMENTS (INV-008, owner Decision 8)
          // ─────────────────────────────
          //
          // BELOW ORD-008'S TILE AND NOT MERGED WITH IT, which is the owner's distinction made
          // visible: *"preserve existing ORD-008 functionality"* and *"use the existing fulfilment
          // architecture"*. Picked and packed are a stage the WHOLE order sits at; a shipment is a
          // parcel with its own lines, quantities, carrier and waybill. Two tiles, in the order the
          // work happens: a merchant picks, packs, and only then has something to put in a box.
          //
          // THE THREE CALLS BELOW TOOK THREE SEPARATE ARGUMENT LISTS AND THAT IS THE WHOLE POINT
          // OF WRITING THEM OUT. The conflict here put two different tile headers above ONE shared
          // tail, and this exact shape has already produced 64 analyser errors once in this file,
          // on 2026-12-05, when a blind union handed one tile the other's arguments.
          // `_buildShipmentsTile` is a Widget taking `borderColor`; `_buildCodCollectionTile` is a
          // `List<Widget>` with no `borderColor`; `_returnWindowTile` is a `List<Widget>` with no
          // `isDark` either. Nothing is shared but the names.
          _buildShipmentsTile(
            detail: detail,
            borderColor: borderColor,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
            isDark: isDark,
          ),

          // ─────────────────────────────
          // WHAT THE CUSTOMER SEES (INV-008's shopper half)
          // ─────────────────────────────
          //
          // Its own section, directly under the merchant's, because the two answer different
          // questions over different sets of parcels and a merchant on a phone call needs both.
          // Empty — and therefore invisible — on every order whose customer has nothing to see.
          ..._buildCustomerShipmentView(
            detail: detail,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
            isDark: isDark,
          ),

          SizedBox(height: 16.h),

          // ─────────────────────────────
          // CASH COLLECTION (P04-FL-03, owner Decision 5)
          // ─────────────────────────────
          ..._buildCodCollectionTile(
            detail: detail,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
            isDark: isDark,
          ),

          // ─────────────────────────────
          // RETURN WINDOW (P04-RET-02, owner Decision 10)
          // ─────────────────────────────
          //
          // RETURNS A LIST so an order with no recorded policy gains NO TILE AND NO SPACING, which
          // is the same shape `_fulfilmentStamps` uses and for the same reason. A row reading
          // "unknown" would invite a merchant to refuse a return the platform actually allows.
          ..._returnWindowTile(
            detail: detail,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
          ),

          // ─────────────────────────────
          // EXCHANGES (RET-003 / RET-004)
          // ─────────────────────────────
          //
          // A LIST, so an order with no numeric id gains NO TILE. The screen itself reads whether
          // the feature is installed and whether this caller may record one; this tile only opens
          // it, so the gate stays the server's. See order_exchange_screen.dart.
          ..._exchangeTile(
            detail: detail,
            primaryText: primaryText,
            secondaryText: headerLabel,
            accentColor: accentColor,
            isDark: isDark,
          ),

          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 12.w,
              vertical: 10.h,
            ),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: .045),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: accentColor.withValues(alpha: .09),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person,
                    size: 16.sp,
                    color: accentColor,
                  ),
                ),

                SizedBox(width: 9.w),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        "delivery_boy".tr,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: headerLabel,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        isAssigned ? (assignedName ?? '#$deliveryId') : "not_assigned".tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: isAssigned ? primaryText : unassignedColor,
                        ),
                      ),
                    ],
                  ),
                ),

                GestureDetector(
                  onTap: () async {
                    if (orderController.isAssigningDelivery.value) return;

                    final picked = await DeliveryBoyPickerBottomSheet.show(
                      context,
                      selectedId: assignedId,
                    );
                    if (picked?.id == null || picked!.id == assignedId) return;

                    final ok = await orderController.assignOrderToDelivery(
                      deliveryBoyId: picked.id.toString(),
                      orderId: detail.id.toString(),
                    );
                    if (ok) {
                      pickedDeliveryId.value = picked.id.toString();
                      pickedDeliveryName.value = picked.name;
                      getData();
                    }
                  },
                  /// P2.5-A11Y -- the delivery-assign control was a 31dp target. The chip
                  /// keeps its size; the box carries the target.
                  child: SizedBox(
                    height: kMinInteractiveDimension,
                    child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 10.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: (isAssigned ? accentColor : unassignedColor)
                          .withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: (isAssigned ? accentColor : unassignedColor)
                            .withValues(alpha: .25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAssigned ? Icons.check_circle_rounded : Icons
                              .person_add_alt_1_rounded,
                          size: 14.sp,
                          color: isAssigned ? accentColor : unassignedColor,
                        ),
                        SizedBox(width: 4.w),
                        Text(
                          isAssigned ? "assigned".tr : "assign".tr,
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                            color: isAssigned ? accentColor : unassignedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 16.h),

          // ─────────────────────────────
          // DIVIDER
          // ─────────────────────────────
          Container(
            height: 1.h,
            color: borderColor.withValues(alpha: .7),
          ),

          SizedBox(height: 14.h),

          // ─────────────────────────────
          // ORDER INFO
          // ─────────────────────────────
          Row(
            children: [
              Expanded(
                child: _headerInfoItem(
                  icon: Icons.inventory_2_outlined,
                  label: "order_items".tr,
                  value: "${detail.product?.length ?? 0}",
                  color: accentColor,
                  secondaryText: headerLabel,
                  primaryText: primaryText,
                ),
              ),

              Container(
                width: 1.w,
                height: 34.h,
                margin: EdgeInsets.symmetric(horizontal: 14.w),
                color: borderColor.withValues(alpha: .8),
              ),

              Expanded(
                child: _headerInfoItem(
                  icon: Icons.payment_outlined,
                  label: "payment".tr,
                  // TRANSLATED, not printed raw. `payment_status` is a bare English literal
                  // from the server (`DashboardController:8470` defaults it to `'Unpaid'`), so
                  // an Arabic merchant read `Pending` here. `getPaymentLabel` is the existing
                  // first-party mapper and resolves to `paid`/`unpaid`.
                  value: StatusBadgeHelper.getPaymentLabel(detail.paymentStatus),
                  color: accentColor,
                  secondaryText: headerLabel,
                  primaryText: primaryText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

// ═══════════════════════════════════════════
// FULFILMENT STAGE (ORD-008)
// ═══════════════════════════════════════════

  /// The picked/packed stage, and the controls that move it.
  ///
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  /// A SEPARATE TILE BESIDE THE DELIVERY STATUS, NOT A VALUE INSIDE IT
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  ///
  /// `orders.delivered_status` and the fulfilment stage are different dimensions, and the server
  /// never writes the former for a stage change -- so a picked order still reports `Confirmed` to
  /// every installed copy of this app, which is what it renders today for an order being prepared.
  /// Folding the stage into the status tile would make the two look like one reading, which is the
  /// confusion the whole additive design exists to avoid. The stage sheet is NOT the status sheet
  /// either: `statusIds` in `payment_status_bottom_sheet.dart` writes `delivered_status`, and these
  /// are not values of that column.
  ///
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  /// EVERYTHING DISPLAYED IS TRANSLATED FROM THE KEY, NEVER FROM THE SERVER'S STRING
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  ///
  /// `fulfilment_stage_label` arrives in the APPLICATION default language, because the admin API
  /// does not run `SetLocate` -- the same measured reason the status line above translates the
  /// integer through `getOrderLabel` instead of printing `order_status_text`. So the stable key is
  /// what `FulfilmentStage.labelFor` branches on. A REFUSAL is the one string taken verbatim from
  /// the server, in the controller: those four sentences say which rule refused, and inventing a
  /// client-side version of them would be a second copy of the state machine.
  ///
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  /// WHEN THERE ARE NO CONTROLS, THE REASON IS NAMED
  /// ─────────────────────────────────────────────────────────────────────────────────────────────
  ///
  /// A settled order (delivered, cancelled, returned) genuinely has nowhere to go, and an
  /// unrecognised stored stage is a record nobody can read. A blank tile would make those look like
  /// one fact; repo A's own card says so for the same reason. A PERMISSION refusal is deliberately
  /// NOT guessed at here -- this client holds no permission list, so the merchant presses the
  /// control and the server answers 403 with its own sentence, which `failureMessage` preserves.
  /// The picked and packed stamps, as zero, one or two rows.
  ///
  /// RETURNS A LIST so the caller can spread it: a tile for an order with nothing recorded gains
  /// no rows AND no spacing, which is what an order that was never picked should look like.
  ///
  /// THE PARSE IS GUARDED, AND THAT GUARD IS THE WHOLE REASON THIS IS A METHOD. These two keys
  /// are nullable database timestamps -- `fulfilment_stage: "not_started"` arrives with two
  /// explicit nulls, which is every order that was never picked -- and this guard returns `null`
  /// for them so the ROW is omitted rather than printed empty, which is a different question from
  /// whether the parse throws.
  ///
  /// IT USED TO BE THE ONLY THING STANDING BETWEEN A NULL STAMP AND A BLANK SCREEN. `helper.dart`'s
  /// `dateFormatted` called `DateTime.parse`, which throws `FormatException` on `''`, so the shape
  /// the rest of this screen uses for `note.createdAt`, `dateFormatted(date: x ?? '')`, took the
  /// merchant's whole order detail down for such an order. `dateFormatted` now answers `''` for an
  /// unreadable date (measured on `ProductDetailScreen`, where the same shape threw on a product
  /// with no `created_at`), so that class of crash is closed at the helper. This method is still
  /// the right thing here: `''` would print a label with nothing after it.
  /// `order_fulfilment_stamp_test.dart` drives the null and a non-date value for exactly that
  /// reason.
  List<Widget> _fulfilmentStamps({
    required OrderDetailData detail,
    required Color primaryText,
    required Color secondaryText,
  }) {
    final List<Widget> rows = <Widget>[];

    void addRow(String labelKey, String? raw) {
      final String? when = _formattedStamp(raw);

      if (when == null) return;

      rows.add(
        Padding(
          padding: EdgeInsets.only(top: 6.h),
          child: Row(
            children: [
              Text(
                '${labelKey.tr}: ',
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),
              Expanded(
                child: Text(
                  when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    addRow('picked', detail.fulfilmentPickedAt);
    addRow('packed', detail.fulfilmentPackedAt);

    return rows;
  }

  /// [raw] formatted in the merchant's language, or NULL when there is nothing to show.
  ///
  /// NULL FOR UNPARSEABLE AS WELL AS FOR ABSENT, deliberately: the two are the same thing to a
  /// merchant -- no stamp was recorded that this screen can state -- and the alternative is an
  /// exception out of `build`. The admin API serialises both keys through `?->toISOString()`, so
  /// a non-date is not a case that occurs; it is one line of defence away from the null that
  /// does.
  String? _formattedStamp(String? raw) {
    final String value = (raw ?? '').trim();

    if (value.isEmpty) return null;

    try {
      return dateFormatted(
        date: value,
        formatType: formatForDateTime(FormatType.dateTime),
      );
    } catch (_) {
      return null;
    }
  }

  /// `P04-FL-03` -- WHAT THE SERVER REALLY HAS ON RECORD FOR THIS ORDER'S CASH.
  ///
  /// OWNER-APPROVED ON 2026-12-05: *"A merchant must be able to reopen an order and see its actual
  /// recorded collection status. Distinguish pending evidence, verified collection and settlement
  /// where applicable."*
  ///
  /// WHAT IT REPLACES. Until the server grew these keys, the only thing this app knew about a
  /// recorded collection was `OrderController.lastCodCollection`, which its own docstring described
  /// as *"forgotten when the app restarts or the merchant opens another order"*. A merchant who
  /// recorded a collection and reopened the order saw nothing -- and the natural reading of nothing
  /// is that the first attempt did not take.
  ///
  /// **A LIST, NOT A WIDGET, SO A CARD ORDER GETS NO ROW AT ALL.** `isApplicable` is false for a
  /// gateway order AND for a payload from a server that does not send the keys, which is the same
  /// answer for a merchant: say nothing about cash. An empty `SizedBox` would still cost the 16.h
  /// spacer and leave a gap nobody can explain.
  ///
  /// THE LABEL IS TRANSLATED CLIENT-SIDE and `stateLabel` is not printed, which is the rule
  /// `_buildFulfilmentStageTile` already follows: the admin API does not run `SetLocate`, so the
  /// server's rendered string arrives in the application default language rather than the
  /// merchant's. The one string taken VERBATIM from the server is
  /// [CodCollectionState.settlementPendingReason], because it names which confirmation is
  /// outstanding and this app has no vocabulary for that.
  ///
  /// COLOURS ARE THE CARD'S OWN INK. `primaryText` and `secondaryText` are the pair
  /// `_buildOrderHeader` measured, so this tile inherits that measurement rather than introducing a
  /// third pair -- the 1.00:1 white-on-white defect this repository records came from a tile that
  /// chose its own.
  List<Widget> _buildCodCollectionTile({
    required OrderDetailData detail,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    final CodCollectionState? cod = detail.codCollection;

    if (cod == null || !cod.isApplicable) return const <Widget>[];

    final String? attribution =
        cod.isRecorded ? CodCollectionAttribution.labelFor(cod.collectorAttribution) : null;

    return <Widget>[
      Container(
        key: const Key('cod-collection-tile'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: accentColor.withValues(alpha: .09)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.payments_outlined,
                    size: 16.sp,
                    color: accentColor,
                  ),
                ),
                SizedBox(width: 9.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'cod_collection_status'.tr,
                        style: TextStyle(fontSize: 12.sp, color: secondaryText),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        CodCollectionStates.labelFor(cod.state),
                        key: const Key('cod-collection-state-label'),
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            /// WHO, WHEN AND HOW MUCH -- each row behind its OWN value rather than behind the
            /// state, which is the rule `_fulfilmentStamps` records: reading the state to decide
            /// which rows to draw prints an empty value for whichever one is absent.
            if (cod.collectorType != null)
              ..._codRow(
                'cod_collected_by'.tr,
                attribution == null
                    ? CodCollector.labelFor(cod.collectorType!)
                    : '${CodCollector.labelFor(cod.collectorType!)} · $attribution',
                primaryText,
                secondaryText,
              ),
            if (cod.amount != null)
              ..._codRow(
                'cod_collected_amount'.tr,
                '${detail.currencySymbol ?? ''}${cod.amount}',
                primaryText,
                secondaryText,
              ),
            if (cod.collectedAt != null)
              ..._codRow(
                'cod_collected_at'.tr,
                cod.collectedAt!,
                primaryText,
                secondaryText,
              ),

            /// THE SERVER'S OWN REASON, VERBATIM. It is the only thing that says which confirmation
            /// is outstanding, and this app has no vocabulary for the distinction.
            if (cod.settlementPendingReason != null) ...<Widget>[
              SizedBox(height: 8.h),
              Text(
                cod.settlementPendingReason!,
                key: const Key('cod-collection-pending-reason'),
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),
            ],
          ],
        ),
      ),
      SizedBox(height: 16.h),
    ];
  }

  /// One label-and-value row of the cash-collection tile.
  List<Widget> _codRow(
    String label,
    String value,
    Color primaryText,
    Color secondaryText,
  ) {
    return <Widget>[
      SizedBox(height: 8.h),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.sp, color: secondaryText),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                color: primaryText,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  /// `P04-RET-02` -- THE RETURN WINDOW, as zero or one tile. OWNER DECISION 10, 2026-12-05.
  ///
  /// *"Expose the policy consistently through the storefront, merchant interface and Flutter where
  /// applicable."* This is the Flutter limb. The storefront shows the shopper the same five states
  /// through `front_end/pages/partials/return-window.blade.php`, and the merchant web panel through
  /// `order/view.blade.php`; all three read ONE service, so they cannot answer differently about one
  /// order.
  ///
  /// RETURNS A LIST, SO `policy_not_recorded` DRAWS NOTHING. That state is every order placed
  /// before this feature existed and every order in an environment where the snapshot migration has
  /// not been run -- the server never enforces a window it did not record, because the ruling
  /// forbids retrospective denial of existing legitimate return rights. A tile saying "unknown"
  /// would misinform the merchant about a return they are obliged to accept.
  ///
  /// THE CLOSED STATE CARRIES THE STATUTORY NOTE AND IS THE ONLY STATE THAT DOES. *"Do not use the
  /// setting to remove mandatory rights relating to defective, incorrect or otherwise protected
  /// goods."* Server-side those three reasons are a CONSTANT consulted before any window, so a
  /// closed window still accepts them; a merchant reading "closed" with nothing beside it would
  /// reasonably conclude the opposite.
  ///
  /// MEANING IS CARRIED IN THE SENTENCE, NOT IN THE COLOUR. The tile reuses the measured
  /// `headerLabel`/`primaryText` pair the fulfilment tile above it uses -- whose numbers are in
  /// `_buildOrderHeader`'s own note (**5.83:1** on this tile fill in light mode, against the
  /// **3.73:1** the screen's default `secondaryText` measured there) -- and adds no new colour, so
  /// a closed window is legible in both themes and readable to somebody who cannot tell them apart.
  List<Widget> _returnWindowTile({
    required OrderDetailData detail,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
  }) {
    final String state = ReturnWindow.stateOf(detail.returnWindowState);

    if (!ReturnWindow.isWorthShowing(state)) return const <Widget>[];

    final String sentence = ReturnWindow.sentenceFor(
      state,
      daysLeft: detail.returnWindowDaysLeft,
      closesOn: detail.returnWindowClosesOn,
    );

    return <Widget>[
      Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: accentColor.withValues(alpha: .09)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.assignment_return_outlined,
                    size: 16.sp,
                    color: accentColor,
                  ),
                ),

                SizedBox(width: 9.w),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "return_window".tr,
                        style: TextStyle(fontSize: 12.sp, color: secondaryText),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        sentence,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (ReturnWindow.isEnforced(state))
              Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                  ReturnWindow.statutoryNote,
                  style: TextStyle(fontSize: 11.sp, color: secondaryText),
                ),
              ),
          ],
        ),
      ),

      SizedBox(height: 16.h),
    ];
  }

  /// `RET-003` / `RET-004` — the row that opens the exchange screen for this order.
  ///
  /// RETURNS A LIST so an order with no numeric id draws nothing — the screen is keyed on
  /// `orders.id`, which `OrderExchange::forOrder` and `record()` both require. It makes no judgement
  /// about delivery, returns or permission: those are the exchange screen's reads and the server's
  /// gate. A merchant who opens it on an order with nothing to exchange is told so there, in the
  /// server's own words, rather than being hidden a door they expected to find.
  List<Widget> _exchangeTile({
    required OrderDetailData detail,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    final int? orderId = detail.id;
    if (orderId == null) return const <Widget>[];

    final Color border = isDark ? const Color(0xFF2E4266) : AppColor.cBorder;

    return <Widget>[
      SizedBox(height: 16.h),
      InkWell(
        key: const Key('order-exchange-entry'),
        borderRadius: BorderRadius.circular(14.r),
        onTap: () => Get.to(
          () => OrderExchangeScreen(
            orderId: orderId,
            lines: detail.product ?? const <Product>[],
          ),
        ),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18263F) : Colors.white,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 30.w,
                height: 30.w,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: .09),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.swap_horiz, size: 16.sp, color: accentColor),
              ),
              SizedBox(width: 9.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'exchanges'.tr,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    Text(
                      'exchange_open_hint'.tr,
                      style: TextStyle(fontSize: 11.sp, color: secondaryText),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20.sp, color: secondaryText),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildFulfilmentStageTile({
    required OrderDetailData detail,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    final String stage = FulfilmentStage.stageOf(detail.fulfilmentStage);
    final List<String> targets =
        FulfilmentStage.targetsFrom(stage, detail.orderStatus);

    /* Read inside the enclosing `Obx` (the screen body), so a press repaints the row without a
       nested observer. */
    final bool isBusy = orderController.isUpdatingFulfilmentStage.value;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: accentColor.withValues(alpha: .09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30.w,
                height: 30.w,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: .09),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 16.sp,
                  color: accentColor,
                ),
              ),

              SizedBox(width: 9.w),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "fulfilment_stage".tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        /* `secondaryText` here IS the header's `headerLabel`: the tile is a
                           separate method and receives it under this parameter name. The contrast
                           measurement that chose the value is in `_buildOrderHeader`. */
                        color: secondaryText,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      FulfilmentStage.labelFor(stage),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          /// ORD-008, READ LIMB -- WHEN, not only WHETHER.
          ///
          /// `fulfilment_picked_at` and `fulfilment_packed_at` arrived with the first half of
          /// this slice and were parsed into fields nothing read, so a merchant could see that a
          /// parcel was packed and not when. The web panel prints both, each behind its own
          /// `! empty()` (`order/partials/fulfilment-stage.blade.php`), and spends `__('Picked')`
          /// and `__('Packed')` on the two labels -- which this app already holds in both maps
          /// from the same slice, so no new key is introduced and the maps stay symmetric.
          ///
          /// EACH ROW IS BEHIND ITS OWN STAMP, not behind the stage. A picked-but-not-packed
          /// parcel has one of the two, and reading the stage to decide which rows to draw would
          /// print an empty value for the other.
          ..._fulfilmentStamps(
            detail: detail,
            primaryText: primaryText,
            secondaryText: secondaryText,
          ),

          SizedBox(height: 10.h),

          if (targets.isEmpty)
            Text(
              FulfilmentStage.noTargetsReasonFor(stage, detail.orderStatus),
              style: TextStyle(fontSize: 11.sp, color: secondaryText),
            )
          else
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final target in targets)
                  _fulfilmentStageControl(
                    detail: detail,
                    from: stage,
                    target: target,
                    isPrimary: target == targets.first,
                    borderColor: borderColor,
                    primaryText: primaryText,
                    isDark: isDark,
                    isBusy: isBusy,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// `INV-008` — THE RECORDED SHIPMENTS OF THIS ORDER, AND WHAT IS LEFT TO SHIP.
  ///
  /// The owner's ruling asks for *"the intended merchant-facing workflow"* and for the order's
  /// fulfilment state to be derived *"from authoritative shipment transitions so the two cannot
  /// silently disagree"*. This tile is the reading half of that: every figure on it is the
  /// server's — `shipment_fulfilment`, `shipment_remaining`, each line's `remaining`, each
  /// parcel's `state` — and none of it is computed here.
  ///
  /// NOTHING IS DERIVED LOCALLY, DELIBERATELY. A phone that subtracted "shipped" from "ordered"
  /// itself would disagree with the server the moment a unit is cancelled, returned or exchanged,
  /// because the withdrawal is `max(returned, exchanged)` and an exchanged unit is a SUBSET of a
  /// returned one — arithmetic no client should hold a second copy of. `ShipmentPosition` parses
  /// and fails closed: an unreadable payload reads `unreadable` and this tile says so rather than
  /// drawing zeroes that look like a fully shipped order.
  Widget _buildShipmentsTile({
    required OrderDetailData detail,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    final ShipmentPosition position = detail.shipments;

    /* Read inside the enclosing `Obx` (the screen body), so a press repaints without a nested
       observer — the same posture as the ORD-008 tile above. */
    final bool isBusy = orderController.isMovingShipmentState.value ||
        orderController.isRecordingShipment.value;

    return Container(
      key: const Key('shipments-tile'),
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: accentColor.withValues(alpha: .09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30.w,
                height: 30.w,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: .09),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_shipping_outlined,
                  size: 16.sp,
                  color: accentColor,
                ),
              ),

              SizedBox(width: 9.w),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'shipments'.tr,
                      style: TextStyle(fontSize: 12.sp, color: secondaryText),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      position.fulfilmentLabel,
                      key: const Key('shipment-fulfilment-label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (!position.readable) ...[
            SizedBox(height: 10.h),

            /// FAILS CLOSED AND SAYS SO. An unparseable payload is not an order with nothing to
            /// ship, and a merchant told "fully shipped" by a parse failure would stop packing.
            Text(
              'shipment_record_unreadable'.tr,
              key: const Key('shipment-unreadable'),
              style: TextStyle(fontSize: 11.sp, color: secondaryText),
            ),
          ] else ...[
            SizedBox(height: 8.h),

            Text(
              '${'shipment_units_left_to_ship'.tr}: ${position.remaining}',
              key: const Key('shipment-remaining'),
              style: TextStyle(fontSize: 11.sp, color: secondaryText),
            ),

            /// THE RECONCILIATION NOTICE — the visible half of *"so the two cannot silently
            /// disagree"*.
            ///
            /// The server compares the order's own `delivered_status` against what the parcels
            /// say and sends a verdict. `agrees` prints NOTHING: a notice that fires on the happy
            /// path is one nobody reads by the second week, which is the reasoning the server's
            /// `ShipmentState::reconcile()` records for gating the "status unmoved" verdict on a
            /// DEPARTED parcel rather than on any parcel at all.
            if (position.diverges) ...[
              SizedBox(height: 8.h),
              Container(
                key: const Key('shipment-reconciliation'),
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                decoration: BoxDecoration(
                  /* `cRed` IS `#FF754C`, A CORAL — read its value, not its name. A 10% wash of
                     it is the attention tint this app already uses, and the ink above is the
                     card's own body colour, so the notice carries no contrast of its own. */
                  color: AppColor.cRed.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 15.sp,
                      /* The body ink, not the tint: a coral label on a coral wash is the
                         1.4.3 failure this repository has already measured twice. */
                      color: primaryText,
                    ),
                    SizedBox(width: 7.w),
                    Expanded(
                      child: Text(
                        position.reconciliationLabel,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (position.shipments.isEmpty) ...[
              SizedBox(height: 10.h),
              Text(
                'shipment_none_recorded_yet'.tr,
                key: const Key('shipment-none-recorded'),
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),
            ] else
              for (final parcel in position.shipments)
                _shipmentParcelRow(
                  parcel: parcel,
                  detail: detail,
                  borderColor: borderColor,
                  primaryText: primaryText,
                  secondaryText: secondaryText,
                  isDark: isDark,
                  isBusy: isBusy,
                ),

            SizedBox(height: 10.h),

            if (position.canShipMore)
              _recordShipmentControl(
                detail: detail,
                position: position,
                isDark: isDark,
                isBusy: isBusy,
              )
            else
              Text(
                'shipment_nothing_left_to_ship'.tr,
                key: const Key('shipment-nothing-left'),
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),

            SizedBox(height: 8.h),

            /// THE SEPARATION, PRINTED. The web panel carries the same sentence for the same
            /// reason: a merchant who records a parcel and finds the order still "Confirmed" will
            /// read a correct screen as a broken one.
            Text(
              'shipment_does_not_change_order_status'.tr,
              style: TextStyle(fontSize: 10.sp, color: secondaryText),
            ),
          ],
        ],
      ),
    );
  }

  /// `INV-008` — WHAT THIS ORDER'S CUSTOMER HAS BEEN TOLD, BESIDE WHAT THE MERCHANT KNOWS.
  ///
  /// The owner's ruling of 2026-12-05 asks for *"the intended merchant-facing workflow and Flutter
  /// parity where applicable"*. `App\Support\Orders\ShopperShipments` publishes the shopper's own
  /// seven keys on this same `vieworder` payload, and MEASURED on the integration head before this
  /// section existed, `customer_shipment` occurred ZERO times in this repository: the figure the
  /// customer can see was on the wire and unreachable from the phone.
  ///
  /// WHY A MERCHANT NEEDS IT AND THE TILE ABOVE IS NOT IT. The two counts are computed over
  /// different sets of parcels, by design — the merchant's over the states that COMMIT units
  /// (`draft` + `dispatched` + `delivered`), the shopper's over the states that have DEPARTED. So a
  /// merchant who has packed one of three units reads *partially shipped* while their customer's
  /// page says nothing has shipped, and both are right. Without this section the merchant taking
  /// that phone call could only contradict their own storefront.
  ///
  /// IT GATES ON THE PARCEL LIST, NEVER ON THE REMAINDER. `ShopperShipments::payloadFor()` states
  /// the trap in its own words — *"`customer_shipment_remaining` IS NOT ZERO ON AN ORDER NOBODY HAS
  /// PACKED, and a client must branch on the EMPTINESS rather than on the remainder"* — so a
  /// section keyed on `remaining == 0` would appear on every order ever placed.
  ///
  /// NOTHING IS DERIVED, AND NOTHING IS RECONCILED. Every figure is the server's and no parcel is
  /// filtered here: which parcels a shopper may see is the server's rule and a second copy of it in
  /// the client is the drift this codebase records eleven instances of. The one statement this
  /// section makes of its own is the DRAFT COUNT — a count of rows the merchant payload already
  /// carries, which says WHY the two screens differ without judging either.
  List<Widget> _buildCustomerShipmentView({
    required OrderDetailData detail,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
    required bool isDark,
  }) {
    final ShopperShipmentView view = detail.customerShipments;

    if (!view.visible) return const <Widget>[];

    final int drafts = detail.shipments.draftParcels;

    return <Widget>[
      SizedBox(height: 16.h),
      Container(
        key: const Key('customer-shipment-view'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: accentColor.withValues(alpha: .09)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.visibility_outlined,
                    size: 16.sp,
                    color: accentColor,
                  ),
                ),
                SizedBox(width: 9.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'what_the_customer_sees'.tr,
                        style: TextStyle(fontSize: 12.sp, color: secondaryText),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        view.fulfilmentLabel,
                        key: const Key('customer-shipment-fulfilment'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            /// THE SAME LABEL/VALUE ROW THIS FILE ALREADY HAS. Reused rather than copied: a second
            /// row helper drifts in padding and type scale, which is the duplication hazard this
            /// project records for figures and for scanners alike.
            ..._codRow(
              'customer_shipment_units_departed'.tr,
              '${view.shipped} / ${view.shippable}',
              primaryText,
              secondaryText,
            ),

            if (drafts > 0) ...[
              SizedBox(height: 8.h),

              /// WHY THE TWO SCREENS DISAGREE, SAID OUT LOUD. A packed box holds its units against
              /// the merchant's own bound and has not left, so the customer is not told about it
              /// yet. Printing the count is what turns a confusing difference into an explanation.
              Text(
                trPluralCount('customer_cannot_see_packed_parcels', drafts),
                key: const Key('customer-shipment-drafts'),
                style: TextStyle(fontSize: 10.sp, color: secondaryText),
              ),
            ],

            for (int i = 0; i < view.parcels.length; i++)
              ..._customerParcelRow(
                index: i,
                parcel: view.parcels[i],
                primaryText: primaryText,
                secondaryText: secondaryText,
                isDark: isDark,
              ),
          ],
        ),
      ),
    ];
  }

  /// ONE PARCEL AS THE CUSTOMER SEES IT: the reference they quote, where it has got to, and the
  /// tracking number they were given.
  ///
  /// NO CONTROLS. Every move is made on the merchant tile above, which already holds the server's
  /// adjacency and the busy state; a second set of buttons over the same parcels is two paths to one
  /// write. This is a reading surface.
  ///
  /// `warehouse_id`, `notes` and `recorded_by` are ABSENT because the server withholds them from
  /// this payload — they are not the customer's, and `notes` is free text a packer wrote for
  /// themselves. A merchant who wants them has them on the tile above.
  ///
  /// KEYED BY POSITION AND NOT BY REFERENCE, which is not a style choice: the merchant row keys on
  /// `parcel.id` and this payload deliberately carries no id, so the reference is the only candidate
  /// — and `ShopperShipments::parcel()` casts an absent one to `''`. Two such parcels would be
  /// SIBLINGS holding the same `Key`, which Flutter throws on. The position is unique by
  /// construction.
  List<Widget> _customerParcelRow({
    required int index,
    required ShopperParcel parcel,
    required Color primaryText,
    required Color secondaryText,
    required bool isDark,
  }) {
    final String reference =
        parcel.reference.isEmpty ? 'shipment_reference_missing'.tr : parcel.reference;

    return <Widget>[
      SizedBox(height: 10.h),
      Container(
        key: Key('customer-shipment-parcel-$index'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: .03),
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reference,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  parcel.stateLabel,
                  key: Key('customer-shipment-state-$index'),
                  style: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                    color: secondaryText,
                  ),
                ),
              ],
            ),

            /// EACH ROW BEHIND ITS OWN VALUE and not behind the state — the rule `_fulfilmentStamps`
            /// records in this file: choosing rows from the state prints an empty value for
            /// whichever one the server did not send.
            if (parcel.units > 0)
              ..._codRow(
                'shipment_in_this_parcel'.tr,
                parcel.units.toString(),
                primaryText,
                secondaryText,
              ),
            if (parcel.carrier != null)
              ..._codRow('shipment_carrier'.tr, parcel.carrier!, primaryText, secondaryText),
            if (parcel.trackingNumber != null)
              ..._codRow(
                'shipment_tracking_number'.tr,
                parcel.trackingNumber!,
                primaryText,
                secondaryText,
              ),
            if (parcel.dispatchedAt != null)
              ..._codRow(
                'shipment_dispatched_at'.tr,
                parcel.dispatchedAt!,
                primaryText,
                secondaryText,
              ),
            if (parcel.deliveredAt != null)
              ..._codRow(
                'shipment_delivered_at'.tr,
                parcel.deliveredAt!,
                primaryText,
                secondaryText,
              ),

            if (parcel.cancelledInFlight) ...[
              SizedBox(height: 8.h),

              /// THE ONE CANCELLATION THE CUSTOMER HAS ALREADY SEEN. The server keeps the row
              /// visible rather than removing it, because the shopper has had that tracking number
              /// and the honest answer is that it is not coming and the units are back on the order.
              Text(
                'customer_shipment_cancelled_in_flight'.tr,
                key: Key('customer-shipment-cancelled-$index'),
                style: TextStyle(fontSize: 10.sp, color: secondaryText),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  /// ONE RECORDED PARCEL: what it is, where it has got to, and its own legitimate next steps.
  ///
  /// THE STEPS COME FROM THE SERVER'S MACHINE, TRANSCRIBED. `ShipmentStates` holds the same four
  /// states and the same FOUR legal moves as `App\Support\Orders\ShipmentState`, and a Dart test
  /// pins the transcription. A control this app offers that the server refuses is a round trip
  /// spent on a refusal; a control it HIDES that the server allows is a feature a merchant cannot
  /// reach. Both halves matter, so the table is copied rather than guessed — and the server is
  /// still the authority: it re-checks every move and refuses by name.
  Widget _shipmentParcelRow({
    required OrderShipment parcel,
    required OrderDetailData detail,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required bool isDark,
    required bool isBusy,
  }) {
    final List<String> targets = parcel.targets;

    return Container(
      key: Key('shipment-parcel-${parcel.id}'),
      margin: EdgeInsets.only(top: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 9.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  parcel.reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                /// `parcel.stateLabel`, not `ShipmentStates.labelFor(parcel.state)`: the
                /// resolver's own translation for a state this app knows, and the server's
                /// `state_label` for one it has never been taught. `stateOf()` normalises an
                /// unknown value to `''`, so without the fallback a new server state printed
                /// "Not recognised" while the payload carried a true sentence for it.
                parcel.stateLabel,
                key: Key('shipment-state-${parcel.id}'),
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
            ],
          ),

          if ((parcel.carrier ?? '').trim().isNotEmpty ||
              (parcel.trackingNumber ?? '').trim().isNotEmpty) ...[
            SizedBox(height: 3.h),
            Text(
              [
                if ((parcel.carrier ?? '').trim().isNotEmpty) parcel.carrier!.trim(),
                if ((parcel.trackingNumber ?? '').trim().isNotEmpty)
                  parcel.trackingNumber!.trim(),
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.sp, color: secondaryText),
            ),
          ],

          /// WHEN, NOT ONLY WHETHER — the correction ORD-008's read limb already had to make, and
          /// each row behind its OWN stamp rather than behind the state, because a cancelled
          /// parcel that was dispatched first carries two.
          for (final stamp in <List<String>>[
            <String>['shipment_dispatched_at'.tr, parcel.dispatchedAt ?? ''],
            <String>['shipment_delivered_at'.tr, parcel.deliveredAt ?? ''],
            <String>['shipment_cancelled_at'.tr, parcel.cancelledAt ?? ''],
          ])
            if (stamp[1].trim().isNotEmpty) ...[
              SizedBox(height: 3.h),
              Text(
                '${stamp[0]}: ${stamp[1]}',
                style: TextStyle(fontSize: 10.sp, color: secondaryText),
              ),
            ],

          SizedBox(height: 8.h),

          if (targets.isEmpty)
            Text(
              ShipmentStates.noTargetsReasonFor(parcel.state),
              key: Key('shipment-no-targets-${parcel.id}'),
              style: TextStyle(fontSize: 11.sp, color: secondaryText),
            )
          else
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                for (final target in targets)
                  _shipmentStateControl(
                    parcel: parcel,
                    detail: detail,
                    target: target,
                    isPrimary: target == targets.first,
                    borderColor: borderColor,
                    primaryText: primaryText,
                    isDark: isDark,
                    isBusy: isBusy,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// One control, for one legitimate shipment transition.
  ///
  /// THE SAME MEASURED BRAND PAIR AS THE ORD-008 CONTROL, and for the measured reason recorded
  /// there: `AppColor.cGreenFont` is the brand CYAN at **2.63:1 on white**, an accent and never
  /// light-mode text, so the filled control takes `StoreSyriaBrand.blue` in light and `cyanOnDark`
  /// in dark with its ink from `AppButton.labelFor()`. 44dp inside a 48dp box, the same split.
  Widget _shipmentStateControl({
    required OrderShipment parcel,
    required OrderDetailData detail,
    required String target,
    required bool isPrimary,
    required Color borderColor,
    required Color primaryText,
    required bool isDark,
    required bool isBusy,
  }) {
    final Color fill =
        isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final Color label = isPrimary ? AppButton.labelFor(fill) : primaryText;
    final String text = ShipmentStates.controlLabelFor(target);

    return Semantics(
      button: true,
      enabled: !isBusy,
      label: text,
      excludeSemantics: true,
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Center(
          child: Opacity(
            opacity: isBusy ? 0.5 : 1,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('shipment-move-${parcel.id}-$target'),
                borderRadius: BorderRadius.circular(20.r),
                onTap: isBusy
                    ? null
                    : () => _moveShipmentState(detail, parcel, target),
                child: Container(
                  constraints: BoxConstraints(minHeight: 44.h),
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isPrimary ? fill : Colors.transparent,
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: isPrimary ? fill : borderColor),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: label,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Open the record-a-parcel sheet.
  Widget _recordShipmentControl({
    required OrderDetailData detail,
    required ShipmentPosition position,
    required bool isDark,
    required bool isBusy,
  }) {
    final Color fill =
        isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final String text = 'record_a_shipment'.tr;

    return Semantics(
      button: true,
      enabled: !isBusy,
      label: text,
      excludeSemantics: true,
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Center(
          child: Opacity(
            opacity: isBusy ? 0.5 : 1,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('shipment-record-button'),
                borderRadius: BorderRadius.circular(20.r),
                onTap: isBusy ? null : () => _openShipmentSheet(detail, position),
                child: Container(
                  constraints: BoxConstraints(minHeight: 44.h),
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(color: fill),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: AppButton.labelFor(fill),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// `orders.id`, NOT `product_order_id` — the same distinction `_moveFulfilmentStage` records.
  /// `detail.orderId` is the human `SY-10427` the status endpoint keys on; both shipment endpoints
  /// key on `orders.id`, which this payload carries as `id`. A null id means the payload never
  /// parsed, so the control does nothing rather than spending a request to be told "Order not
  /// found!".
  void _openShipmentSheet(OrderDetailData detail, ShipmentPosition position) {
    final int? orderId = detail.id;

    if (orderId == null || orderId <= 0) return;

    showOrderShipmentSheet(
      context: context,
      orderId: orderId,
      position: position,
      onRecorded: () {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _moveShipmentState(
    OrderDetailData detail,
    OrderShipment parcel,
    String target,
  ) async {
    final int? orderId = detail.id;

    if (orderId == null || orderId <= 0) return;

    final bool ok = await orderController.updateOrderShipmentState(
      orderId: orderId,
      shipmentId: parcel.id,
      state: target,
    );

    if (ok && mounted) {
      setState(() {});
    }
  }

  /// One control, for one legitimate step.
  ///
  /// THE COLOURS ARE THE MEASURED BRAND PAIR, NOT THE SURROUNDING ACCENT. `AppColor.cGreenFont` is
  /// the brand CYAN (`StoreSyriaBrand.cyan`), whose own docstring records **2.63:1 on white -- an
  /// accent and a dark-surface brand, never light-mode text**, so painting a label in it on a
  /// near-white chip (which is what the "assign" control beside this one does) fails SC 1.4.3. The
  /// filled control therefore uses `StoreSyriaBrand.blue` in light and `cyanOnDark` in dark -- the
  /// two values the theme's own primary resolves to -- with its ink chosen by
  /// `AppButton.labelFor()`, the rule this repository already measured for exactly this problem
  /// (white 6.42:1 on the blue, `#14161B` 8.65:1 on the cyan). The secondary control is outlined,
  /// so its label is the card's own body ink.
  ///
  /// 44dp MINIMUM HEIGHT: WCAG 2.2 2.5.8's enhanced level and Apple's HIG floor.
  /// `kMinInteractiveDimension` is 48 and is what `tap_target_size_test.dart` holds the SHARED
  /// buttons to; these are two chips inside a header tile, so 44 is the honest target and is
  /// asserted rather than assumed.
  Widget _fulfilmentStageControl({
    required OrderDetailData detail,
    required String from,
    required String target,
    required bool isPrimary,
    required Color borderColor,
    required Color primaryText,
    required bool isDark,
    required bool isBusy,
  }) {
    final Color fill =
        isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final Color label = isPrimary ? AppButton.labelFor(fill) : primaryText;
    final String text = FulfilmentStage.controlLabelFor(from, target);

    /// P2.5-A11Y, TWO DEFECTS IN MY OWN ORD-008 CONTROL, both measured against the mounted
    /// screen and neither visible to the tests that shipped with it:
    ///
    ///   * THE NAME WAS ANNOUNCED TWICE -- `"Mark as picked\nMark as picked"` -- because this
    ///     `Semantics.label` and the `Text` below BOTH contribute. `excludeSemantics` makes the
    ///     explicit label the only one, which is why the label is kept here rather than deleted:
    ///     an explicit name survives a later change to the child.
    ///   * THE TARGET WAS 44dp, under Material's 48 (and exactly at Apple HIG's 44). The pill
    ///     keeps its 44; the box carries the target.
    return Semantics(
      button: true,
      enabled: !isBusy,
      label: text,
      excludeSemantics: true,
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Center(
      child: Opacity(
        /* The DISABLED fade band this app already uses while a write is in flight
           (`disabled_button_affordance_test.dart` pins 0.38-0.5). It is applied to the control and
           not to the tile, so the stage text beside it keeps its own contrast. */
        opacity: isBusy ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20.r),
            onTap: isBusy ? null : () => _moveFulfilmentStage(detail, target),
            child: Container(
              constraints: BoxConstraints(minHeight: 44.h),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isPrimary ? fill : Colors.transparent,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: isPrimary ? fill : borderColor,
                ),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: label,
                ),
              ),
            ),
          ),
        ),
      ),
        ),
      ),
    );
  }

  /// Ask the server to move this order to [target].
  ///
  /// THE ORDER'S NUMERIC ID, NOT `order_id`. `detail.orderId` is the human `product_order_id`
  /// (`SY-10427`) that the status endpoint keys on; the stage endpoint keys on `orders.id`, which
  /// this payload carries as `id`. A null `id` means the payload never parsed, and posting 0 would
  /// ask the server about an order that cannot exist -- so the control does nothing rather than
  /// spending a request to be told "Order not found!".
  Future<void> _moveFulfilmentStage(OrderDetailData detail, String target) async {
    final int? orderId = detail.id;

    if (orderId == null || orderId <= 0) return;

    final bool ok = await orderController.updateFulfilmentStage(
      orderId: orderId,
      stage: target,
    );

    if (ok && mounted) {
      setState(() {});
    }
  }

  Widget _headerInfoItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color secondaryText,
    required Color primaryText,
  }) {
    return Row(
      children: [
        Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(
            icon,
            size: 17.sp,
            color: color,
          ),
        ),

        SizedBox(width: 9.w),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w500,
                  color: secondaryText,
                ),
              ),

              SizedBox(height: 3.h),

              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


// ═══════════════════════════════════════════
// INVOICE BUTTON
// ═══════════════════════════════════════════

  Widget _buildInvoiceButton({
    required BuildContext context,
    required OrderDetailData detail,
    required Color cardBg,
    required Color borderColor,
    required Color accentColor,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () {
          Get.to(
                () =>
                InvoicePdfViewScreen(
                  productList: detail.product!,
                  orderDetailData: detail,
                  tax: orderController.extTax.value.toString(),
                  deliveryCharge:
                  parsePriceSafe(detail.deliveredCharge),
                  couponAmount:
                  parsePriceSafe(
                    detail.couponInfo?.discountAmount,
                  ),
                ),
          );
        },
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 16.w,
            vertical: 15.h,
          ),
          decoration: BoxDecoration(
            color: AppColor.themeNavyBlueColor,
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: AppColor.themeNavyBlueColor.withValues(alpha: .20),
                blurRadius: 18,
                spreadRadius: 0,
                offset: const Offset(0, 7),
              )
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.white,
                  size: 21.sp,
                ),
              ),
              horizontalSpace(12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "view_invoice".tr,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      "invoice".tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.white.withValues(alpha: .75),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Get.locale?.languageCode == 'ar'
                      ? Icons.arrow_back_ios_new_rounded
                      : Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 15.sp,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

// ═══════════════════════════════════════════
// PRODUCTS
// ═══════════════════════════════════════════

  Widget _buildProductsCard({
    required OrderDetailData detail,
    required Color cardBg,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required Color accentColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              16.w,
              14.h,
              16.w,
              10.h,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    "product".tr,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: secondaryText,
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    "qty".tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: secondaryText,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    "price".tr,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(
            height: 1.h,
            color: borderColor,
          ),

          ListView.separated(
            itemCount: detail.product?.length ?? 0,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (context, index) {
              final product = detail.product![index];

              final total =
                  parsePriceSafe(product.qty) *
                      parsePriceSafe(product.finalPrice);

              return _productRow(
                index: index + 1,
                name: product.name ?? "-",
                /// `J62` / `PRD-005`. What this line was bought as, joined to the order's own
                /// other lines -- which is where the member names and the BOUGHT quantities come
                /// from. Null for every line with no `bundle` key, which is every line of every
                /// order written before the feature.
                bundle: OrderBundleLine.describe(product, detail.product!),
                /// `PRD-004` / `PRICE-003`. The answers recorded on THIS line, read off the
                /// line's own `customisation` key -- never queried, and never joined to the
                /// order's other lines: after checkout the answer rows no longer say which LINE
                /// each answer came from, which is why the server snapshots them onto the line.
                customisations: OrderCustomisationLine.on(product),
                currencySymbol: orderController.currencySymbol.value,
                /// `INV-008`. WHERE THIS LINE STANDS, when there is anything to say.
                ///
                /// `index`, not `index + 1`: the shipment line's key is the stored
                /// `product_json` array key, so it is the zero-based position and not the
                /// human row number beside it. The match also checks the product id and
                /// answers null on a disagreement -- see `ShipmentPosition.standingFor`.
                standing: detail.shipments.standingFor(
                  index: index,
                  productId: product.productId,
                ),
                quantity: product.qty?.toString() ?? "0",
                price:
                '${product.finalPrice ?? "0"} ${orderController.currencySymbol
                    .value}',
                total:
                '${total.toStringAsFixed(2)} ${orderController.currencySymbol
                    .value}',
                secondaryText: secondaryText,
                primaryText: primaryText,
                accentColor: accentColor,
              );
            },
            separatorBuilder: (_, __) =>
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Divider(
                    height: 1.h,
                    color: borderColor,
                  ),
                ),
          ),
        ],
      ),
    );
  }

  /// The ink for a line standing, AND IT INTRODUCES NO COLOUR.
  ///
  /// The shipments tile directly above these rows paints every one of its own captions in either
  /// `primaryText` or `secondaryText` and uses no hue at all -- measured in this file rather than
  /// assumed -- so that is the palette decision this card has already made, and a second one here
  /// would be two vocabularies for the same kind of fact on one screen. A hue would also have to
  /// clear 4.5:1 against both card colours at 10sp, which is where small coloured captions in this
  /// app have failed before.
  ///
  /// Emphasis instead of hue: the two standings a merchant acts on read in the primary colour, and
  /// the two they do not read in the secondary one. `withdrawn` is deliberately in the quiet half
  /// with `pending` -- units nobody owes are not outstanding work, and an alarm colour on them
  /// would make a correctly-handled return look like a problem. The caption names the state in
  /// words either way, so colour carries nothing on its own.
  Color _shipmentLineInk(
    ShipmentLineTone tone,
    Color primaryText,
    Color secondaryText,
  ) {
    switch (tone) {
      case ShipmentLineTone.shipped:
      case ShipmentLineTone.partial:
        return primaryText;
      case ShipmentLineTone.pending:
      case ShipmentLineTone.withdrawn:
        return secondaryText;
    }
  }

  Widget _productRow({
    required int index,
    required String name,
    required String quantity,
    required String price,
    required String total,
    required Color secondaryText,
    required Color primaryText,
    required Color accentColor,
    ShipmentLineStanding? standing,
    DescribedBundle? bundle,
    List<CustomisationAnswer> customisations = const <CustomisationAnswer>[],
    String currencySymbol = '',
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 16.w,
        vertical: 13.h,
      ),
      child: Row(
        children: [
          Container(
            width: 26.w,
            height: 26.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              "$index",
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: accentColor,
              ),
            ),
          ),

          horizontalSpace(9.w),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),

                /// `INV-008`. ABSENT BY DEFAULT: an order with no parcel recorded and nothing
                /// withdrawn renders exactly as it did before this slice, down to the row height,
                /// because `standingFor` answers null for every one of its lines.
                /// `J62`. The badge and the sentence, above the shipping standing because
                /// "what is this line" comes before "where has it got to". Absent for every line
                /// that carries no bundle document.
                if (bundle != null) ...[
                  SizedBox(height: 4.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          OrderBundleLine.labelFor(bundle.kind),
                          key: Key('bundle-label-$index'),
                          style: TextStyle(
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    OrderBundleLine.sentenceOf(bundle),
                    key: Key('bundle-sentence-$index'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w500,
                      color: secondaryText,
                    ),
                  ),
                ],

                /// `PRD-004` / `PRICE-003`. WHAT THE MERCHANT HAS TO MAKE, AND WHAT EACH
                /// CHOICE COST — one line per recorded answer.
                ///
                /// ABSENT BY DEFAULT, down to the row height: `OrderCustomisationLine.on()`
                /// answers an empty list for every line with no `customisation` key, which is
                /// every line of every order written before 2026-12-05, every POS line, and every
                /// ordinary line of a personalised order.
                ///
                /// THE PRICE IS PRINTED BESIDE THE ANSWER THAT CAUSED IT AND IS NOT SUMMED INTO
                /// ANYTHING. The line's own price and total above already contain it; adding it
                /// again here is the double-count this screen must not perform.
                if (customisations.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  for (int answerIndex = 0;
                      answerIndex < customisations.length;
                      answerIndex++) ...[
                    if (answerIndex > 0) SizedBox(height: 2.h),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            OrderCustomisationLine.describe(
                                customisations[answerIndex]),
                            key: Key('customisation-answer-$index-$answerIndex'),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w500,
                              color: secondaryText,
                            ),
                          ),
                        ),
                        if (customisations[answerIndex].isCharged) ...[
                          horizontalSpace(4.w),
                          Text(
                            OrderCustomisationLine.priceOf(
                                customisations[answerIndex], currencySymbol),
                            key: Key(
                                'customisation-surcharge-$index-$answerIndex'),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],

                if (standing != null) ...[
                  SizedBox(height: 3.h),
                  Text(
                    standing.label,
                    key: Key('shipment-line-standing-$index'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w600,
                      color: _shipmentLineInk(standing.tone, primaryText, secondaryText),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Expanded(
            flex: 1,
            child: Text(
              quantity,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
                color: secondaryText,
              ),
            ),
          ),

          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  price,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: secondaryText,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  total,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

// ═══════════════════════════════════════════
// PAYMENT SUMMARY
// ═══════════════════════════════════════════

  Widget _buildPaymentSummary({
    required OrderDetailData detail,
    required Color accentColor,
  }) {
    return Container(
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: AppColor.themeNavyBlueColor,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppColor.themeNavyBlueColor.withValues(alpha: .15),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Colors.white,
                  size: 22.sp,
                ),
              ),
              horizontalSpace(10.w),
              Expanded(
                child: Text(
                  "payment_summary".tr,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              CommonStatusBadge(
                type: StatusBadgeType.payment,
                paymentStatus: detail.paymentStatus,
                showArrow: true,
                onTap: () {
                  showPaymentStatusBottomSheet<OrderDetailData>(
                    context,
                    detail,
                    getPaymentStatus: (model) =>
                    model.paymentStatus ?? 'Unpaid',
                    getProductOrderId: (model) =>
                    model.orderId ?? '',
                    getDeliveredStatus: (model) =>
                    model.orderStatus ?? 0,
                    setPaymentStatus: (model, newStatus) {
                      model.paymentStatus = newStatus;
                    },
                    onUpdated: () {
                      setState(() {});
                    },
                    /// `P04-FL-03` / `J57`. THE TWO THE CASH-COLLECTION REMEDY NEEDS. A COD
                    /// order refused the Paid transition can now be fixed from the refusal
                    /// itself; `getOrderId` is the NUMERIC `orders.id`, which the recording
                    /// endpoint keys on, not the human `product_order_id` above.
                    getOrderId: (model) => model.id,
                    getOrderTotal: (model) => model.finalPrice,
                  );
                },
              ),
            ],
          ),

          SizedBox(height: 18.h),

          _summaryRow(
            "sub_total".tr,
            '${detail.subTotal ?? "0"} ${orderController.currencySymbol.value}',
          ),
          _summaryRow(
            "shipping".tr,
            '${detail.deliveredCharge ?? "0"} ${orderController.currencySymbol
                .value}',
          ),
          _summaryRow(
            "tax".tr,
            '${detail.taxPrice ?? "0"} ${orderController.currencySymbol.value}',
          ),
          _summaryRow(
            "coupon".tr,
            '- ${detail.couponInfo?.discountAmount ?? "0"} ${orderController
                .currencySymbol.value}',
          ),

          Padding(
            padding: EdgeInsets.symmetric(vertical: 14.h),
            child: Divider(
              color: Colors.white.withValues(alpha: .15),
              height: 1.h,
            ),
          ),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "grand_total".tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.white70,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '${detail.finalPrice ?? "0"} ${orderController
                          .currencySymbol.value}',
                      style: TextStyle(
                        fontSize: 21.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12.w,
                  vertical: 7.h,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  "${"paid_by".tr} ${detail.paymnetType ?? "-"}",
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label,
      String value,) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.white70,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

// ═══════════════════════════════════════════
// SECTION TITLE
// ═══════════════════════════════════════════

  Widget _sectionTitle({
    required String title,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Container(
          width: 32.w,
          height: 32.w,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(
            icon,
            size: 17.sp,
            color: color,
          ),
        ),
        horizontalSpace(9.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

// ═══════════════════════════════════════════
// INFO CARD
// ═══════════════════════════════════════════

  Widget infoSectionCard({
    required String title,
    required IconData icon,
    required Map<String, String> data,
    required bool isDark,
    required Color secondaryText,
    required Color primaryText,
    required Color accentColor,
    required Color cardBg,
    required Color borderColor,
  }) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(
              icon,
              size: 18.sp,
              color: accentColor,
            ),
          ),

          SizedBox(height: 10.h),

          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w700,
              color: primaryText,
            ),
          ),

          SizedBox(height: 13.h),

          ...data.entries.map(
                (e) =>
                Padding(
                  padding: EdgeInsets.only(bottom: 9.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: secondaryText,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        e.value.isEmpty ? "-" : e.value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }

// ═══════════════════════════════════════════
// NOTES
// ═══════════════════════════════════════════

  Widget _buildNotesSection(BuildContext context,
      OrderDetailData detail,
      bool isDark,
      Color secondaryText,
      Color primaryText,
      Color accentColor,
      Color borderColor,
      Color cardBg,) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _sectionTitle(
                title: "order_notes".tr,
                icon: Icons.notes_rounded,
                color: accentColor,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  _showAddNoteBottomSheet(context, detail),
              child: Container(
                // 48dp FLOOR. `vertical: 7.h` around a 12sp line gave this pill 31dp. It is the
                // only way to add a note to an order, and it sits BELOW THE FOLD of the order
                // detail -- which is why it survived a pass that opened the sheet it triggers
                // and measured everything inside it: the trigger itself was never built when
                // the screen was judged. Found by the scroll sweep.
                constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimension),
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(
                  horizontal: 11.w,
                  vertical: 7.h,
                ),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      size: 15.sp,
                      color: Colors.white,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'add_note'.tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        verticalSpace(12.h),

        if (detail.notes == null || detail.notes!.isEmpty)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 28.h),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Container(
                  width: 52.w,
                  height: 52.w,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: .08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.note_alt_outlined,
                    size: 25.sp,
                    color: accentColor.withValues(alpha: .65),
                  ),
                ),
                SizedBox(height: 10.h),
                Text(
                  'no_notes_yet'.tr,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: detail.notes!.length,
            separatorBuilder: (_, __) =>
                verticalSpace(10.h),
            itemBuilder: (context, index) {
              final note = detail.notes![index];

              return _NoteCard(
                note: note,
                isDark: isDark,
                cardBg: cardBg,
                borderColor: borderColor,
                primaryText: primaryText,
                secondaryText: secondaryText,
                accentColor: accentColor,
                onEdit: () =>
                    _showEditNoteBottomSheet(context, detail, note),
                onDelete: () =>
                    AppDialog.showCustomDialog(
                      context: context,
                      title: 'delete'.tr,
                      message: 'deleteCategory'.tr,
                      lottieAsset:
                      'assets/lottie/delete_icon.json',
                      confirmColor: AppColor.cRedText,
                      onConfirm: () async {
                        Get.back();

                        final success =
                        await orderController.deleteOrderNote(
                          orderId: detail.id!,
                          noteId: note.id!,
                        );

                        if (success) {
                          getData();
                        }
                      },
                    ),
              );
            },
          ),
      ],
    );
  }

// ═══════════════════════════════════════════
// ADD NOTE
// ═══════════════════════════════════════════

  void _showAddNoteBottomSheet(BuildContext context,
      OrderDetailData detail,) {
    final isDark =
        Theme
            .of(context)
            .brightness == Brightness.dark;

    final noteController = TextEditingController();
    String selectedType = 'private_note';

    final noteTypes = [
      {
        'value': 'private_note',
        'label': 'private_note'.tr,
        'icon': Icons.lock_outline_rounded,
      },
      {
        'value': 'to_customer',
        'label': 'public_note'.tr,
        'icon': Icons.public_rounded,
      },
    ];

    Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setState) {
          return Container(
            constraints: BoxConstraints(
              maxHeight:
              MediaQuery
                  .of(context)
                  .size
                  .height * .7,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? DarkThemeColor.cBackGround
                  : Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24.r),
                topRight: Radius.circular(24.r),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: isDark
                        ? DarkThemeColor.cBorder
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(3.r),
                  ),
                ),

                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(20.w),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'add_new_note'.tr,
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? Colors.white
                                      : AppColor.cText,
                                ),
                              ),
                            ),
                            /// P2.5-A11Y -- NO ACCESSIBLE NAME and a 31dp target on the note
                            /// sheet's only way out. Found only once the sheet ACTUALLY opened:
                            /// an earlier probe tapped the `Text` instead of its
                            /// `GestureDetector` ancestor, the sheet never appeared, and the
                            /// guidelines reported the landed screen twice and called it clean.
                            Semantics(
                              button: true,
                              label: 'close'.tr,
                              child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Get.back(),
                              child: SizedBox(
                                width: kMinInteractiveDimension,
                                height: kMinInteractiveDimension,
                                child: Center(
                              child: Container(
                                padding: EdgeInsets.all(7.w),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? DarkThemeColor
                                      .cCardBackground
                                      : Colors.grey.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17.sp,
                                  color: isDark
                                      ? Colors.white70
                                      : Colors.grey,
                                ),
                              ),
                                ),
                              ),
                              ),
                            ),
                          ],
                        ),

                        verticalSpace(22.h),

                        Text(
                          'note_type'.tr,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : AppColor.cText,
                          ),
                        ),

                        verticalSpace(10.h),

                        Row(
                          children: noteTypes.map((type) {
                            final isSelected =
                                selectedType ==
                                    type['value'];

                            return Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(
                                        () =>
                                    selectedType =
                                    type['value'] as String,
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(
                                    milliseconds: 180,
                                  ),
                                  margin: EdgeInsets.only(
                                    right: 8.w,
                                  ),
                                  padding:
                                  EdgeInsets.symmetric(
                                    vertical: 13.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColor
                                        .themeNavyBlueColor
                                        .withValues(alpha:
                                        isDark
                                            ? .18
                                            : .07)
                                        : isDark
                                        ? DarkThemeColor
                                        .cCardBackground
                                        : Colors.grey
                                        .shade50,
                                    borderRadius:
                                    BorderRadius.circular(
                                        14.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColor
                                          .themeNavyBlueColor
                                          : isDark
                                          ? DarkThemeColor
                                          .cBorder
                                          : Colors.grey
                                          .shade200,
                                      width:
                                      isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        type['icon']
                                        as IconData,
                                        size: 23.sp,
                                        color: isSelected
                                            ? AppColor
                                            .themeNavyBlueColor
                                            : Colors.grey,
                                      ),
                                      SizedBox(height: 6.h),
                                      Text(
                                        type['label'] as String,
                                        style: TextStyle(
                                          fontSize: 11.sp,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                          color: isSelected
                                              ? AppColor
                                              .themeNavyBlueColor
                                              : isDark
                                              ? Colors.white70
                                              : AppColor
                                              .cFont,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        verticalSpace(20.h),

                        Text(
                          'note_content'.tr,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white
                                : AppColor.cText,
                          ),
                        ),

                        verticalSpace(10.h),

                        TextField(
                          controller: noteController,
                          maxLines: 4,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isDark
                                ? Colors.white
                                : AppColor.cText,
                          ),
                          decoration: InputDecoration(
                            hintText:
                            'write_note_here'.tr,
                            hintStyle: TextStyle(
                              fontSize: 12.sp,
                              color: isDark
                                  ? Colors.grey.shade500
                                  : AppColor.cFont
                                  .withValues(alpha: .5),
                            ),
                            filled: true,
                            fillColor: isDark
                                ? DarkThemeColor
                                .cCardBackground
                                : Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(14.r),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding:
                            EdgeInsets.all(16.w),
                          ),
                        ),

                        verticalSpace(24.h),

                        Obx(
                              () =>
                              AppButton(
                                text: 'add_note'.tr,
                                isLoading: orderController
                                    .isCreatingOrderNote.value,
                                onPressed: orderController
                                    .isCreatingOrderNote.value
                                    ? null
                                    : () async {
                                  if (noteController.text
                                      .trim()
                                      .isEmpty) {
                                    commonToast(
                                      type:
                                      AppSnackBarType.info,
                                      'note_cannot_be_empty'
                                          .tr,
                                    );
                                    return;
                                  }

                                  Get.back();

                                  final success =
                                  await orderController
                                      .createOrderNote(
                                    orderId: detail.id!,
                                    noteType: selectedType,
                                    note: noteController.text
                                        .trim(),
                                  );

                                  if (success) {
                                    getData();
                                  }
                                },
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height:
                  MediaQuery
                      .of(context)
                      .padding
                      .bottom,
                ),
              ],
            ),
          );
        },
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

// ═══════════════════════════════════════════
// EDIT NOTE (ORD-005)
// ═══════════════════════════════════════════

  /// Correct a note's wording. Only the text is editable — the type is fixed,
  /// matching the server, which rewrites the text column alone. The server is
  /// author-only, so a non-author sees its refusal sentence and the note is
  /// left as it was; on success the order is re-read so the screen shows the
  /// authoritative text.
  void _showEditNoteBottomSheet(
    BuildContext context,
    OrderDetailData detail,
    Note note,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final editController =
        TextEditingController(text: note.note ?? '');
    final Color cardBg =
        isDark ? DarkThemeColor.cCardBackground : Colors.white;
    final Color primaryText =
        isDark ? DarkThemeColor.cText : const Color(0xFF1A1A2E);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'edit_note'.tr,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
              SizedBox(height: 14.h),
              TextField(
                key: const Key('edit-note-field'),
                controller: editController,
                maxLines: 4,
                maxLength: 5000,
                style: TextStyle(fontSize: 13.sp, color: primaryText),
                decoration: InputDecoration(
                  hintText: 'write_note_here'.tr,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11.r),
                  ),
                ),
              ),
              SizedBox(height: 14.h),
              Obx(
                () => AppButton(
                  key: const Key('edit-note-save'),
                  text: 'save'.tr,
                  isLoading: orderController.isUpdatingOrderNote.value,
                  onPressed: orderController.isUpdatingOrderNote.value
                      ? null
                      : () async {
                          if (editController.text.trim().isEmpty) {
                            commonToast(
                              type: AppSnackBarType.info,
                              'note_cannot_be_empty'.tr,
                            );
                            return;
                          }

                          Get.back();

                          final success =
                              await orderController.updateOrderNote(
                            noteId: note.id!,
                            note: editController.text.trim(),
                          );

                          if (success) {
                            getData();
                          }
                        },
                ),
              ),
              SizedBox(height: MediaQuery.of(ctx).padding.bottom),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════
// NOTE CARD
// ═══════════════════════════════════════════════

class _NoteCard extends StatelessWidget {
  final Note note;
  final bool isDark;
  final Color cardBg;
  final Color borderColor;
  final Color primaryText;
  final Color secondaryText;
  final Color accentColor;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const _NoteCard({
    required this.note,
    required this.isDark,
    required this.cardBg,
    required this.borderColor,
    required this.primaryText,
    required this.secondaryText,
    required this.accentColor,
    required this.onDelete,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSystemNote =
        note.noteType == null || note.status != null;

    final bool isPrivate =
        note.noteType == 'private_note';

    final noteColor = isSystemNote
        ? const Color(0xFF1565C0)
        : isPrivate
        ? const Color(0xFFE65100)
        : const Color(0xFF2E7D32);

    return Container(
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                decoration: BoxDecoration(
                  color: noteColor.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(
                  isSystemNote
                      ? Icons.info_outline_rounded
                      : isPrivate
                      ? Icons.lock_outline_rounded
                      : Icons.public_rounded,
                  size: 22.sp,
                  color: noteColor,
                ),
              ),

              horizontalSpace(10.w),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSystemNote
                          ? (note.status ??
                          'system_note'.tr)
                          : isPrivate
                          ? 'private_note'.tr
                          : 'public_note'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    /* `P02-K8` / parity gap `G9` -- WHO WROTE THIS NOTE.
                       The merchant web order page names the author of every note and this app
                       named none, so an order several people had touched read as a wall of
                       anonymous text. The name shares the timestamp's slot and its exact style
                       because they are the same kind of metadata -- which is the web's own
                       arrangement, where the two sit in one class.

                       AN ABSENCE DRAWS NOTHING: no separator, no spacing and no invented word.
                       Four kinds of note legitimately have no author (older than the column,
                       system notes, the generated "Order created" notes, and notes whose author
                       the server declines to name across a tenant), and the web partial renders
                       exactly nothing for them.

                       `Wrap` RATHER THAN A `Row` WITH AN ELLIPSIS: a long Arabic name on a narrow
                       phone moves to a second line instead of being clipped to nothing, and
                       `Wrap` lays out along the ambient `Directionality`, so the name follows the
                       date on the correct side in both languages without a second code path. */
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6.w,
                      runSpacing: 2.h,
                      children: [
                        Text(
                          dateFormatted(
                            date: note.createdAt ?? '',
                            formatType: formatForDateTime(
                              FormatType.dateTime,
                            ),
                          ),
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: secondaryText,
                          ),
                        ),
                        if (note.authorName != null)
                          Text(
                            'note_by'.trParams({'name': note.authorName!}),
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: secondaryText,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // ORD-005: CORRECT THE WORDING. Shown on human notes only (a system
              // note has no author and is uneditable); the server is author-only,
              // so a non-author who taps this gets its refusal sentence back.
              if (!isSystemNote)
                Semantics(
                  button: true,
                  label: 'edit_note'.tr,
                  child: GestureDetector(
                    onTap: onEdit,
                    child: Container(
                      width: 32.w,
                      height: 32.w,
                      margin: EdgeInsetsDirectional.only(end: 8.w),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(9.r),
                      ),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 17.sp,
                        color: accentColor,
                      ),
                    ),
                  ),
                ),

              // THE ONE DESTRUCTIVE CONTROL ON A NOTE, and it was icon-only with no name --
              // a screen-reader user was offered an unnamed button beside each of their own
              // notes. `delete_note` is already in both maps and is the words the sheet that
              // confirms the deletion uses.
              if (!isSystemNote)
                Semantics(
                  button: true,
                  label: 'delete_note'.tr,
                  child: GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    width: 32.w,
                    height: 32.w,
                    decoration: BoxDecoration(
                      color:
                      const Color(0xFFFFEBEE),
                      borderRadius:
                      BorderRadius.circular(9.r),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 17.sp,
                      color:
                      const Color(0xFFC62828),
                    ),
                  ),
                  ),
                ),
            ],
          ),

          SizedBox(height: 12.h),

          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: isDark
                  ? DarkThemeColor.cBackGround
                  : const Color(0xFFF7F8FA),
              borderRadius: BorderRadius.circular(11.r),
            ),
            child: Text(
              note.note ?? '',
              style: TextStyle(
                fontSize: 12.sp,
                color: primaryText,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
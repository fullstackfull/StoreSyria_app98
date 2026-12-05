import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/controller/order_controller/order_controller.dart';
import '../../core/model/cod_collection.dart';
import '../../core/model/order_status_transitions.dart';
import '../../utils/colors.dart';
import '../widget/app_dialog.dart';
import '../widget/common_space_divider_widget.dart';
import 'cod_collection_bottom_sheet.dart';
import 'order_status_badge.dart';

/// `P04-FL-03` / `J57`. OPTIONAL: THE NUMERIC `orders.id` AND THE ORDER'S TOTAL.
///
/// WHAT THEY UNLOCK. Repo A's `P04-COD-01` closed the Paid transition for a COD order with no
/// recorded cash collection, so this sheet's Confirm now gets refused with *"Record the cash
/// collection before marking this order paid."* -- a refusal whose remedy lives behind
/// `showCodCollectionSheet`, which needs an order id and a total this sheet's four required
/// getters do not carry. With both supplied, a refused Paid transition offers the way to fix it;
/// without them the merchant still sees the server's own sentence and nothing else changes.
///
/// `getOrderId` IS THE NUMERIC `orders.id`, which the order payloads carry as `id` -- NOT the
/// human `product_order_id` that `getProductOrderId` returns. The recording endpoint keys on the
/// first and the status endpoint on the second; they are different identifiers.
///
/// OPTIONAL RATHER THAN REQUIRED because three surfaces open this sheet with three different
/// models, and a required parameter would be a breaking change to each for a remedy that only
/// applies to a COD order being settled.
void showPaymentStatusBottomSheet<T>(
    BuildContext context,
    T model, {
      required String Function(T model) getPaymentStatus,
      required String Function(T model) getProductOrderId,
      required int Function(T model) getDeliveredStatus,
      required void Function(T model, String newPaymentStatus) setPaymentStatus,
      VoidCallback? onUpdated,
      int? Function(T model)? getOrderId,
      String? Function(T model)? getOrderTotal,
    }) {
  final isDark = Theme.of(context).brightness == Brightness.dark;

  /// THE CALLER'S CONTEXT, CAPTURED BEFORE THE SHEET EXISTS -- and the only one that is still
  /// mounted when the server's refusal comes back.
  ///
  /// MEASURED, not defensive. Confirm calls `Get.back()` BEFORE it awaits `updateOrderStatus`,
  /// so by the time `onRefused` runs this sheet's route is gone and the `context` the
  /// `StatefulBuilder` hands its builder -- which SHADOWS this parameter, so writing `context`
  /// inside it silently means the dead one -- reports `mounted == false`.
  /// `showGeneralDialog` tolerated that and the remedy dialog appeared, so the defect looked
  /// fixed; `showModalBottomSheet` does not, and threw `Null check operator used on a null value`
  /// out of `Navigator.of()`. `AppDialog.showCustomDialog` wraps `onConfirm` in
  /// `try { ... } catch (e) {}`, so the throw was SWALLOWED: the merchant pressed "Record cash
  /// collection", nothing happened, and no error was shown anywhere.
  final BuildContext hostContext = context;

  OrderController orderController = Get.find<OrderController>();

  final currentPaymentStatus = getPaymentStatus(model);

  final currentIsPaid =
      currentPaymentStatus.toLowerCase().trim() == 'paid';

  bool tempIsPaid = currentIsPaid;

  Get.bottomSheet(
    StatefulBuilder(
      builder: (context, setState) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.5,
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
              // Handle
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: isDark
                      ? DarkThemeColor.cBorder
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'update_payment_status'.tr,
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColor.cText,
                              ),
                            ),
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
                                padding: EdgeInsets.all(6.w),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? DarkThemeColor.cCardBackground
                                      : Colors.grey.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close,
                                  size: 18.sp,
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

                        verticalSpace(24.h),

                        // Paid
                        _PaymentOptionCard(
                          title: 'paid'.tr,
                          subtitle: 'payment_paid_desc'.tr,
                          icon: Icons.check_circle,
                          bgColor: const Color(0xFFE8F5E9),
                          textColor: const Color(0xFF2E7D32),
                          isSelected: tempIsPaid,
                          isDark: isDark,
                          onTap: () {
                            setState(() {
                              tempIsPaid = true;
                            });
                          },
                        ),

                        verticalSpace(12.h),

                        // Unpaid
                        _PaymentOptionCard(
                          title: 'unpaid'.tr,
                          subtitle: 'payment_unpaid_desc'.tr,
                          icon: Icons.cancel,
                          bgColor: const Color(0xFFFFEBEE),
                          textColor: const Color(0xFFC62828),
                          isSelected: !tempIsPaid,
                          isDark: isDark,
                          onTap: () {
                            setState(() {
                              tempIsPaid = false;
                            });
                          },
                        ),

                        verticalSpace(24.h),

                        // Confirm Button
                        Obx(
                              () => SizedBox(
                            width: double.infinity,
                            /// P2.5-A11Y, SURFACE-SIZE PASS. A `.h` height is a SCALE against the app's own `designSize`
                            /// of 360x800, so a value that clears Material's 48 there falls below it on a
                            /// shorter device -- 360x640 is the dp viewport Android phones used for years.
                            /// Floored, which is INERT at the design size. Full reasoning on the same repair
                            /// in `balance_bottomsheet.dart`.
                            height: 52.h < kMinInteractiveDimension ? kMinInteractiveDimension : 52.h,
                            child: ElevatedButton(
                              onPressed:
                              orderController
                                  .isUpdatingOrderStatus
                                  .value
                                  ? null
                                  : () async {
                                // لم يتغير شيء
                                if (tempIsPaid ==
                                    currentIsPaid) {
                                  Get.back();
                                  return;
                                }

                                final newPaymentStatus =
                                tempIsPaid
                                    ? 'Paid'
                                    : 'Unpaid';

                                // أغلق الـ BottomSheet
                                Get.back();

                                final success =
                                await orderController
                                    .updateOrderStatus(
                                  productOrderId:
                                  getProductOrderId(model)
                                      .replaceAll('#', ''),
                                  deliveredStatus:
                                  getDeliveredStatus(model),
                                  paymentStatus:
                                  newPaymentStatus,
                                  note: null,
                                  onRefused: (message) =>
                                      _offerCashCollection<T>(
                                    // NOT the builder's `context`: see `hostContext` above.
                                    context: hostContext,
                                    model: model,
                                    message: message,
                                    askedForPaid: tempIsPaid,
                                    getOrderId: getOrderId,
                                    getOrderTotal: getOrderTotal,
                                    getProductOrderId: getProductOrderId,
                                    onRecorded: onUpdated,
                                  ),
                                );

                                if (success) {
                                  // تحديث الـ model محلياً
                                  setPaymentStatus(
                                    model,
                                    newPaymentStatus,
                                  );

                                  // تحديث الواجهة
                                  onUpdated?.call();
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor:
                                AppColor.themeNavyBlueColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                  BorderRadius.circular(14.r),
                                ),
                              ),
                              child:
                              orderController
                                  .isUpdatingOrderStatus
                                  .value
                                  ? SizedBox(
                                width: 22.w,
                                height: 22.w,
                                child:
                                const CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                                  : Text(
                                'confirm_update'.tr,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SizedBox(
                height: MediaQuery.of(context).padding.bottom,
              ),
            ],
          ),
        );
      },
    ),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    enterBottomSheetDuration:
    const Duration(milliseconds: 300),
    exitBottomSheetDuration:
    const Duration(milliseconds: 250),
  );
}

class _PaymentOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color bgColor;
  final Color textColor;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _PaymentOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.bgColor,
    required this.textColor,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isSelected
              ? bgColor.withValues(alpha: isDark ? 0.15 : 1)
              : (isDark ? DarkThemeColor.cCardBackground : Colors.grey.shade50),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: isSelected ? textColor : (isDark ? DarkThemeColor.cBorder : Colors.grey.shade200),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48.w,
              height: 48.w,
              decoration: BoxDecoration(
                color: bgColor.withValues(alpha: isDark ? 0.3 : 1),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, color: textColor, size: 24.sp),
            ),
            horizontalSpace(14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColor.cText,
                    ),
                  ),
                  verticalSpace(2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: isDark ? Colors.grey.shade400 : AppColor.cFont,
                    ),
                  ),
                ],
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isSelected ? 1 : 0,
              child: Container(
                width: 28.w,
                height: 28.w,
                decoration: BoxDecoration(
                  color: textColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check, color: Colors.white, size: 18.sp),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderStatusBottomSheet {
  static void show<T>(
      BuildContext context,
      T model, {
        required int Function(T model) getOrderStatus,
        required String Function(T model) getProductOrderId,
        required String Function(T model) getPaymentStatus,
        required void Function(T model, int newStatus) setOrderStatus,
        required void Function(T model, String newStatusText)
        setOrderStatusText,
        VoidCallback? onUpdated,
      }) {
    final OrderController orderController =
    Get.find<OrderController>();

    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final int currentStatus = getOrderStatus(model);

    int tempStatus = currentStatus;

    final noteController = TextEditingController();

    /// P04-FL-02 / P04-P4-03 -- ONLY THE MOVES THE SERVER WILL ACCEPT.
    ///
    /// This read `const statusIds = [0, 1, 2, 3, 4, 5, 6]` and drew all seven from every state,
    /// with no reference to the status the order was already in. Measured against the server's
    /// own rules: **28 of the controls so offered were refusals**, across the nine values
    /// `orders.delivered_status` holds -- so a merchant picked a status, pressed Confirm, waited
    /// on a round trip and got an error toast. Worst of them, because it was every order in the
    /// product: `FulfilmentStateMachine::UNWRITABLE_TARGETS` (owner decision `H4`, 2026-12-02)
    /// refuses **0 Pending** as a target out of every other state, and this sheet offered it
    /// always.
    ///
    /// It is the same defect repo A fixed on the WEB under `P04-P4-03` ("15 refused controls
    /// removed, 0 permitted controls lost or added"), and `P04-FL-02`'s whole next action is
    /// *"Covered by `P04-P4-03`"*.
    ///
    /// THE SERVER IS STILL THE AUTHORITY. Nothing here decides a move -- every control still
    /// posts to `api/admin/status-change`, and a refusal still arrives at HTTP 200 with
    /// `success: false` and is printed with the SERVER's own sentence by
    /// `OrderController.updateOrderStatus`. This only decides which controls to draw.
    final List<int> targets = OrderStatusTransitions.targetsFrom(currentStatus);

    /// The order's CURRENT status is drawn as well, and it is not a move.
    ///
    /// A merchant has to be able to see where the order is; a sheet listing only the moves would
    /// answer "what can I do" and not "where am I". So it is rendered, marked as the current
    /// status, and NOT tappable -- pressing Confirm on it posted an echo, which the server reads
    /// as a request for nothing.
    ///
    /// It is prepended rather than filtered in when it is outside the sheet's own 0..6 vocabulary,
    /// so a 7 Partially Paid or 8 Pre Order order -- which `getOrderData()` renders and this sheet
    /// never listed -- shows its own state instead of appearing to be in none.
    final List<int> renderedIds = <int>[
      if (!OrderStatusTransitions.pickerStatusIds.contains(currentStatus)) currentStatus,
      ...OrderStatusTransitions.pickerStatusIds
          .where((int id) => id == currentStatus || targets.contains(id)),
    ];

    Get.bottomSheet(
      _BouncyBottomSheet(
        child: StatefulBuilder(
          builder: (context, setState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight:
                MediaQuery.of(context).size.height * 0.85,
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
                      borderRadius:
                      BorderRadius.circular(2.r),
                    ),
                  ),

                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      20.w,
                      16.h,
                      20.w,
                      0,
                    ),
                    child: Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'update_order_status'.tr,
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? Colors.white
                                : AppColor.cText,
                          ),
                        ),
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
                            padding: EdgeInsets.all(6.w),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? DarkThemeColor
                                  .cCardBackground
                                  : Colors.grey.shade100,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close,
                              size: 18.sp,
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
                  ),

                  verticalSpace(16.h),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20.w,
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          /// THE CLOSED CASE GETS A SENTENCE, NOT A BLANK SHEET.
                          ///
                          /// A cancelled (2) or returned (3) order is `TERMINAL` on the server and
                          /// has nowhere to go at all, so `renderedIds` holds its own status and
                          /// nothing else. An empty list and a broken screen look identical, and
                          /// only one of them is working -- the same reason the ORD-008 card
                          /// carries `FulfilmentStage.noTargetsReasonFor`. The sentence is the
                          /// app's own translated string, because no request is made when every
                          /// move is hidden: there is no server sentence to print.
                          if (targets.isEmpty) ...[
                            Semantics(
                              container: true,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 16.sp,
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : AppColor.cFont,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      OrderStatusTransitions
                                          .noTargetsReasonFor(
                                        currentStatus,
                                      ),
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: isDark
                                            ? Colors.grey.shade300
                                            : AppColor.cText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            verticalSpace(12.h),
                          ],

                          ...renderedIds.map(
                                (statusId) {
                              final isSelected =
                                  tempStatus == statusId;

                              /// The current status is DRAWN and is NOT A MOVE, so it is not
                              /// tappable: selecting it posted an echo, which the server reads as
                              /// a request for nothing.
                              final isCurrent =
                                  statusId == currentStatus;

                              final config =
                              StatusBadgeHelper
                                  .getOrderConfig(
                                statusId,
                                isDark: isDark,
                              );

                              return GestureDetector(
                                onTap: isCurrent
                                    ? null
                                    : () {
                                  setState(() {
                                    tempStatus = statusId;
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(
                                    milliseconds: 200,
                                  ),
                                  margin: EdgeInsets.only(
                                    bottom: 8.h,
                                  ),
                                  padding:
                                  EdgeInsets.all(14.w),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? (isDark
                                        ? config
                                        .backgroundColor
                                        .withValues(alpha: 0.15)
                                        : config
                                        .backgroundColor)
                                        : (isDark
                                        ? DarkThemeColor
                                        .cCardBackground
                                        : Colors
                                        .grey.shade50),
                                    borderRadius:
                                    BorderRadius.circular(
                                        14.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? config.textColor
                                          : (isDark
                                          ? DarkThemeColor
                                          .cBorder
                                          : Colors.grey
                                          .shade200),
                                      width:
                                      isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CommonStatusBadge(
                                        type:
                                        StatusBadgeType.order,
                                        orderStatus: statusId,
                                        showArrow: false,
                                        isCard: true,
                                      ),

                                      SizedBox(width: 12.w),

                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                          children: [
                                            /// WHICH ROW IS THE ORDER'S OWN STATE, said in
                                            /// words. The tick alone could not: it marks the
                                            /// SELECTION, so on a sheet where the current status
                                            /// is also the initial selection the two facts were
                                            /// drawn with one glyph, and once a merchant picks a
                                            /// target the tick moves and nothing says where the
                                            /// order actually is.
                                            if (isCurrent)
                                              Text(
                                                'current_order_status'
                                                    .tr,
                                                style: TextStyle(
                                                  fontSize: 11.sp,
                                                  fontWeight:
                                                  FontWeight
                                                      .w600,
                                                  color: config
                                                      .textColor,
                                                ),
                                              ),
                                            Text(
                                              StatusBadgeHelper
                                                  .getOrderDescription(
                                                statusId,
                                              ),
                                              style: TextStyle(
                                                fontSize: 12.sp,
                                                color: isDark
                                                    ? Colors
                                                    .grey.shade400
                                                    : AppColor
                                                    .cFont,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      AnimatedOpacity(
                                        duration:
                                        const Duration(
                                          milliseconds: 200,
                                        ),
                                        opacity:
                                        (isSelected && !isCurrent)
                                            ? 1
                                            : 0,
                                        child: Container(
                                          width: 26.w,
                                          height: 26.w,
                                          decoration:
                                          BoxDecoration(
                                            color:
                                            config.textColor,
                                            shape:
                                            BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.check,
                                            color: Colors.white,
                                            size: 16.sp,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),

                          verticalSpace(16.h),

                          Container(
                            padding: EdgeInsets.all(16.w),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? DarkThemeColor
                                  .cCardBackground
                                  : Colors.grey.shade50,
                              borderRadius:
                              BorderRadius.circular(14.r),
                              border: Border.all(
                                color: isDark
                                    ? DarkThemeColor.cBorder
                                    : Colors.grey.shade200,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'status_note'.tr,
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight:
                                    FontWeight.w600,
                                    color: isDark
                                        ? Colors.white
                                        : AppColor.cText,
                                  ),
                                ),

                                verticalSpace(8.h),

                                TextField(
                                  controller: noteController,
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: isDark
                                        ? Colors.white
                                        : AppColor.cText,
                                  ),
                                  decoration:
                                  InputDecoration(
                                    hintText:
                                    'add_status_note'.tr,
                                    hintStyle: TextStyle(
                                      fontSize: 12.sp,
                                      color: isDark
                                          ? Colors.grey.shade500
                                          : AppColor.cFont
                                          .withValues(alpha: 0.6),
                                    ),
                                    filled: true,
                                    fillColor: isDark
                                        ? DarkThemeColor
                                        .cBackGround
                                        : Colors.white,
                                    border:
                                    OutlineInputBorder(
                                      borderRadius:
                                      BorderRadius.circular(
                                          10.r),
                                      borderSide:
                                      BorderSide.none,
                                    ),
                                    contentPadding:
                                    EdgeInsets.all(12.w),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          verticalSpace(20.h),
                        ],
                      ),
                    ),
                  ),

                  Container(
                    padding: EdgeInsets.fromLTRB(
                      20.w,
                      0,
                      20.w,
                      20.h +
                          MediaQuery.of(context)
                              .padding
                              .bottom,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? DarkThemeColor.cBackGround
                          : Colors.white,
                    ),
                    /// `ValueListenableBuilder` OUTSIDE AND `Obx` INSIDE, and the order is not
                    /// arbitrary. GetX rebuilds an `Obx` from the observables READ DURING ITS OWN
                    /// BUILD; with the two nested the other way the `.value` read happens inside
                    /// the inner builder's closure, which `Obx` never sees, and GetX throws
                    /// *"the improper use of a GetX has been detected"* at runtime. Measured --
                    /// 44 of this file's own cases went red on it.
                    child: ValueListenableBuilder<
                              TextEditingValue>(
                        /// THE NOTE IS PART OF WHETHER THERE IS ANYTHING TO SUBMIT, so the button
                        /// has to rebuild when it changes. `Obx` reacts to observables and
                        /// `setState` is not called on a keystroke, so without this the button
                        /// would stay dead while a merchant typed a note -- which is the
                        /// regression the rule below exists to avoid, reintroduced by the way it
                        /// was wired.
                        valueListenable: noteController,
                        builder: (context, note, _) {
                          /// WHAT COUNTS AS SOMETHING TO SUBMIT, and the second half is not
                          /// tidiness -- it is a capability the server has and this sheet would
                          /// otherwise have lost.
                          ///
                          /// `tempStatus` starts at the order's own status, so this button used
                          /// to post an ECHO on first press: a request
                          /// `Api\DashboardController::updateStatus` answers with *"Order already
                          /// has the requested statuses."* without changing anything, which this
                          /// app then reported to the merchant as a successful update.
                          ///
                          /// BUT A NOTE ALONE IS NOT NOTHING. That handler's own no-change return
                          /// is guarded `&& !$request->filled('note')`, so a status echo carrying
                          /// a note falls through and saves `delivery_comment`. Disabling the
                          /// button on the status comparison alone would have taken a working
                          /// capability away -- including the ability to record WHY an order was
                          /// cancelled, on the one kind of order that can never be moved again.
                          final bool hasMove = tempStatus != currentStatus;
                          final bool hasNote = note.text.trim().isNotEmpty;

                          return Obx(
                                () => AppButton(
                        text: 'confirm_update'.tr,
                        isLoading: orderController
                            .isUpdatingOrderStatus.value,
                        onPressed: (orderController
                            .isUpdatingOrderStatus.value ||
                            (!hasMove && !hasNote))
                            ? null
                            : () async {
                          final selectedStatus =
                              tempStatus;

                          Get.back();

                          final success =
                          await orderController
                              .updateOrderStatus(
                            productOrderId:
                            getProductOrderId(model)
                                .replaceAll('#', ''),
                            deliveredStatus:
                            selectedStatus,
                            paymentStatus:
                            getPaymentStatus(model),
                            note: noteController.text
                                .trim()
                                .isEmpty
                                ? null
                                : noteController.text
                                .trim(),
                          );

                          if (success) {
                            setOrderStatus(
                              model,
                              selectedStatus,
                            );

                            // P2-07-6. `getOrderLabel`, NOT `getOrderName`.
                            //
                            // This value is written into
                            // `model.orderStatusText`, which the order detail
                            // screen DISPLAYS. The server sends that field
                            // already translated, so using the hardcoded
                            // English spelling here made an Arabic merchant's
                            // status line flip from Arabic to English the
                            // moment they changed the status themselves.
                            setOrderStatusText(
                              model,
                              StatusBadgeHelper
                                  .getOrderLabel(
                                selectedStatus,
                              ),
                            );

                            onUpdated?.call();
                          }
                        },
                          ),
                          );
                        },
                      ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enterBottomSheetDuration:
      const Duration(milliseconds: 1),
      exitBottomSheetDuration:
      const Duration(milliseconds: 250),
    );
  }
}

class _BouncyBottomSheet extends StatelessWidget {
  final Widget child;

  const _BouncyBottomSheet({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1.0, end: 0.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, height * value),
          child: child,
        );
      },
      child: child,
    );
  }
}


/// `P04-FL-03` / `J57` -- A REFUSED *Paid* TRANSITION, WITH THE WAY TO FIX IT BESIDE IT.
///
/// WHY THIS EXISTS AT ALL. `P04-COD-01` turned `CodSettlementRule`'s gate on, so a COD order with
/// no recorded cash collection is refused the Paid transition with the server's own sentence. Owner
/// ruling `J57` refuses exactly the shape where that is all that happens: *"Complete the approved
/// collection and settlement workflow rather than declaring the functionality complete through a
/// disabled door alone."* A refusal whose remedy is unreachable from the surface that shows it is
/// that ruling's own failure mode, one client over -- and until this slice the app had nowhere to
/// record a collection at all.
///
/// IT ONLY OFFERS THE REMEDY ON A *Paid* TRANSITION, which is measured rather than assumed. On
/// repo A's `Api\DashboardController::updateStatus()` the refusals that answer **HTTP 200** -- the
/// only ones that reach here, since the rest are a 403, 404, 422 or 500 and land in `onFailure` --
/// are the two order-state rules and the fulfilment state machine, all three inside
/// `if ($deliveredStatusChanges)`, plus the COD settlement gate. So for a payment-only change to
/// `Paid` the COD gate is the one that can fire.
///
/// AND IT CLAIMS NOTHING ABOUT *WHY*. The dialog's body is the SERVER's sentence, verbatim, never
/// a local guess at which rule refused -- so if repo A ever refuses a Paid transition for another
/// reason, the merchant reads that reason and the offer is a door they can decline. Deciding the
/// cause from a translated sentence would be the opposite trade.
///
/// IT RETURNS TRUE WHEN IT PRESENTED THE REFUSAL, which is what tells
/// `OrderController.updateOrderStatus` to skip its own toast rather than say the same thing twice.
bool _offerCashCollection<T>({
  required BuildContext context,
  required T model,
  required String message,
  required bool askedForPaid,
  required String Function(T model) getProductOrderId,
  int? Function(T model)? getOrderId,
  String? Function(T model)? getOrderTotal,
  VoidCallback? onRecorded,
}) {
  if (!askedForPaid) return false;

  final int? orderId = getOrderId?.call(model);
  final String? total = getOrderTotal?.call(model);

  /// NO ID OR NO TOTAL MEANS NO OFFER, and the merchant keeps the plain toast. The recording door
  /// needs the numeric `orders.id`, and the amount must settle the order's own total -- so an
  /// offer without either would open a sheet that cannot succeed.
  if (orderId == null || orderId <= 0 || total == null || total.trim().isEmpty) {
    return false;
  }

  /// AND NO OFFER TO RECORD A COLLECTION THIS SESSION HAS ALREADY RECORDED. `J270`.
  ///
  /// The server now has TWO sentences for this door. `MESSAGE_EVIDENCE_REQUIRED` says *"Record
  /// the cash collection before marking this order paid."*; `MESSAGE_CONFIRMATION_PENDING` says
  /// the collection IS recorded and is waiting on a confirmation. Its own docblock names the
  /// failure this guards: *"a merchant can record a courier's collection, be refused the
  /// settlement because the courier has not confirmed it, and be told to record the thing they
  /// have just recorded."* Offering the recording sheet there would invite a SECOND event
  /// against the same cash.
  ///
  /// DECIDED FROM WHAT THIS APP KNOWS, NEVER FROM THE SENTENCE. Reading which rule refused out of
  /// the message would be a client parsing prose the server sends through `__()` and may
  /// translate -- the offer would silently come back the day it is. `lastCodCollection` is this
  /// session's own record of what it posted, so it cannot be wrong about what it says.
  ///
  /// IT IS SESSION-SCOPED AND THEREFORE INCOMPLETE, which is the same trade the server made for
  /// the same reason: after a restart, or from another device, the offer appears again and the
  /// merchant reads the server's sentence beside it. Slightly off beats actively wrong, and the
  /// sheet itself then says a pending collection is pending.
  final CodCollectionOutcome? recorded =
      Get.find<OrderController>().lastCodCollection.value;

  if (recorded != null && recorded.orderId == orderId && !recorded.settles) {
    return false;
  }

  AppDialog.showCustomDialog(
    context: context,
    title: 'cod_collection_required'.tr,
    // THE SERVER'S WORDING. It is the only thing that says which rule refused, and it is the
    // server's to word -- see `CodSettlementRule`'s two sentences.
    message: message,
    icon: Icons.payments_outlined,
    confirmText: 'record_cash_collection'.tr,
    cancelText: 'cod_not_now'.tr,
    showConfirmLoading: false,

    /// CLOSED HERE, NOT BY THE DIALOG. `AppDialog` pops AFTER `onConfirm` returns, and
    /// `Navigator.pop` always takes the TOP route -- which by then is the recording sheet this
    /// callback just pushed. So the dialog would have closed the sheet and stayed open itself.
    popOnConfirm: false,
    onConfirm: () async {
      if (!context.mounted) return;

      // The dialog is the top route at this instant, so this pops the dialog.
      Navigator.of(context).pop();

      showCodCollectionSheet(
        context: context,
        orderId: orderId,
        productOrderId: getProductOrderId(model),
        orderTotal: total,
        onRecorded: onRecorded,
      );
    },
  );

  return true;
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_source.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/view/new_widgets/pop_up_menu.dart';
import '../../utils/colors.dart';
import 'order_status_badge.dart';

Widget topOrderCardWidget({
  required BuildContext context,
  required String orderId,
  required String date,
  required String maskedName,
  required String price,
  int? primaryBadgeLabel,
  String? secondaryBadgeLabel,
  String? deliveryBoyName,
  /// P02-K8 / parity gap G8 — the raw `orders.order_source` value, or null.
  ///
  /// THE SAME CHIP AS THE LIST CARD'S, from the same helper, for the reason the detail screen
  /// records: a lookalike is how two surfaces drift apart. Drawn only when
  /// `OrderSource.labelFor` answers, so an order that predates the column shows nothing rather
  /// than an invented category — the web's own `@if ($ssSource !== null)` rule.
  String? orderSource,
  VoidCallback? onTap,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final cardColor = isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;
  final textColor = isDark ? DarkThemeColor.cText : AppColor.cText;
  final subTextColor =
  isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont;

  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: 260.w,
      padding: EdgeInsets.symmetric(
        vertical: 18.h,
        horizontal: 15.w,
      ),
      // P2-07 RTL: the gap between cards belongs on the END side, so a
      // right-to-left row is spaced the same way a left-to-right one is.
      margin: EdgeInsetsDirectional.only(end: 12.w),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
        // P2.5-FLUTTER-FRAMING. `MainAxisSize.min`: a `Column` defaults to `MainAxisSize.max`,
        // so this card filled any BOUNDED height it was given. MEASURED 800.0px in an 800px box
        // against 168.0px in a scrolling list, which is the context the app really renders it in.
        // The card was content-height only by accident of its surroundings.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// ================= ORDER ID =================
          //
          // P2.5-WAVE-5. This read `Text("\u{1F525} $orderId")` -- a FLAME EMOJI inside the
          // text content. Two problems in one character:
          //
            //   * the directive forbids emoji as interface icons outright, and an emoji is not
            //     an icon: it renders in the platform's own emoji font, so it carries none of
            //     the stroke weight, grid or colour of the Material set beside it, and it looks
            //     different on every device.
            //   * being inside the STRING, a screen reader announces it. The card's heading was
            //     literally read out as "fire 12345".
          //
          // `local_fire_department_rounded` is Material's own equivalent and keeps the intent
          // ("this is a hot order"). `_rounded` matches `delivery_dining_rounded` already in
          // this file rather than introducing a third style. `excludeSemantics` because the
          // order id beside it already says what the card is, and the flame never carried
          // information a merchant could act on.
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.local_fire_department_rounded,
                  size: 18.sp,
                  color: AppColor.themeGreenColor,
                ),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  orderId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: 14.h),

          /// ================= CUSTOMER + PRICE =================
          Row(
            children: [
              Icon(
                Icons.person,
                size: 16.sp,
                color: AppColor.themeGreenColor,
              ),

              SizedBox(width: 6.w),

              Expanded(
                child: Text(
                  maskedName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w500,
                    color: subTextColor,
                  ),
                ),
              ),

              SizedBox(width: 8.w),

              Text(
                price,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          ),

          SizedBox(height: 14.h),

          /// ================= STATUS =================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (secondaryBadgeLabel != null)
                CommonStatusBadge(
                  isCard: true,
                  type: StatusBadgeType.payment,
                  paymentStatus: secondaryBadgeLabel,
                ),

              if (primaryBadgeLabel != null)
                CommonStatusBadge(
                  isCard: true,
                  type: StatusBadgeType.order,
                  orderStatus: primaryBadgeLabel,
                ),
            ],
          ),

          SizedBox(height: 14.h),


          /// ================= DATE + SOURCE =================
          //
          // THE CHIP SHARES THE DATE'S ROW RATHER THAN TAKING ONE OF ITS OWN. This card is 260w
          // inside a horizontal strip and already carries four rows; a fifth would push its
          // height past the list card beside it. The date keeps the START side -- `Expanded` and
          // `EdgeInsetsDirectional`, so a right-to-left card reads the same way -- and the chip
          // takes the END, where the eye lands last and where nothing else sits.
          Row(
            children: [
              Expanded(
                child: Text(
                  date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w500,
                    color: subTextColor,
                  ),
                ),
              ),
              if (OrderSource.labelFor(orderSource) != null) ...[
                SizedBox(width: 8.w),
                orderSourceChip(
                  label: OrderSource.labelFor(orderSource)!,
                  // THE SAME TWO COLOURS THE LIST CARD HANDS IT, read off this card's own theme
                  // branch above rather than hard-coded: `textColor` for the ink and
                  // `subTextColor` for the tint. `order_source_chip_contrast_test.dart` measures
                  // the pair, so a third colour here would be a second thing to measure.
                  ink: textColor,
                  tint: subTextColor,
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

enum OrderBadgeType { primary, success, danger }

Widget orderStatusBadgeWidget({
  required String label,
  OrderBadgeType type = OrderBadgeType.primary,
  IconData? icon,
}) {
  Color color;
  switch (type) {
    case OrderBadgeType.success:
      color = AppColor.themeGreenColor;
      break;
    case OrderBadgeType.danger:
      color = AppColor.cRedText;
      break;
    case OrderBadgeType.primary:
      color = AppColor.themeNavyBlueColor;
      break;
  }

  return Container(
    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20.r),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 12.sp, color: color),
          SizedBox(width: 4.w),
        ],
        Text(
          label,
          style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: color),
        ),
      ],
    ),
  );
}


Widget allOrdersListItemWidget({
  required BuildContext context,
  required String orderId,
  required String date,
  required String maskedName,
  required String price,
  int? primaryBadgeLabel,
  String? secondaryBadgeLabel,
  String? changeText,
  String? method,
  String? changeText2,
  VoidCallback? onTap,
  VoidCallback? viewFun,
  VoidCallback? deleteFun,
  VoidCallback? changeFun,
  VoidCallback? changeFun2,
  bool showChangeAction = false,
  bool showChangeAction2 = false,
  bool? isAssigned,
  String? deliveryBoyName,
  String? changeText3,
  VoidCallback? changeFun3,

  /// P02-K8 / parity gap G8 — the raw `orders.order_source` value, or null.
  ///
  /// OPTIONAL BECAUSE ONE OF THE TWO CALLERS CANNOT SUPPLY IT. `customers_details.dart` builds
  /// this card from `CustomerOrdersModel`, a different response with a different key list, so it
  /// passes nothing and its cards are unchanged. Omitted and null behave identically: no chip.
  String? orderSource,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final cardColor = isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;
  final textColor = isDark ? DarkThemeColor.cText : AppColor.cText;
  final subTextColor = isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont;

  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        // border: Border.all(color: AppColor.themeNavyBlueColor.withValues(alpha: 0.3)),
        color: cardColor,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        children: [
          /// Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    SvgPicture.asset(
                      DefaultImages.ordersIcn,
                      width: 20.h,
                      color: AppColor.cGreenFont,
                    ),

                    SizedBox(width: 6.w),

                    Flexible(
                      child: Text(
                        orderId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    if (isAssigned != null) ...[
                      SizedBox(width: 6.w),
                      deliveryAssignChip(isAssigned: isAssigned,name: deliveryBoyName),
                    ],
                  ],
                ),
              ),

              AppPopupMenu(
                viewFun: viewFun,
                changeFun: changeFun,
                changeFun2: changeFun2,
                changeFun3: changeFun3,
                deleteFun: deleteFun,
                changeText: changeText,
                changeText2: changeText2,
                changeText3: changeText3,
              ),
            ],
          ),

          SizedBox(height: 10.h),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.person,
                      size: 16.sp,
                      color: AppColor.themeGreenColor,
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        maskedName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                          color: subTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  price,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),

          /// P02-K8 / G8 — WHICH PATH CREATED THIS ORDER, on its own line.
          ///
          /// ITS OWN LINE, NOT THE HEADER AND NOT THE BADGE ROW. The header already holds the
          /// order id and the delivery chip and the menu; the badge row already holds three
          /// children, the third of which is the date under a `Flexible`. A fourth child in
          /// either row is what overflows first in Arabic, where every one of the three source
          /// words is longer than its English counterpart. The web makes the same choice for the
          /// same reason: its list card prints the source in a `ss-board__card-meta` div of its
          /// own rather than among the badges.
          ///
          /// AND AN ABSENT SOURCE COSTS NOTHING AT ALL -- no chip, no line and no spacing, so a
          /// list of orders older than the column looks exactly as it did. That is the web's rule
          /// (`@if ($ssSource !== null)` in `order/partials/kanban-card.blade.php`), not a
          /// shortcut: the server defines no `SOURCE_UNKNOWN`, and a chip reading "Unknown" would
          /// present an absence as a record.
          if (OrderSource.labelFor(orderSource) != null) ...[
            SizedBox(height: 8.h),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: orderSourceChip(
                label: OrderSource.labelFor(orderSource)!,
                ink: textColor,
                tint: subTextColor,
              ),
            ),
          ],

          SizedBox(height: 12.h),


          /// Badges
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (secondaryBadgeLabel != null)
                CommonStatusBadge(
                  paymentMethod: method,
                  isCard: true,
                  type: StatusBadgeType.payment,
                  paymentStatus: secondaryBadgeLabel,
                ),
              if (primaryBadgeLabel != null)
                CommonStatusBadge(
                  isCard: true,
                  type: StatusBadgeType.order,
                  orderStatus: primaryBadgeLabel,
                ),
              Flexible(
                child: Text(
                  date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                    color: subTextColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget deliveryAssignChip({
  String? name,
  required bool isAssigned,
}) {
  final color = isAssigned
      ? AppColor.themeGreenColor
      : const Color(0xFFE65100);

  final trimmedName = name?.trim();

  final String label = isAssigned
      ? (trimmedName != null && trimmedName.isNotEmpty
      ? trimmedName
      : 'assigned'.tr)
      : 'not_assigned'.tr;

  return Container(
    padding: EdgeInsets.symmetric(
      horizontal: 6.w,
      vertical: 2.h,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10.r),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isAssigned
              ? Icons.delivery_dining_rounded
              : Icons.person_off_outlined,
          size: 10.sp,
          color: color,
        ),
        SizedBox(width: 3.w),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.sp,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    ),
  );
}

/// P02-K8 / parity gap G8 — the order-source chip.
///
/// NO NEW COLOUR PAIR, AND THAT IS THE POINT. Every tinted chip in this file that went wrong went
/// wrong the same way: one saturated hue spent twice, as a 10 % fill and as opaque ink on top of
/// it (`product_stock_pill_contrast_test.dart` records 2.39:1 measured off a rendered PNG, and
/// `status_pill.dart` records 2.33:1 and 2.74:1 before it). So this chip spends the ink the CARD
/// already uses for its own title and tints the fill with the card's SECONDARY ink, which means
/// both values are ones this surface was already measured with.
///
/// COMPOSITED AND COMPUTED, not eyeballed -- the figures are over the real card colour, since the
/// fill is translucent:
///
///     theme   card      fill (secondary @ 10 %)   ink       contrast
///     light   #FFFFFF   #F0F1F4                   #1E222B   14.10:1
///     dark    #18263F   #27354E                   #F1F5FB   11.25:1
///
/// Both rows are the figures the test PRINTED, not the ones computed by hand before it ran: the
/// dark composite came out #27354E where arithmetic on the nominal colours said #26354E, and the
/// ratio 11.25:1 where it said 11.28:1. One rounding step inside Flutter's own compositing, and
/// exactly the reason the table is transcribed FROM the measurement rather than into it.
///
/// The 10 sp label is small text, so AA wants 4.5:1; the card's own SECONDARY ink would have given
/// 4.27:1 on its own tint and was rejected for that reason. `order_source_chip_contrast_test.dart`
/// rasterises the chip and measures it rather than trusting this table.
Widget orderSourceChip({
  required String label,
  required Color ink,
  required Color tint,
}) {
  return Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10.r),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.call_split_rounded, size: 11.sp, color: ink),
        SizedBox(width: 4.w),
        /// `Flexible` + ellipsis rather than a fixed width: the Arabic words are longer than the
        /// English ones and a store name is not involved, but the chip sits inside an `Align`
        /// whose parent is the card's full width, so a long label shortens rather than overflows.
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.sp,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
        ),
      ],
    ),
  );
}

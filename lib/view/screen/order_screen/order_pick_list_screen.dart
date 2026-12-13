import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_pick_list_controller.dart';
import 'package:store_go_app/core/model/order_pick_list_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `ORD-008` — THE WAREHOUSE WAVE, THE APP'S HALF.
///
/// Four sibling order documents ship on the web — the invoice, the shipping label, the per-order
/// packing list and this wave — and this app had only the invoice. `order.pick_list` is a web GET
/// returning a Blade keyed on `?orders[]=`, so a merchant standing in their own warehouse holding a
/// phone had no way to see which SKUs a batch of orders needs: they walked the shelves once per
/// order, or went back to a desk.
///
/// -----------------------------------------------------------------------------------------------
/// THIS IS A WALK, NOT A LIST OF ORDERS
/// -----------------------------------------------------------------------------------------------
///
/// The server aggregates by `product_id:variant_id:name` and sums across the whole wave, so one SKU
/// in four orders is ONE row carrying the total — which is the entire reason a wave beats four
/// packing slips. The orders it came from are named on the row, so a picker can still see where the
/// units go, and the wave's own orders are listed once at the top rather than repeated per SKU.
///
/// -----------------------------------------------------------------------------------------------
/// THREE EMPTY SCREENS THAT MEAN DIFFERENT THINGS, AND NONE MAY BE SPELLED AS ANOTHER
/// -----------------------------------------------------------------------------------------------
///
///   * the request failed — ERROR BEFORE EMPTY, because a picker told "nothing to fetch" when the
///     network dropped walks away from a wave of real orders;
///   * every requested id was dropped — another tenant's orders, deleted rows, a wave past the
///     server's ceiling — which is the *"Choose at least one order to pick."* refusal, and the
///     screen prints the dropped COUNT beside it rather than letting a merchant think they selected
///     nothing;
///   * the orders are real and carry no pickable lines, which is the ordinary empty state.
///
/// AND A FOURTH STATE THAT IS NOT EMPTY AT ALL AND IS THE MOST DANGEROUS TO SWALLOW: the wave came
/// back and SOME ids were dropped. The screen looks correct and is short, so `refused` is printed as
/// a banner above the walk — a picker who asked for eight orders and is handed six must be told, or
/// they will cross the shop floor twice.
///
/// -----------------------------------------------------------------------------------------------
/// NOTHING HERE PINS A DIRECTION
/// -----------------------------------------------------------------------------------------------
///
/// No `EdgeInsets.only(left:)`, no `TextAlign.left`, no `Alignment.centerLeft`.
/// `EdgeInsetsDirectional` and `CrossAxisAlignment.start` resolve against the ambient direction,
/// which `GetMaterialApp` sets from the locale. `test/rtl/` asserts this family.
class OrderPickListScreen extends StatefulWidget {
  /// The orders the merchant chose, in the order they were chosen. Passed rather than fetched: the
  /// selection is made on the order board, and a screen that re-derived it would be a second answer
  /// to "which orders am I picking".
  final List<int> orderIds;

  const OrderPickListScreen({super.key, required this.orderIds});

  @override
  State<OrderPickListScreen> createState() => _OrderPickListScreenState();
}

class _OrderPickListScreenState extends State<OrderPickListScreen> {
  late final OrderPickListController controller = Get.put(
    OrderPickListController(orderIds: widget.orderIds),
    tag: 'pick-list',
  );

  @override
  void dispose() {
    Get.delete<OrderPickListController>(tag: 'pick-list');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: AppBar(
        backgroundColor:
            isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Semantics(
          header: true,
          child: Text(
            'pick_list'.tr,
            style: pSemiBold18.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          // ERROR BEFORE EMPTY — see the class note. The refusal branch lands here too, and when it
          // carried a dropped count the sentence is followed by that figure, because "choose at
          // least one order" told to a merchant who chose eight is only half an answer.
          if (controller.errorMessage.value.isNotEmpty &&
              !controller.hasAnything) {
            return ErrorState(
              message: controller.refusedWhenEmpty.value > 0
                  ? '${controller.errorMessage.value}\n'
                      '${'pick_list_orders_dropped'.trParams(<String, String>{
                        'count': controller.refusedWhenEmpty.value.toString(),
                      })}'
                  : controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final PickListWave wave = controller.wave.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
              children: <Widget>[
                if (wave.someWereDropped) _droppedBanner(isDark, wave),
                _totals(isDark, wave),
                if (wave.orders.isNotEmpty) ...<Widget>[
                  SizedBox(height: 16.h),
                  _sectionHeading('orders_in_this_wave'.tr, isDark),
                  SizedBox(height: 8.h),
                  _orderReferences(isDark, wave),
                ],
                SizedBox(height: 20.h),
                _sectionHeading('what_to_pick'.tr, isDark),
                SizedBox(height: 10.h),
                if (wave.skus.isEmpty)
                  _nothingToPick(context)
                else
                  ...wave.skus.map((PickListSku sku) => _skuCard(sku, isDark)),
              ],
            ),
          );
        }),
      ),
    );
  }

  /// THE WAVE IS REAL AND SHORT, which is the state a status code and an empty check both read as
  /// fine. The server drops an id it cannot serve rather than refusing the batch, so this banner is
  /// the only thing on the screen that can tell a picker the walk is not the one they asked for.
  Widget _droppedBanner(bool isDark, PickListWave wave) {
    return _notice(
      isDark: isDark,
      icon: Icons.report_problem_outlined,
      tone: AppColor.cRed,
      text: 'pick_list_orders_dropped'.trParams(<String, String>{
        'count': wave.refused.toString(),
      }),
    );
  }

  /// WHAT WAS ASKED FOR AGAINST WHAT CAME BACK, and the server's ceiling beside it.
  ///
  /// `max_orders` travels on every answer precisely so a client can state the limit rather than
  /// discovering it through a refusal; printing it here means a merchant who selected more than the
  /// wave allows learns the number instead of guessing at a short list.
  Widget _totals(bool isDark, PickListWave wave) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _row('orders_requested'.tr, controller.requested.length.toString(),
              isDark),
          _row('orders_included'.tr, wave.returned.toString(), isDark),
          _row('units_to_pick'.tr, wave.units.toString(), isDark),
          _row('distinct_skus'.tr, wave.distinct.toString(), isDark),
          _row('pick_list_max_orders'.tr, wave.maxOrders.toString(), isDark),
        ],
      ),
    );
  }

  /// THE REFERENCES, AS THE SERVER FORMATTED THEM. Never composed here: a client that built its own
  /// would print a different reference from the one on the web document and the shipping label, for
  /// the same order.
  Widget _orderReferences(bool isDark, PickListWave wave) {
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: wave.orders
          .map(
            (PickListOrder order) => Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
                ),
              ),
              child: Text(
                order.reference,
                style: pSemiBold12.copyWith(
                  color: isDark ? DarkThemeColor.cText : AppColor.cText,
                ),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  /// REAL ORDERS WITH NOTHING PICKABLE IN THEM, which is a different fact from a failed request and
  /// from a wave the server dropped. The shared widget is used for a reason a local note cannot
  /// supply: `EmptyState` is a `liveRegion`, so a screen reader is TOLD the walk is empty rather
  /// than hearing the screen go quiet.
  ///
  /// BOUNDED, because `EmptyState` builds a `CustomScrollView`: placed straight into this screen's
  /// `ListView` it is a viewport inside a viewport with unbounded height, which Flutter answers by
  /// failing layout with *"Vertical viewport was given unbounded height"* — an assertion during
  /// layout, so it renders as a red screen and every text assertion on the page fails at once.
  /// `customers/customer_screen.dart` and `stock_hold_screen.dart` already solve it the same way.
  Widget _nothingToPick(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * .4,
      child: Center(
        child: EmptyState(
          message: 'nothing_to_pick'.tr,
          icon: Icons.inventory_2_outlined,
        ),
      ),
    );
  }

  /// ONE SKU TO FETCH.
  Widget _skuCard(PickListSku sku, bool isDark) {
    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            sku.name,
            style: pSemiBold14.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          if ((sku.variantName ?? '').isNotEmpty) ...<Widget>[
            SizedBox(height: 2.h),
            Text(
              sku.variantName!,
              style: pRegular12.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
          ],
          SizedBox(height: 6.h),
          // THE QUANTITY IS THE SUM ACROSS THE WAVE, and the label says so rather than printing a
          // bare number a picker could read as one order's line.
          _row('units_to_pick'.tr, sku.quantity.toString(), isDark),
          // A CODELESS SKU SAYS SO RATHER THAN SHOWING A BLANK. `products.product_code` is added by
          // a VENDORED module and declared by no migration in the host schema, so the server guards
          // every read of it — on an installation without that module EVERY row is codeless, and a
          // picker scanning labels has to know the row has none rather than wonder whether the app
          // failed to load it.
          _row(
            'sku_code'.tr,
            sku.hasCode ? sku.code! : 'no_sku_code'.tr,
            isDark,
          ),
          if (sku.orders.isNotEmpty)
            _row('for_orders'.tr, sku.orders.join(', '), isDark),
          // ONE BACKORDERED LINE MAKES THE WHOLE SKU BACKORDERED — the server's rule, and the honest
          // aggregate: some of these units may not be on the shelf, which is true of the total as
          // soon as it is true of any line in it.
          if (sku.backorder)
            _row('may_not_be_on_the_shelf'.tr, '', isDark, tone: AppColor.cRed),
        ],
      ),
    );
  }

  Widget _sectionHeading(String text, bool isDark) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: pSemiBold16.copyWith(
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
      ),
    );
  }

  Widget _notice({
    required bool isDark,
    required IconData icon,
    required String text,
    Color? tone,
  }) {
    final Color accent =
        tone ?? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor);

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 12.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18.r, color: accent),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: pRegular12.copyWith(
                color: isDark ? DarkThemeColor.cText : AppColor.cText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, bool isDark, {Color? tone}) {
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: pRegular12.copyWith(
                color: tone ??
                    (isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont),
              ),
            ),
          ),
          if (value.isNotEmpty) SizedBox(width: 8.w),
          if (value.isNotEmpty)
            Flexible(
              child: Text(
                value,
                style: pSemiBold12.copyWith(
                  color:
                      tone ?? (isDark ? DarkThemeColor.cText : AppColor.cText),
                ),
                textAlign: TextAlign.end,
              ),
            ),
        ],
      ),
    );
  }
}

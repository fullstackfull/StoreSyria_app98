import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/stock_controller/warehouse_controller.dart';
import 'package:store_go_app/core/model/warehouse_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/screen/stock_screen/stocktake_screen.dart';
import 'package:store_go_app/view/widget/warehouse_write_sheet.dart';
import '../../new_widgets/shimmer.dart';

/// `INV-001` / `INV-002` — WHERE THE UNITS ARE, ON A PHONE.
///
/// The web panel has had `warehouses` and `warehouses/stock` since `INV-001`.
/// This is their twin: it answers *where is it*, which is the question the
/// building a merchant is standing in asks, and it SETS and MOVES figures too.
///
/// **THIS PARAGRAPH READ *"it is deliberately READ ONLY … the allocation and
/// transfer writes stay on the web panel, where `INV-003`'s own refusal set and
/// the two MySQL concurrency harnesses live"* UNTIL 2026-12-15**, and it was
/// already false when a later commit the same day added [WarehouseWriteSheet],
/// which this file imports and [_openWriteSheet] opens. It is kept because the
/// correction is only legible beside it and because of what the stale half was:
/// not an out-of-date fact but a RETRACTED ARGUMENT — the two harnesses it named
/// as the reason to withhold the writes already existed and had been re-run on
/// MariaDB 10.11.14 before the doors shipped, and a write door implements no
/// concurrency of its own, calling the same mutators the browser has called
/// since `INV-001`.
///
/// THREE STATES BEFORE ANY ROW, and they are three different facts:
///
///   * **not installed** — the dimension's migration has not been run on this
///     server. A notice, never an empty list: an empty list would tell a
///     merchant they have no warehouses, which is the confident lie the web
///     screen's own comment exists to avoid.
///   * **no warehouses yet** — installed, and this store has configured none.
///     `EmptyState`, with the web screen's own sentence: all of their stock is
///     simply in stock.
///   * **refused** — the server's reason, in the server's words.
///
/// Rows already on screen are KEPT when a refresh is refused, with
/// [StaleDataNotice] above them, because a merchant who pulls to refresh and
/// loses the figures they were reading has been punished for refreshing.
class WarehouseScreen extends StatefulWidget {
  /// Set when the screen is opened from one product, so the breakdown is that
  /// product's rather than the whole catalogue's.
  final int? productId;

  final String? productName;

  const WarehouseScreen({super.key, this.productId, this.productName});

  @override
  State<WarehouseScreen> createState() => _WarehouseScreenState();
}

class _WarehouseScreenState extends State<WarehouseScreen> {
  late final String _tag = widget.productId?.toString() ?? 'store';

  late final WarehouseController controller = Get.put(
    WarehouseController(productId: widget.productId),
    tag: _tag,
  );

  @override
  void dispose() {
    Get.delete<WarehouseController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? DarkThemeColor.cBackGround
          : AppColor.cBackGround,
      appBar: _appBar(isDark),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          if (controller.errorMessage.value.isNotEmpty &&
              !controller.hasAnything) {
            /* THE INSTALLATION'S OWN SENTENCE IS NOT A RETRYABLE ERROR. A retry
               button under "ask your administrator to enable them" invites a
               merchant to press it until they give up. */
            if (!controller.installed.value) {
              return _notInstalled(isDark);
            }

            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark
                ? DarkThemeColor.cCardBackground
                : Colors.white,
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
              children: _body(context, isDark),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _body(BuildContext context, bool isDark) {
    final WarehouseList list = controller.list.value;
    final WarehouseStockPage stock = controller.stock.value;

    return <Widget>[
      if (controller.errorMessage.value.isNotEmpty)
        Padding(
          padding: EdgeInsetsDirectional.only(bottom: 12.h),
          child: StaleDataNotice(
            message: controller.errorMessage.value,
            onRetry: controller.load,
          ),
        ),
      if (!controller.installed.value) ...<Widget>[
        _notice(isDark, 'warehouses_not_installed'.tr),
        SizedBox(height: 12.h),
      ],
      _sectionHeading('your_warehouses'.tr, isDark),
      SizedBox(height: 4.h),
      Text(
        'warehouses_are_walked_in_order'.tr,
        style: pRegular12.copyWith(
          color: isDark
              ? DarkThemeColor.cSecondaryText
              : AppColor.cDarkGreyFont,
        ),
      ),
      SizedBox(height: 10.h),
      if (list.isEmpty)
        /* `EmptyState` BUILDS ITS OWN `CustomScrollView`, so inside a `ListView`
           it has no bounded height and the build fails outright. The bound is
           the same one `stock_hold_screen` gives it, and it is the shared widget
           rather than a local sentence because `screen_state_census_test`
           measures the state THROUGH that widget -- an inline `Text` would read
           as a screen with no empty state at all. */
        SizedBox(
          height: MediaQuery.of(context).size.height * .5,
          child: Center(
            child: EmptyState(
              message: 'no_warehouses_yet'.tr,
              icon: Icons.warehouse_outlined,
            ),
          ),
        )
      else
        ...list.warehouses.map((Warehouse w) => _warehouseCard(w, isDark)),
      if (stock.products.isNotEmpty) ...<Widget>[
        SizedBox(height: 20.h),
        _sectionHeading(
          widget.productName == null || widget.productName!.isEmpty
              ? 'where_the_units_are'.tr
              : widget.productName!,
          isDark,
        ),
        SizedBox(height: 10.h),
        ...stock.products.map(
          (WarehouseProductStock p) => _productCard(p, isDark),
        ),
        if (stock.hasMore) ...<Widget>[
          SizedBox(height: 12.h),
          _loadMoreButton(isDark),
        ],
      ],
    ];
  }

  PreferredSizeWidget _appBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark
          ? DarkThemeColor.cBackGround
          : AppColor.cBackGround,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Semantics(
        header: true,
        child: Text(
          'warehouses'.tr,
          style: pSemiBold18.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      actions: <Widget>[
        /// `INV-003` — THE STORE-WIDE STOCKTAKE, REACHED FROM THE OTHER STORE-WIDE STOCK SCREEN.
        ///
        /// **IT WAS WRITTEN AS A FOURTH CIRCLE IN THE CATALOGUE ROW FIRST AND MEASURED OUT OF IT.**
        /// That row is `Expanded(search)` plus `kMinInteractiveDimension` controls, and `Expanded`
        /// cannot overflow — it just takes what is left — so a fourth control fails nothing and
        /// quietly eats the search field: measured on the mounted screen, 99.7dp at 375, **88.0dp
        /// at the app's own 360 ScreenUtil design width**, and 56.9dp at 320, which is the search
        /// icon and nothing else. `products_screen.dart` records the three figures beside the
        /// decision and `test/ui/catalogue_control_row_width_test.dart` fails if they narrow again.
        ///
        /// **HERE IS WHERE IT BELONGS ANYWAY, and not only because there is room.** This screen and
        /// the stocktake screen answer the two halves of one question about the same paginated
        /// catalogue — *which building the units are in* and *how many are really there* — and a
        /// merchant who has opened the stock area to look at figures is the merchant who wants to
        /// correct one. The PER-PRODUCT entry is somewhere else on purpose: `product_detail_screen`,
        /// beside the `product_stock` row a count corrects, which is what somebody standing at a
        /// shelf with one product in their hand is actually looking at.
        ///
        /// **NAMED, NOT ICON-ONLY-AND-SILENT.** `Semantics(button: true, label: ...)` with a
        /// `tooltip` of the same words: an `IconButton` in an app bar is the shape this app's own
        /// `icon_button_names_test` census exists for, and the catalogue row's filter control
        /// shipped with no accessible name at all until `P2.5-A11Y` measured it.
        Semantics(
          button: true,
          label: 'count_the_shelf'.tr,
          child: IconButton(
            tooltip: 'count_the_shelf'.tr,
            onPressed: () => Get.to(() => const StocktakeScreen()),
            icon: Icon(
              Icons.checklist,
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
        ),
      ],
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

  /// The installation has no warehouse dimension. A FULL-SCREEN statement rather
  /// than a row, because there is nothing else on this screen to show.
  Widget _notInstalled(bool isDark) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w),
        child: EmptyState(
          message: controller.errorMessage.value.isEmpty
              ? 'warehouses_not_installed'.tr
              : controller.errorMessage.value,
          icon: Icons.warehouse_outlined,
        ),
      ),
    );
  }

  Widget _notice(bool isDark, String message) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : AppColor.cLight,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: pRegular12.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
        ),
      ),
    );
  }

  Widget _warehouseCard(Warehouse warehouse, bool isDark) {
    final List<String> badges = <String>[
      if (warehouse.isDefault) 'default_warehouse'.tr,
      if (!warehouse.isActive) 'warehouse_inactive'.tr,
    ];

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      decoration: _cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  warehouse.name,
                  style: pSemiBold14.copyWith(
                    color: isDark ? DarkThemeColor.cText : AppColor.cText,
                  ),
                ),
              ),
              if (warehouse.code != null)
                Text(
                  warehouse.code!,
                  style: pRegular12.copyWith(
                    color: isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont,
                  ),
                ),
            ],
          ),
          if (warehouse.address != null) ...<Widget>[
            SizedBox(height: 4.h),
            Text(
              warehouse.address!,
              style: pRegular12.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
          ],
          if (badges.isNotEmpty) ...<Widget>[
            SizedBox(height: 8.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: badges.map((String b) => _badge(b, isDark)).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _productCard(WarehouseProductStock product, bool isDark) {
    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      decoration: _cardDecoration(isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  product.name,
                  style: pSemiBold14.copyWith(
                    color: isDark ? DarkThemeColor.cText : AppColor.cText,
                  ),
                ),
              ),
              /* THE AUTHORITATIVE TOTAL BESIDE THE BREAKDOWN, so the merchant
                 can see for themselves that the parts add up to the whole. `-`
                 and not `0` where the service has no total to give: a product
                 that is not this store's has NO figure, which is a different
                 thing from a figure of none. */
              Text(
                product.total == null ? '—' : '${product.total}',
                style: pSemiBold14.copyWith(
                  color: isDark ? DarkThemeColor.cText : AppColor.cText,
                ),
              ),
            ],
          ),
          if (product.sku != null) ...<Widget>[
            SizedBox(height: 2.h),
            Text(
              product.sku!,
              style: pRegular10.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
          ],
          if (!product.reconciles) ...<Widget>[
            SizedBox(height: 8.h),
            _notice(isDark, 'warehouse_figures_disagree'.tr),
          ],
          SizedBox(height: 8.h),
          if (product.breakdown.isEmpty)
            Text(
              'nothing_recorded_here'.tr,
              style: pRegular12.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            )
          else
            ...product.breakdown.map(
              (WarehouseAllocation a) => _allocationRow(a, isDark),
            ),
          /*
           * `INV-001` / `INV-003` — THE TWO WRITE ACTIONS, ON THE ROW THEY ACT
           * ON.
           *
           * BOTH ARE OFFERED ON EVERY PRODUCT ROW AND NOT BEHIND A MENU,
           * because the merchant is standing in the warehouse: a count to
           * correct and a pallet to move are the two things they came here to
           * do, and a surface they can read but not act on is the "hidden or
           * unreachable screen" the completion standard names.
           *
           * THE MOVE IS OFFERED EVEN WHEN NOTHING IS RECORDED YET, because the
           * DEFAULT warehouse holds the whole stock as its derived remainder
           * until something is allocated — so moving out of it is exactly how a
           * merchant records their first pallet, and hiding the action on an
           * empty breakdown would hide the only way to fill one.
           */
          SizedBox(height: 10.h),
          Row(
            children: <Widget>[
              Expanded(
                child: _writeAction(
                  label: 'set_stock_here'.tr,
                  icon: Icons.edit_outlined,
                  isDark: isDark,
                  onTap: () => _openWriteSheet(
                    product: product,
                    mode: WarehouseWriteMode.set,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: _writeAction(
                  label: 'move_stock'.tr,
                  icon: Icons.swap_horiz,
                  isDark: isDark,
                  onTap: () => _openWriteSheet(
                    product: product,
                    mode: WarehouseWriteMode.move,
                  ),
                ),
              ),
            ],
          ),
          if (product.variantProduct) ...<Widget>[
            SizedBox(height: 8.h),
            /* A VARIANT SELLS FROM ITS OWN STOCK, and this screen says so
               rather than leaving a merchant to read the product's figures as
               the variant's — the defect `P04-P4-02` gap (c) fixed on the web. */
            Text(
              'variants_hold_their_own_stock'.tr,
              style: pRegular10.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
            ...product.variants.map(
              (WarehouseVariantStock v) => _variantBlock(v, isDark),
            ),
          ],
        ],
      ),
    );
  }

  Widget _variantBlock(WarehouseVariantStock variant, bool isDark) {
    return Padding(
      padding: EdgeInsetsDirectional.only(top: 8.h, start: 8.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  variant.label,
                  style: pMedium12.copyWith(
                    color: isDark ? DarkThemeColor.cText : AppColor.cText,
                  ),
                ),
              ),
              Text(
                '${variant.stock}',
                style: pMedium12.copyWith(
                  color: isDark ? DarkThemeColor.cText : AppColor.cText,
                ),
              ),
            ],
          ),
          ...variant.breakdown.map(
            (WarehouseAllocation a) => _allocationRow(a, isDark),
          ),
        ],
      ),
    );
  }

  /// One warehouse's figure for one line.
  ///
  /// RECORDED AND SELLABLE ARE BOTH SHOWN WHERE THEY DISAGREE, which happens
  /// exactly when a warehouse is over-committed: the service clamps availability
  /// at zero and keeps the negative recorded figure, so printing only one of the
  /// two would either hide the deficit or claim the units are sellable.
  Widget _allocationRow(WarehouseAllocation allocation, bool isDark) {
    final bool deficit = allocation.quantity != allocation.available;

    return Padding(
      padding: EdgeInsetsDirectional.only(top: 6.h),
      child: Semantics(
        /* `container: true` IS LOAD-BEARING. Without it this node merges into
           the product card's, and the composed sentence arrives concatenated
           with the product name, the SKU and the total -- which is the same
           defect as reading the row out in fragments, one level up. */
        container: true,
        label: deficit
            ? '${allocation.name}: ${allocation.quantity} '
                  '(${'sellable_now'.tr}: ${allocation.available})'
            : '${allocation.name}: ${allocation.quantity}',
        child: ExcludeSemantics(
          child: Row(
            children: <Widget>[
              Icon(
                allocation.isDefault
                    ? Icons.home_work_outlined
                    : Icons.warehouse_outlined,
                size: 14.sp,
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  allocation.name,
                  style: pRegular12.copyWith(
                    color: isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (deficit) ...<Widget>[
                Text(
                  '${'sellable_now'.tr} ${allocation.available}',
                  style: pRegular10.copyWith(color: AppColor.cRedText),
                ),
                SizedBox(width: 6.w),
              ],
              Text(
                '${allocation.quantity}',
                style: pMedium12.copyWith(
                  color: deficit
                      ? AppColor.cRedText
                      : (isDark ? DarkThemeColor.cText : AppColor.cText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One write action. `kMinInteractiveDimension` AND NOT a `ScreenUtil`
  /// height: `44.h` resolves to exactly 44.0 on one surface and under the
  /// guideline on another, which this app's own suite has caught once already
  /// on a new control.
  Widget _writeAction({
    required String label,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Obx(
      () => OutlinedButton.icon(
        onPressed: controller.isSaving.value ? null : onTap,
        icon: Icon(
          icon,
          size: 16.r,
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
        label: Text(
          label,
          style: pRegular12.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: Size(44.w, kMinInteractiveDimension),
          padding: EdgeInsets.symmetric(horizontal: 8.w),
        ),
      ),
    );
  }

  /// Open the SET or MOVE sheet for one product and report what came back.
  ///
  /// **THE WAREHOUSE LIST COMES FROM THE BREAKDOWN PAGE AND NOT FROM THE LIST
  /// DOOR**, deliberately: the two doors are fetched separately, and the page
  /// the merchant is reading is the one whose figures the sheet opens at. The
  /// default's id comes from the list, which is the door that declares it.
  Future<void> _openWriteSheet({
    required WarehouseProductStock product,
    required WarehouseWriteMode mode,
  }) async {
    final List<Warehouse> warehouses =
        controller.stock.value.warehouses.isNotEmpty
        ? controller.stock.value.warehouses
        : controller.list.value.warehouses;

    final bool? saved = await showWarehouseWriteSheet(
      context: context,
      mode: mode,
      product: product,
      warehouses: warehouses,
      defaultWarehouseId: controller.list.value.defaultWarehouseId,
      /* THE REASON IS READ BACK OUT OF THE CONTROLLER AFTER THE SAVE. The
         boolean alone cannot tell a merchant which of six refusals happened,
         and a sheet that printed one generic sentence for all six is the shape
         `denial_not_empty_success_test` exists to catch. */
      failureReason: () => controller.writeMessage.value,
      onSave:
          ({
            required int warehouseId,
            required int toWarehouseId,
            required int quantity,
            required int variantId,
          }) => mode == WarehouseWriteMode.move
          ? controller.transfer(
              productId: product.id,
              fromWarehouseId: warehouseId,
              toWarehouseId: toWarehouseId,
              quantity: quantity,
              variantId: variantId,
            )
          : controller.allocate(
              productId: product.id,
              warehouseId: warehouseId,
              quantity: quantity,
              variantId: variantId,
            ),
    );

    if (saved != true || !mounted) return;

    /* THE SERVER'S OWN CONFIRMATION, which the controller kept. Printing ours
       over theirs would mean a merchant reading one of two sentences depending
       on which half of the stack shipped last. */
    final String said = controller.writeSuccess.value;

    if (said.isEmpty) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
  }

  Widget _badge(String text, bool isDark) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cBackGround : AppColor.cButton,
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        text,
        style: pRegular10.copyWith(
          color: isDark ? DarkThemeColor.cText : AppColor.cLabel,
        ),
      ),
    );
  }

  Widget _loadMoreButton(bool isDark) {
    return Obx(() {
      if (controller.isLoadingMore.value) {
        return Center(
          child: SizedBox(
            height: 24.h,
            width: 24.h,
            child: CircularProgressIndicator(
              strokeWidth: 2.w,
              color: AppColor.themeNavyBlueColor,
            ),
          ),
        );
      }

      return Center(
        child: Semantics(
          button: true,
          label: 'show_more_products'.tr,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.loadMore,
            child: Container(
              constraints: BoxConstraints(minHeight: 44.h, minWidth: 120.w),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
                borderRadius: BorderRadius.circular(22.r),
                border: Border.all(
                  color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
                ),
              ),
              child: Text(
                'show_more_products'.tr,
                style: pMedium12.copyWith(
                  color: isDark ? DarkThemeColor.cText : AppColor.blueColor,
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  BoxDecoration _cardDecoration(bool isDark) => BoxDecoration(
    color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
    borderRadius: BorderRadius.circular(12.r),
    border: Border.all(
      color: isDark
          ? DarkThemeColor.cBorder
          : AppColor.cBorder.withValues(alpha: .5),
    ),
  );
}

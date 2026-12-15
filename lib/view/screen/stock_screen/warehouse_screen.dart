import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/stock_controller/warehouse_controller.dart';
import 'package:store_go_app/core/model/warehouse_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `INV-001` / `INV-002` — WHERE THE UNITS ARE, ON A PHONE.
///
/// The web panel has had `warehouses` and `warehouses/stock` since `INV-001`.
/// This is their twin, and it is deliberately READ ONLY: it answers *where is
/// it*, which is the question the building a merchant is standing in asks. The
/// allocation and transfer writes stay on the web panel, where `INV-003`'s own
/// refusal set and the two MySQL concurrency harnesses live.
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
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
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
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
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
          color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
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
        ...stock.products
            .map((WarehouseProductStock p) => _productCard(p, isDark)),
        if (stock.hasMore) ...<Widget>[
          SizedBox(height: 12.h),
          _loadMoreButton(isDark),
        ],
      ],
    ];
  }

  PreferredSizeWidget _appBar(bool isDark) {
    return AppBar(
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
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
            ...product.breakdown
                .map((WarehouseAllocation a) => _allocationRow(a, isDark)),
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
          ...variant.breakdown
              .map((WarehouseAllocation a) => _allocationRow(a, isDark)),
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

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/add_product_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/screen/product_screen/add_new_product_screen.dart';
import 'package:store_go_app/view/screen/product_screen/product_widget.dart';
import 'package:store_go_app/view/screen/stock_screen/stock_hold_screen.dart';
import 'package:store_go_app/view/screen/stock_screen/warehouse_screen.dart';
import 'package:store_go_app/view/widget/app_dialog.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../../core/model/create_product_model.dart';
import '../../new_widgets/date_filter.dart';
import '../../new_widgets/search_widget.dart';
import '../../new_widgets/shimmer.dart';
import '../../widget/common_appbar_widget.dart';
import 'product_detail_screen.dart';

class ProductsScreen extends StatefulWidget {
  final bool isBack;
  const ProductsScreen({super.key, required this.isBack});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> with AutomaticKeepAliveClientMixin {
  final ProductController productController = Get.find<ProductController>();
  final AddProductController addProductController = Get.put(AddProductController());
  final ScrollController scrollController = ScrollController();
  bool _isFirstLoad = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isFirstLoad) {
        _isFirstLoad = false;
        productController.currantPage.value = 1;
        productController.isScroll.value = true;
        productController.imageBaseUrl.value =
            Prefs.getString(AppConstant.imageUrl);
        addProductController.category.value = '';
        addProductController.categoryId.value = '';

        productController.filterCategory.value = '';
        productController.filterCategoryId.value = '';

        productController.errorMessage.value = '';

        getData();
      }
    });

    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (productController.listMode.value != ProductListMode.normal) {
      return;
    }

    if (!productController.isScroll.value) return;
    if (productController.isLoading.value) return;

    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200) {
      productController.currantPage.value += 1;

      productController.getProductData(
        productController.currantPage.value,
      );
    }
  }

  Future<void> getData() async {
    await productController.getProductData(1);

    if (addProductController.categoryTypeList.isEmpty) {
      await addProductController.getCreateProductData(
        isUpdate: false,
      );
    }
  }

  Future<void> _fetchInitialData() async {
    final mode = productController.listMode.value;
    final searchQuery = productController.searchQuery.value.trim();
    final categoryId = productController.filterCategoryId.value;

    productController.errorMessage.value = '';
    productController.currantPage.value = 1;

    if (mode == ProductListMode.search &&
        searchQuery.isNotEmpty) {
      productController.isScroll.value = false;

      await productController.searchProductName(searchQuery);
      return;
    }

    if (mode == ProductListMode.category &&
        categoryId.isNotEmpty) {
      productController.isScroll.value = false;
      productController.productList.clear();

      await productController.searchProductData(categoryId);
      return;
    }

    productController.listMode.value = ProductListMode.normal;
    productController.searchQuery.value = '';
    productController.isScroll.value = true;
    productController.productList.clear();

    await productController.getProductData(1);
  }

  Future<void> _showCategoryFilterBottomSheet() async {
    if (addProductController.categoryTypeList.isEmpty) return;

        final isDark = Theme.of(context).brightness == Brightness.dark;;

    final cardBg =
    isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;

    final backgroundColor =
    isDark ? DarkThemeColor.cBackGround : const Color(0xFFF5F6F8);

    final primaryText =
    isDark ? Colors.white : AppColor.cText;

    final secondaryText =
    isDark ? Colors.grey.shade400 : AppColor.cFont;

    final borderColor =
    isDark ? DarkThemeColor.cBorder : AppColor.cBorder;

    String selectedCategoryId =
        productController.filterCategoryId.value;

    final selected = await showModalBottomSheet<Category?>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28.r),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    verticalSpace(10.h),

                    Container(
                      width: 42.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: borderColor,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                    ),

                    verticalSpace(18.h),

                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Row(
                        children: [
                          Container(
                            width: 42.w,
                            height: 42.w,
                            decoration: BoxDecoration(
                              color: AppColor.themeNavyBlueColor
                                  .withValues(alpha: .10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.filter_list_rounded,
                              color: AppColor.themeNavyBlueColor,
                              size: 22.sp,
                            ),
                          ),

                          horizontalSpace(12.w),

                          Expanded(
                            child: Text(
                              'filter_by_category'.tr,
                              style: TextStyle(
                                fontSize: 17.sp,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
                            ),
                          ),

                          TextButton(
                            onPressed: () {
                              selectedCategoryId = '';

                              addProductController.category.value = '';
                              addProductController.categoryId.value = '';

                              productController.filterCategory.value = '';
                              productController.filterCategoryId.value = '';

                              productController.searchQuery.value = '';
                              productController.listMode.value = ProductListMode.normal;

                              productController.currantPage.value = 1;
                              productController.isScroll.value = true;

                              productController.searchResults.clear();
                              productController.categoryResults.clear();
                              productController.searchTotal.value = 0;
                              productController.searchController.clear();

                              productController.errorMessage.value = '';

                              Navigator.pop(sheetContext);
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10.w,
                                vertical: 6.h,
                              ),
                              minimumSize: Size.zero,
                              /// P2.5-A11Y. `shrinkWrap` here measured the Reset control at
                              /// 51.4x**31.0** in English and 90.1x**31.0** in Arabic -- below
                              /// Material's 48 and Apple HIG's 44, on the only way to clear a
                              /// category filter. `padded` is Material's own version of the
                              /// decision `SmallCommonIconButton` documents: the TAP TARGET grows
                              /// to 48 and the painted button does not, because `minimumSize` is
                              /// still `Size.zero` and the padding above is unchanged. Found by
                              /// `androidTapTargetGuideline` against the opened sheet; no widget
                              /// test could see it, because `tester.tap` hits 31dp perfectly.
                              tapTargetSize:
                              MaterialTapTargetSize.padded,
                            ),
                            child: Text(
                              'reset'.tr,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColor.themeNavyBlueColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    verticalSpace(16.h),

                    Divider(
                      height: 1,
                      color: borderColor.withValues(alpha: .6),
                    ),

                    verticalSpace(8.h),

                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.fromLTRB(
                          16.w,
                          8.h,
                          16.w,
                          20.h,
                        ),
                        itemCount:
                        addProductController.categoryTypeList.length,
                        separatorBuilder: (_, __) =>
                            verticalSpace(8.h),
                        itemBuilder: (context, index) {
                          final cat =
                          addProductController.categoryTypeList[index];

                          final categoryId =
                              cat.id?.toString() ?? '';

                          final isSelected =
                              selectedCategoryId == categoryId;

                          return InkWell(
                            borderRadius:
                            BorderRadius.circular(14.r),
                            onTap: () {
                              selectedCategoryId = categoryId;

                              setModalState(() {});

                              Navigator.pop(
                                sheetContext,
                                cat,
                              );
                            },
                            child: AnimatedContainer(
                              duration:
                              const Duration(milliseconds: 180),
                              padding: EdgeInsets.symmetric(
                                horizontal: 14.w,
                                vertical: 13.h,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColor.themeNavyBlueColor
                                    .withValues(alpha: .08)
                                    : cardBg,
                                borderRadius:
                                BorderRadius.circular(14.r),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColor.themeNavyBlueColor
                                      : borderColor,
                                  width: isSelected ? 1.3 : 0.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38.w,
                                    height: 38.w,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColor.themeNavyBlueColor
                                          .withValues(alpha: .12)
                                          : (isDark
                                          ? Colors.white.withValues(alpha: .05)
                                          : Colors.grey.withValues(alpha: .08)),
                                      borderRadius:
                                      BorderRadius.circular(10.r),
                                    ),
                                    child: Icon(
                                      Icons.category_outlined,
                                      size: 19.sp,
                                      color: isSelected
                                          ? AppColor.themeNavyBlueColor
                                          : secondaryText,
                                    ),
                                  ),

                                  horizontalSpace(12.w),

                                  Expanded(
                                    child: Text(
                                      cat.name ?? '',
                                      maxLines: 1,
                                      overflow:
                                      TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: primaryText,
                                      ),
                                    ),
                                  ),

                                  AnimatedSwitcher(
                                    duration:
                                    const Duration(milliseconds: 180),
                                    child: isSelected
                                        ? Container(
                                      key: const ValueKey('selected'),
                                      width: 26.w,
                                      height: 26.w,
                                      decoration: BoxDecoration(
                                        color: AppColor
                                            .themeNavyBlueColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.check,
                                        size: 17.sp,
                                        color: Colors.white,
                                      ),
                                    )
                                        : Container(
                                      key: const ValueKey('unselected'),
                                      width: 26.w,
                                      height: 26.w,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: borderColor,
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (selected != null) {
      final categoryId = selected.id?.toString() ?? '';

      addProductController.category.value =
          selected.name ?? '';

      addProductController.categoryId.value =
          categoryId;

      productController.filterCategory.value =
          selected.name ?? '';

      productController.filterCategoryId.value =
          categoryId;

      productController.isScroll.value = false;
      productController.currantPage.value = 1;
      productController.searchController.clear();
      productController.searchQuery.value = '';

      productController.searchResults.clear();
      productController.searchTotal.value = 0;

      productController.errorMessage.value = '';

      productController.isLoading.value = true;
      try {
        await productController.searchProductData(
          categoryId,
        );
      } finally {
        productController.isLoading.value = false;
      }
    }
  }

  Future<void> _clearCategoryFilter() async {
    addProductController.category.value = '';
    addProductController.categoryId.value = '';

    productController.filterCategory.value = '';
    productController.filterCategoryId.value = '';

    productController.searchQuery.value = '';
    productController.searchController.clear();

    productController.searchResults.clear();
    productController.searchTotal.value = 0;

    productController.listMode.value = ProductListMode.normal;
    productController.currantPage.value = 1;
    productController.isScroll.value = true;

    productController.productList.clear();

    await _fetchInitialData();
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar:  simpleAppBar(
          isBold: true,
          title: "products".tr,
          label: "new_product".tr,
          onNewLabelTap: () => Get.to(
                  () => const AddNewProductScreen(isUpdate: false)),
        ),
        backgroundColor: isDark  ? DarkThemeColor.cBackGround : AppColor.cLight,
        body: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SearchRowWidget(
                      context: context,
                      controller: productController.searchController,
                      hint: 'search'.tr,
                      onChanged: productController.onProductSearchChanged,
                      onClear: () {
                        productController.clearSearch();
                      },
                    ),
                  ),

                  horizontalSpace(10.w),
                  Obx(() {

                    final hasFilter =
                        productController.filterCategoryId.value.isNotEmpty;
                    /// P2.5-A11Y. TWO DEFECTS ON ONE CONTROL, both measured against a mounted
                    /// screen by `labeledTapTargetGuideline` and `androidTapTargetGuideline`:
                    /// it had NO ACCESSIBLE NAME AT ALL, and it was 44x44 against Material's 48.
                    ///
                    /// WHY THE EXISTING CENSUS MISSED IT. `test/a11y/icon_button_names_test.dart`
                    /// walks `lib/` for icon-only **`IconButton`** widgets. This is a
                    /// `GestureDetector` wrapping a `Container` with an `Icon` -- the same defect
                    /// in a spelling that census does not look for, which is the dangerous-set
                    /// failure this project keeps meeting. Driving the real screen through the
                    /// framework's own guideline finds it whatever it is built from.
                    ///
                    /// WHAT A MERCHANT HEARD BEFORE: nothing. This is the only way to filter the
                    /// catalogue by category, and with TalkBack or VoiceOver it announced no name,
                    /// so it was indistinguishable from any other unlabelled tap area.
                    ///
                    /// `filter_by_category` ALREADY EXISTED in both `ar.dart` and `en.dart`, so
                    /// the name needed no new key and the two maps stay symmetric at 819.
                    ///
                    /// THE HIT AREA GROWS AND THE CIRCLE DOES NOT -- `SmallCommonIconButton`'s
                    /// decision and its reasoning: enlarging the painted box would overturn a
                    /// visual decision somebody made, while enlarging the hit area fixes the
                    /// accessibility defect and changes nothing a merchant sees.
                    /// `HitTestBehavior.opaque` is what makes the transparent margin tappable;
                    /// without it the gesture fires only over the painted child and the SizedBox
                    /// is decoration -- the way this fix is usually written wrong, and it looks
                    /// identical on screen.
                    return Semantics(
                      button: true,
                      label: 'filter_by_category'.tr,
                      child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _showCategoryFilterBottomSheet,
                      child: SizedBox(
                        height: kMinInteractiveDimension,
                        width: kMinInteractiveDimension,
                        child: Center(
                      child: Container(
                        height: 44.h,
                        width: 44.h,
                        decoration: BoxDecoration(
                          color: hasFilter
                              ? AppColor.themeNavyBlueColor
                              : (isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite),
                          borderRadius: BorderRadius.circular(22.r),
                          border: Border.all(
                            color: hasFilter
                                ? AppColor.themeNavyBlueColor
                                : (isDark ? DarkThemeColor.cBorder : AppColor.cBorder.withValues(alpha: .5)),
                          ),
                        ),
                        child: Icon(
                          Icons.filter_list,
                          color: hasFilter
                              ? AppColor.cWhite
                              : (isDark ? Colors.grey.shade400 : AppColor.cFont),
                        ),
                      ),
                        ),
                      ),
                      ),
                    );
                  }),

                  /// `INV-002` -- THE STORE-WIDE RESERVED-STOCK SCREEN, reached from the catalogue.
                  ///
                  /// WHY HERE. The server published three admin doors for reserved stock and no
                  /// copy of this app called any of them, so what a merchant had promised was
                  /// visible only in a desktop browser. `simpleAppBar` has no actions slot and the
                  /// drawer's entries each need an image asset, so this sits beside the filter
                  /// control -- the same spelling, deliberately: `Semantics` + an opaque
                  /// `GestureDetector` over a `kMinInteractiveDimension` box with a 44dp circle
                  /// inside it, which is the shape `androidTapTargetGuideline` already accepts on
                  /// this screen and the one the filter control was corrected INTO.
                  ///
                  /// GATED ON THE READ NAME. `Manage Products` is what `StockHoldApiController`
                  /// asks to list holds; the write doors ask `Edit Products`, which the screen
                  /// itself checks. `mayOffer` lets it through when this app holds no permission
                  /// list at all, leaving the server as the decision.
                  if (MerchantPermissions.current
                      .mayOffer(Permissions.manageProducts)) ...[
                    horizontalSpace(10.w),
                    Semantics(
                      button: true,
                      label: 'reserved_stock'.tr,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Get.to(() => const StockHoldScreen()),
                        child: SizedBox(
                          height: kMinInteractiveDimension,
                          width: kMinInteractiveDimension,
                          child: Center(
                            child: Container(
                              height: 44.h,
                              width: 44.h,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? DarkThemeColor.cCardBackground
                                    : AppColor.cWhite,
                                borderRadius: BorderRadius.circular(22.r),
                                border: Border.all(
                                  color: isDark
                                      ? DarkThemeColor.cBorder
                                      : AppColor.cBorder.withValues(alpha: .5),
                                ),
                              ),
                              child: Icon(
                                Icons.lock_outline,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : AppColor.cFont,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // `INV-001` / `INV-002` — WHERE THE UNITS ARE, beside what is
                    // RESERVED. The two answer different questions and the web panel has
                    // always had both: `stock-holds` says how many units are promised,
                    // `warehouses` says which building they are in. Same read permission,
                    // same `Semantics` + opaque `GestureDetector` over a
                    // `kMinInteractiveDimension` box with a 44dp circle inside it, which is
                    // the shape `androidTapTargetGuideline` already accepts on this screen.
                    //
                    // STORE-WIDE AND NOT PER PRODUCT, because the breakdown screen is
                    // paginated over the catalogue: a merchant walking a warehouse wants the
                    // shelf, not one SKU. The per-product form of the same screen exists and
                    // takes `productId`.
                    horizontalSpace(10.w),
                    Semantics(
                      button: true,
                      label: 'warehouses'.tr,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Get.to(() => const WarehouseScreen()),
                        child: SizedBox(
                          height: kMinInteractiveDimension,
                          width: kMinInteractiveDimension,
                          child: Center(
                            child: Container(
                              height: 44.h,
                              width: 44.h,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? DarkThemeColor.cCardBackground
                                    : AppColor.cWhite,
                                borderRadius: BorderRadius.circular(22.r),
                                border: Border.all(
                                  color: isDark
                                      ? DarkThemeColor.cBorder
                                      : AppColor.cBorder.withValues(alpha: .5),
                                ),
                              ),
                              child: Icon(
                                Icons.warehouse_outlined,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : AppColor.cFont,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // `INV-003` — COUNT THE SHELF IS **NOT** A FOURTH CONTROL HERE, AND THAT IS
                    // A MEASUREMENT RATHER THAN A PREFERENCE.
                    //
                    // It was written as one first. This Row is `Expanded(SearchRowWidget)` plus
                    // `kMinInteractiveDimension` boxes and 10dp gaps inside `horizontal: 20.w`
                    // padding, and `Expanded` cannot overflow -- it simply takes what is left --
                    // so nothing fails and the row looks fine in a screenshot of a wide phone.
                    // What it costs is the search field, measured on the mounted screen with four
                    // controls:
                    //
                    //     375dp surface -> field 99.7dp
                    //     360dp surface -> field 88.0dp   (the app's OWN ScreenUtil design width)
                    //     320dp surface -> field 56.9dp
                    //
                    // 56.9dp is the search icon and nothing else, and 88dp is the figure on the
                    // width this app is designed against. So the fourth control was removed and
                    // the store-wide stocktake is reached from `WarehouseScreen`'s app bar, where
                    // there is room for a NAMED action instead of a fourth unlabelled circle; the
                    // PER-PRODUCT entry is on `product_detail_screen`, beside the figure a count
                    // corrects, which is where a merchant standing at the shelf is looking.
                    //
                    // `test/ui/catalogue_control_row_width_test.dart` holds those three numbers and
                    // fails if the field narrows again, so a fifth -- or this fourth -- cannot
                    // arrive silently. The drawer was the other candidate and is genuinely closed:
                    // `MyDrawerController.drawerItem` keys every entry to a `DefaultImages` PNG
                    // and a named route, so an entry there needs an asset that does not exist.
                  ],
                ],
              ),

              verticalSpace(24.h),

              Expanded(
                child: Obx(() {
                  final products =
                  productController.listMode.value == ProductListMode.search
                      ? productController.searchResults
                      : productController.listMode.value == ProductListMode.category
                      ? productController.categoryResults
                      : productController.productList;

                  if (productController.isDataAvailable2.value) {
                    return const ShimmerList(
                      leading: ShimmerLeading.square,
                      lines: 3,
                    );
                  }

                  if (productController.isLoading.value &&
                      productController.currantPage.value == 1) {
                    return const ShimmerGrid();
                  }

                  if (productController.errorMessage.isNotEmpty &&
                      products.isEmpty) {
                    return RefreshIndicator(
                      backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
                      onRefresh: _fetchInitialData,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * .6,
                            child: Center(
                              child: ErrorState(
                                message: productController.errorMessage.value,
                                onRetry: _fetchInitialData,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (products.isEmpty) {
                    return RefreshIndicator(
                      backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
                      onRefresh: _fetchInitialData,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * .6,
                            child: Center(
                              child: EmptyState(
                                message: "no_products_found".tr,
                                icon: Icons.production_quantity_limits,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return RefreshIndicator(
                    backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
                    onRefresh: _fetchInitialData,
                    child: CustomScrollView(
                      controller: scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        /*
                         * WS K. THE CATALOGUE IS NOT EMPTY AND THE LAST REFRESH
                         * FAILED.
                         *
                         * The branch above handles error-AND-empty with
                         * `ErrorState`. This is the other half: `getProductData`
                         * clears `productList` only inside `onSuccess`, so a
                         * failed page-1 refresh leaves the PREVIOUS rows on
                         * screen. Keeping them is right; saying nothing was not
                         * -- after the three-second toast the screen was
                         * indistinguishable from a successful refresh, and the
                         * header's total was the old total.
                         *
                         * NORMAL MODE ONLY, and that is measured rather than
                         * cautious: `searchProductData` clears `searchResults`
                         * in its failure limb and `searchProductByCategory`
                         * clears `categoryResults` before the request, so
                         * error-with-rows cannot arise in either mode. The
                         * notice there could only ever be wrong.
                         *
                         * `getProductData` already clears `errorMessage` at
                         * request start, so this leaves on the next attempt
                         * without a controller change.
                         */
                        if (productController.listMode.value ==
                                ProductListMode.normal &&
                            productController.errorMessage.value.isNotEmpty)
                          SliverToBoxAdapter(
                            child: StaleDataNotice(
                              message: productController.errorMessage.value,
                              onRetry: _fetchInitialData,
                            ),
                          ),
                        // Header
                        SliverToBoxAdapter(
                          child: Padding(
                            // GAP-1080: same flush-heading defect as the orders screen — the
                            // products list's own heading sat at x=0 with its first glyph clipped,
                            // because `sectionHeaderWithFilterWidget` carries no horizontal inset
                            // and `allProductsListItemWidget` supplies its own x=20.w gutter. Match
                            // it at the call site (not the shared widget) so no caller doubles.
                            padding: EdgeInsets.only(
                              left: 20.w,
                              right: 20.w,
                              bottom: 15.h,
                            ),
                            child: sectionHeaderWithFilterWidget(
                              isFilter: false,
                              num: productController.listMode.value == ProductListMode.search
                                  ? productController.searchTotal.value
                                  : productController.filterCategoryId.value.isNotEmpty
                                  ? productController.productList.length
                                  : (productController.productModel?.data?.total ?? 0),
                              context: context,
                              title: "all_products".tr,
                              filterLabel:
                              productController.filterCategoryId.value.isNotEmpty
                                  ? addProductController.category.value
                                  : "filter_by_category".tr,
                              onFilterTap:
                              productController.filterCategoryId.value.isNotEmpty
                                  ? _clearCategoryFilter
                                  : _showCategoryFilterBottomSheet,
                            ),
                          ),
                        ),

                        // Products Grid
                        SliverPadding(
                          padding: EdgeInsets.only(bottom: 20.h),
                          sliver: SliverGrid(
                            delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                final product = products[index];

                                return allProductsListItemWidget(
                                  productId: product.id.toString(),
                                  trackStock: product.trackStock == 1,
                                  status: product.status ?? 0,
                                  context: context,
                                  imageUrl: product.coverImageUrl ?? '',
                                  categoryName: product.categoryName ?? '',
                                  productName: product.name ?? '',
                                  // P2.5-FLUTTER-PRICE. READS `final_price`, THE SERVER'S OWN
                                  // RESOLVED DISPLAY PRICE -- not `sale_price`.
                                  //
                                  // `sale_price` is the optional DISCOUNT: `->default(0)` in the
                                  // products migration and validated `nullable|numeric|min:0|
                                  // lte:price`. It is 0 for every product nobody has discounted,
                                  // which is the DEFAULT state of every product, so this card
                                  // rendered an em dash where the merchant web printed the price.
                                  //
                                  // `final_price` is already in the response and is already
                                  // resolved server-side: `Api/DashboardController::ProductList`
                                  // strips the expensive `final_price` append and sets the field
                                  // from the product's own `price`, which is exactly what the web
                                  // list and grid print (`ProductDataTable.php:68`,
                                  // `product/list.blade.php:138`). So the two surfaces now show
                                  // the same number by reading the same field, and no pricing
                                  // calculation and no API contract changed.
                                  price:
                                      "${product.finalPrice?.toString() ?? ""}  ${productController.currencySymbol.value}",
                                  stock: product.productStock?.toString() ?? '-',
                                  stockStatus: product.stockStatus,
                                  // P2-07-10: the per-store threshold the web compares against,
                                  // so the two surfaces agree about "out of stock".
                                  outOfStockThreshold: productController
                                      .outOfStockThreshold.value,
                                  rating: product.averageRating?.toDouble() ?? 0.0,
                                  hasVariant: product.variantProduct == 1,
                                  onTap: () => Get.to(
                                        () => ProductDetailScreen(
                                      product: product,
                                      categoryId: product.categoryId?.toString() ?? '',
                                      productId: product.id?.toString() ?? '',
                                      id: product.id.toString(),
                                    ),
                                  ),

                                  viewFun: () => Get.to(
                                        () => ProductDetailScreen(
                                      product: product,
                                      categoryId: product.categoryId?.toString() ?? '',
                                      productId: product.id?.toString() ?? '',
                                      id: product.id.toString(),
                                    ),
                                  ),

                                  showChangeAction: true,

                                  changeFun: () => Get.to(
                                        () => AddNewProductScreen(
                                      isUpdate: true,
                                      status: product.status,
                                      productId: product.id?.toString(),
                                      productName: product.name,
                                      costPrice: product.costPrice,
                                      trending: product.trending?.toString(),
                                      qty: product.productStock?.toString(),
                                      productTax: product.retuenText,
                                      variantName: product.variantAttribute?.toString(),
                                      productCategories: product.categoryName,
                                      categoryId: product.categoryId?.toString(),
                                      discountType: product.discountType,
                                      coverImageUrl: product.coverImageUrl,
                                      //subImageUrls: product.subImages,
                                      price: product.price,
                                      salePrice: product.salePrice,
                                      productDescription: product.description,
                                    ),
                                  ),
                                  deleteFun: () {
                                    AppDialog.showCustomDialog(
                                      context: context,
                                      title: 'delete'.tr,
                                      message: 'deleteProduct'.tr,
                                      lottieAsset: 'assets/lottie/delete_icon.json',
                                      confirmColor: Colors.red,
                                      onConfirm: () async {
                                        await productController.deleteProductData(
                                          productId: product.id.toString(),
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                              childCount: products.length,                            ),
                            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 220.w,
                              crossAxisSpacing: 14.w,
                              mainAxisSpacing: 16.h,
                              mainAxisExtent: 290.h,
                            ),
                          ),
                        ),


                        if (productController.listMode.value ==
                            ProductListMode.normal &&
                            productController.isScroll.value)                          SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 20.h),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: AppColor.themeNavyBlueColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

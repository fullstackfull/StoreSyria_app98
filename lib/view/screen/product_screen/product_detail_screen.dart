import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:store_go_app/view/new_widgets/accessible_rating_bar.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/screen/product_screen/add_rating_screen.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_detail_controller.dart';
import 'package:store_go_app/core/controller/product_controller/add_review_controller.dart';
import '../../../core/model/product_model.dart';
import '../../../utils/helper.dart';
import '../../new_widgets/convert_to_ago.dart';
import '../../new_widgets/shimmer.dart';
import '../../widget/app_dialog.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/core/stock/stock_state.dart';
import 'package:store_go_app/view/screen/stock_screen/stock_hold_screen.dart';
import 'package:store_go_app/view/screen/stock_screen/stocktake_screen.dart';
import 'package:store_go_app/view/screen/product_screen/price_explanation_screen.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';

class ProductDetailScreen extends StatefulWidget {
  final String categoryId;
  final ProductData product;
  final String productId;
  final String id;

  const ProductDetailScreen({
    super.key,
    required this.categoryId,
    required this.productId,
    required this.id,
    required this.product,
  });

  @override
  State<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState
    extends State<ProductDetailScreen> {
  final ProductDetailController productDetailController =
  Get.put(ProductDetailController());

  final AddReviewController reviewController =
  Get.put(AddReviewController());

  final PageController _pageController = PageController();

  int _currentImageIndex = 0;

  @override
  void initState() {
    super.initState();

    productDetailController.setProduct(widget.product);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await productDetailController.getProductDetail(
      widget.productId,
    );

    await reviewController.getReviewData(
      widget.productId,
    );

    if (mounted) {
      setState(() {});
    }
  }

  bool _hasCurrentUserReview() {
    final currentUserId =
    reviewController.userId.value.toString();

    return reviewController.reviewList.any(
          (review) =>
      review.userId?.toString() == currentUserId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final backgroundColor = isDark
        ? DarkThemeColor.cBackGround
        : AppColor.cLight;

    final cardColor = isDark
        ? DarkThemeColor.cCardBackground
        : Colors.white;

    final borderColor = isDark
        ? DarkThemeColor.cBorder
        : const Color(0xFFE9EAEE);

    final primaryTextColor =
    isDark ? Colors.white : AppColor.cText;

    final secondaryTextColor =
    isDark ? Colors.grey.shade400 : AppColor.cFont;

    return Scaffold(
      appBar: simpleAppBar(
        title: 'product_details'.tr,
        label: null,
        isBack: true,
        onNewLabelTap: () {  },
      ),
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: GetBuilder<ProductDetailController>(
          builder: (controller) {
            final ProductData? product = controller.product;

            if (product == null) {
              return const ShimmerDetails(bigImage: true);
            }

            return RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  16.w,
                  10.h,
                  16.w,
                  30.h,
                ),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    _buildImageSlider(
                      cardColor: cardColor,
                      borderColor: borderColor,
                      isDark: isDark,
                    ),

                    verticalSpace(18.h),

                    _buildBasicInfoCard(
                      product: product,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      primaryTextColor:
                      primaryTextColor,
                      secondaryTextColor:
                      secondaryTextColor,
                      isDark: isDark,
                    ),

                    verticalSpace(16.h),

                    _buildPropertiesCard(
                      product: product,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      primaryTextColor:
                      primaryTextColor,
                      secondaryTextColor:
                      secondaryTextColor,
                      isDark: isDark,
                    ),

                    verticalSpace(16.h),

                    _buildStatusCard(
                      product: product,
                      cardColor: cardColor,
                      borderColor: borderColor,
                      primaryTextColor:
                      primaryTextColor,
                      secondaryTextColor:
                      secondaryTextColor,
                      isDark: isDark,
                    ),

                    verticalSpace(16.h),

                    _buildReviewsCard(
                      cardColor: cardColor,
                      borderColor: borderColor,
                      primaryTextColor:
                      primaryTextColor,
                      secondaryTextColor:
                      secondaryTextColor,
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
  Widget _buildSvgImage(String url, Color background) {
    return SvgPicture.network(
      url,
      fit: BoxFit.contain,
      placeholderBuilder: (context) {
        return Container(color: background);
      },
    );
  }

  Widget _buildImageSlider({
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final images = productDetailController.getProductImages();

    final imageBackground = isDark
        ? Colors.white.withValues(alpha: .05)
        : const Color(0xFFF3F4F6);

    if (images.isEmpty) {
      return SizedBox(
        width: double.infinity,
        height: 250.h,
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 55.sp,
          color: Colors.grey.shade400,
        ),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 260.h,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(14.r),
            // border: Border.all(color: borderColor),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14.r),
            child: PageView.builder(
              controller: _pageController,
              itemCount: images.length,
              onPageChanged: (index) {
                if (!mounted) return;
                setState(() {
                  _currentImageIndex = index;
                });
              },
              itemBuilder: (context, index) {
                final imageUrl = images[index];
                final isSvg = imageUrl.toLowerCase().trim().endsWith('.svg');

                return Hero(
                  tag: 'product_image_${widget.productId}_$index',
                  child: isSvg
                      ? _buildSvgImage(imageUrl, imageBackground)
                      : CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) {
                      return Container(color: imageBackground);
                    },
                    errorWidget: (context, url, error) {
                      return Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 50.sp,
                          color: Colors.grey.shade400,
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),

        if (images.length > 1)
          Padding(
            padding: EdgeInsets.only(top: 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                images.length,
                    (index) {
                  final isActive = _currentImageIndex == index;

                  return AnimatedContainer(
                    curve: Curves.easeInOut,
                    duration: const Duration(milliseconds: 250),
                    margin: EdgeInsets.symmetric(horizontal: 3.w),
                    width: isActive ? 11.w : 7.w,
                    height: isActive ? 11.w : 7.w,
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColor.themeNavyBlueColor
                          : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // BASIC INFO CARD
  // ============================================================

  Widget _buildBasicInfoCard({
    required ProductData product,
    required Color cardColor,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    final String price = product.price?.toString() ?? '';
    final String salePrice = product.salePrice?.toString() ?? '';
    final String costPrice = product.costPrice?.toString() ?? '';
    final String finalPrice = product.finalPrice?.toString() ?? '';
    final String currency = productDetailController.currencySymbol.value;

    final String productStock =
        product.productStock?.toString() ?? '0';


    return productInfoContainer(
      backgroundColor: cardColor,
      borderColor: borderColor,
      child: Column(
          children: [
            _infoRow(
              label: 'name'.tr,
              value: product.name ?? '-',
              primaryTextColor:
              primaryTextColor,
              secondaryTextColor:
              secondaryTextColor,
              leadingIcon:
              Icons.person_outline,
            ),

            _thinDivider(borderColor),

            _infoRow(
              label: 'price'.tr,
              value: '$price $currency',
              primaryTextColor: primaryTextColor,
              secondaryTextColor: secondaryTextColor,
              leadingIcon: Icons.price_change,
            ),

            if (salePrice.trim().isNotEmpty) ...[
              _thinDivider(borderColor),

              _infoRow(
                label: 'sale_price'.tr,
                value: '$salePrice $currency',
                primaryTextColor: primaryTextColor,
                secondaryTextColor: secondaryTextColor,
                leadingIcon: Icons.price_change_outlined,
              ),
            ],

            // COST PRICE IS NOW CONDITIONAL, exactly as `sale_price` above already is.
            //
            // The server omits `cost_price` from `api/admin/viewproduct` for a principal that does
            // not hold `Manage Products` (P1-SEC-46: it is the store's margin, and the sibling
            // `productlist` endpoint has always gated it). `ProductModel` parses the absent key
            // through `formatPriceRaw(null)`, which returns an EMPTY STRING rather than null -- so
            // this row did not crash, it rendered a labelled blank followed by the currency, which
            // reads as "this product costs nothing" rather than "you may not see this".
            //
            // The row is hidden instead. The same `.trim().isNotEmpty` test the sale-price row
            // uses, so there is one shape on this screen rather than two.
            if (costPrice.trim().isNotEmpty) ...[
              _thinDivider(borderColor),

              _infoRow(
                label: 'cost_price'.tr,
                value: '$costPrice $currency',
                primaryTextColor: primaryTextColor,
                secondaryTextColor: secondaryTextColor,
                leadingIcon: Icons.monetization_on,
              ),
            ],

            _thinDivider(borderColor),

            _infoRow(
              label: 'final_price'.tr,
              value: '$finalPrice $currency',
              primaryTextColor: primaryTextColor,
              secondaryTextColor: secondaryTextColor,
              leadingIcon: Icons.price_check,
            ),

            _thinDivider(borderColor),

            _infoRow(
              label: 'product_stock'.tr,
              value: productStock,
              primaryTextColor:
              primaryTextColor,
              secondaryTextColor:
              secondaryTextColor,
              leadingIcon:
              Icons.inventory_2_outlined,
            ),

            _thinDivider(borderColor),

            /// `INV-002` -- WHAT IS PROMISED OUT OF THIS STOCK, one tap from the figure itself.
            ///
            /// THE ROW ABOVE IS `product_stock`, WHICH IS WHAT THE SHELF HOLDS AND NOT WHAT IS
            /// FREE. `InventoryQuantities::availableUnits()` answers `max(0, recorded - held)`, so
            /// a merchant reading the bigger figure here and a smaller one in their browser had
            /// nothing on any screen of this app able to explain the difference: the reserved-stock
            /// doors were published and no copy of this app called them. This is the explanation,
            /// placed beside the number it qualifies.
            ///
            /// THE PRODUCT AND ITS NAME ARE PASSED BECAUSE THE RESERVE FORM NEEDS BOTH. The web
            /// form picks a product from a dropdown of the catalogue; reaching the form from the
            /// product means there is no second list to keep in step and no picker to get wrong.
            /// The name is for the form's heading only -- the server derives everything it
            /// authorises from the id and the principal.
            if ((product.id ?? 0) > 0 &&
                MerchantPermissions.current
                    .mayOffer(Permissions.manageProducts)) ...[
              Semantics(
                button: true,
                label: 'reserved_stock'.tr,
                child: InkWell(
                  onTap: () => Get.to(
                    () => StockHoldScreen(
                      productId: product.id,
                      productName: product.name ?? '',
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    child: _infoRow(
                      label: 'reserved_stock'.tr,
                      value: 'view'.tr,
                      primaryTextColor: primaryTextColor,
                      secondaryTextColor: secondaryTextColor,
                      leadingIcon: Icons.lock_outline,
                    ),
                  ),
                ),
              ),

              _thinDivider(borderColor),

              /// `INV-003` -- COUNT THIS SHELF, beside the figure a count corrects.
              ///
              /// THE TWO ROWS ABOVE ANSWER *how many are recorded* and *how many are promised
              /// out*. Neither can be CHANGED from anywhere in this app: until the admin API grew
              /// `stocktake`, `stocktake/count` and `stocktake/adjust`, a merchant who counted a
              /// shelf and found the figure wrong had to open a desktop browser to correct it --
              /// and a stock figure nobody can correct from the device they are holding while
              /// standing at the shelf is the figure that stays wrong.
              ///
              /// GATED ON `manageProducts`, WHICH IS THE *READ* HALF OF THE SERVER'S PAIR. The
              /// write half is `Edit Products`, and this app does not test it here on purpose:
              /// the server answers `may_write` for the principal it authenticated, and the screen
              /// shows the figures with the forms withheld and SAYS so. Gating the ENTRY on the
              /// write permission would hide the figures from a merchant entitled to read them,
              /// and gating the FORMS on a local permission list would hide them from a platform
              /// operator and from a tenant owner holding no Laratrust role -- both of whom the
              /// server's own gate admits.
              Semantics(
                button: true,
                label: 'count_the_shelf'.tr,
                child: InkWell(
                  onTap: () => Get.to(
                    () => StocktakeScreen(
                      productId: product.id,
                      productName: product.name ?? '',
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    child: _infoRow(
                      label: 'count_the_shelf'.tr,
                      value: 'view'.tr,
                      primaryTextColor: primaryTextColor,
                      secondaryTextColor: secondaryTextColor,
                      leadingIcon: Icons.checklist,
                    ),
                  ),
                ),
              ),

              _thinDivider(borderColor),

              /// `PRICE-006` -- EXPLAIN THE PRICE, beside the figures that feed it.
              ///
              /// The three rows above answer *how many* and *where*. This one answers *why it
              /// costs what it costs*: the list price, every discount and tax band, and the figure
              /// the engine will actually charge, each reconciled to that charge server-side. It is
              /// READ ONLY -- `ProductPriceExplanationApiController` writes nothing and invents no
              /// figure -- so it is gated on the same `manageProducts` READ name the rows above use,
              /// which is the permission the server door itself requires (`Manage Products`).
              Semantics(
                button: true,
                label: 'explain_the_price'.tr,
                child: InkWell(
                  onTap: () => Get.to(
                    () => PriceExplanationScreen(
                      productId: product.id ?? 0,
                      productName: product.name ?? '',
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    child: _infoRow(
                      label: 'explain_the_price'.tr,
                      value: 'view'.tr,
                      primaryTextColor: primaryTextColor,
                      secondaryTextColor: secondaryTextColor,
                      leadingIcon: Icons.calculate_outlined,
                    ),
                  ),
                ),
              ),

              _thinDivider(borderColor),
            ],

            _infoRow(
              label: 'created_at'.tr,
              value: dateFormatted(
                  date: product.createdAt ?? '',
                  formatType: formatForDateTime(
                      FormatType.dateTime2)),
              primaryTextColor:
              primaryTextColor,
              secondaryTextColor:
              secondaryTextColor,
              leadingIcon:
              Icons.date_range,
            ),
          ]),
    );
  }

  // ============================================================
  // PROPERTIES CARD
  // ============================================================

  Widget _buildPropertiesCard({
    required ProductData product,
    required Color cardColor,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    final String categoryName =
        product.categoryName?.trim() ?? '';

    final String weight =
        product.productWeight?.toString().trim() ?? '';

    final String description =
        product.description?.trim() ?? '';

    return productInfoContainer(
      backgroundColor: cardColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            'additional_properties'.tr,
            style: pSemiBold14.copyWith(
              fontSize: 16.sp,
              color: primaryTextColor,
            ),
          ),

          verticalSpace(5.h),

          _propertyRow(
            icon: Icons.grid_view_rounded,
            title: 'category'.tr,
            subtitle: categoryName.isEmpty
                ? '-'
                : categoryName,
            primaryTextColor:
            primaryTextColor,
            secondaryTextColor:
            secondaryTextColor,
          ),

          _propertyRow(
            icon: Icons.scale,
            title: 'product_weight'.tr,
            subtitle: weight.isEmpty
                ? '-'
                : '$weight kg',
            primaryTextColor:
            primaryTextColor,
            secondaryTextColor:
            secondaryTextColor,
          ),

          _propertyRow(
            icon: Icons.description,
            title: 'description'.tr,
            subtitle: description.isEmpty
                ? '-'
                : description,
            primaryTextColor:
            primaryTextColor,
            secondaryTextColor:
            secondaryTextColor,
            isLast: true,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATUS CARD
  // ============================================================

  Widget _buildStatusCard({
    required ProductData product,
    required Color cardColor,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    final String status =
        product.status?.toString() ?? '0';

    final String trending =
        product.trending?.toString() ?? '0';

    final String stockStatus =
        product.stockStatus
            ?.toString()
            .toLowerCase()
            .trim() ??
            'in_stock';

    final String trackStock =
        product.trackStock?.toString() ?? '0';

    final bool isVisible = status == '1';
    final bool isTrending = trending == '1';

    final bool isTrackStock =
        trackStock == '1' ||
            trackStock.toLowerCase() == 'true';

    // P2-07-10. THE SAME RULE AS THE LIST CARD AND THE WEB. This screen read `stock_status`
    // unconditionally too, and that column is never recomputed when stock drains through an
    // order -- so a sold-out tracked product was labelled In stock here as well.
    //
    // THE THRESHOLD LIMIT RECORDED HERE IS LIFTED, AND IT WAS HONEST WHEN IT WAS WRITTEN. This
    // comment used to say the threshold "is not available on this screen (the detail response
    // does not carry it), so 0 is used [...] A store with a non-zero threshold therefore still
    // sees the list card as authoritative". True at the time: `outOfStockThreshold` was only
    // ever written by a read of the GetStorage cache, so on a first run there was nothing to
    // read. P4-F116 fixed that -- `getProductData()` now lifts `out_of_stock_threshold` off the
    // `productlist` response onto the controller -- and the value is a per-STORE setting rather
    // than a property of any one response, so the controller is its right holder and this screen
    // can simply read it. No API change and no new key on the detail response.
    //
    // WHAT THE LIMIT WAS COSTING: a store with a threshold of 5 and a product at 5 units saw
    // "Out of stock" on the list card and "In stock" here, one tap apart -- two surfaces of the
    // same app disagreeing about the same product, which is the defect class G7 was raised to
    // end.
    //
    // `isRegistered` rather than a bare `Get.find`: this screen is only ever pushed from
    // `products_screen.dart`, where the controller certainly exists, but a screen that takes its
    // product as a constructor argument is one route table away from being reachable without it,
    // and a `Get.find` miss throws. An absent controller gives null, which `resolveStockState()`
    // already reads as this setting's own default of 0 -- exactly what this screen did before.
    final stockState = resolveStockState(
      hasVariant: (product.variantProduct ?? 0) == 1,
      trackStock: isTrackStock,
      productStock: product.productStock,
      stockStatus: stockStatus,
      outOfStockThreshold: Get.isRegistered<ProductController>()
          ? Get.find<ProductController>().outOfStockThreshold.value
          : null,
    );

    final bool isInStock = stockState == StockState.inStock;

    final bool isOutOfStock = stockState == StockState.outOfStock;

    final bool isOnBackorder = stockState == StockState.onBackorder;

    IconData stockIcon;
    String stockLabel;
    Color stockColor;

    if (isInStock) {
      stockIcon =
          Icons.inventory_2_outlined;
      stockLabel = 'in_stock'.tr;
      stockColor =
      const Color(0xFF2E7D32);
    } else if (isOutOfStock) {
      stockIcon =
          Icons.remove_shopping_cart_outlined;
      stockLabel = 'out_of_stock'.tr;
      stockColor =
      const Color(0xFFD32F2F);
    } else if (isOnBackorder) {
      stockIcon =
          Icons.schedule_outlined;
      stockLabel = 'on_backorder'.tr;
      stockColor =
      const Color(0xFFEF6C00);
    } else {
      // `StockState.inVariant`, AND NOTHING ELSE REACHES HERE. The chain above covers the other
      // three states `resolveStockState()` can return, so this branch had exactly one caller --
      // and it printed `stockStatus`, the RAW lower-cased column defaulted to `'in_stock'`
      // thirty lines up. Opening any variant product's detail screen therefore showed the
      // merchant the literal identifier `in_stock` in a grey pill, in BOTH languages: the
      // raw-identifier failure `translation_keys_test` exists to prevent, arriving by a path
      // that file cannot see, because it is not a `.tr` call at all.
      //
      // `'unknown'.tr` was UNREACHABLE and that was measured rather than assumed before it was
      // removed: `stockStatus.isEmpty` needs the payload to send an empty string, and an empty
      // string on an untracked product hits `resolveStockState()`'s own `default:` and comes
      // back `inStock`. `product_detail_stock_card_test` pins that, so if a later change to the
      // state machine makes a fifth state or a different default reach here, a case says so
      // instead of this label quietly becoming wrong.
      //
      // The label is the one the list card's pill and the manual-order picker both use for this
      // state, already in both translation maps. Grey because the app cannot see a variant
      // product's stock at all -- the parent row's `product_stock` is not its stock and neither
      // this response nor `productlist` sends the `product_variants` rows that hold the real
      // figures -- so neither the green nor the red of the three branches above would be true.
      stockIcon = Icons.tune_rounded;
      stockLabel = 'multiple_variants'.tr;
      stockColor = Colors.grey;
    }

    return productInfoContainer(
      backgroundColor: cardColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            'product_status'.tr,
            style: pSemiBold14.copyWith(
              fontSize: 16.sp,
              color: primaryTextColor,
            ),
          ),

          verticalSpace(14.h),

          Wrap(
            spacing: 4.w,
            runSpacing: 8.h,
            children: [
              _statusChip(
                icon: isVisible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                label: isVisible
                    ? 'visible'.tr
                    : 'hidden'.tr,
                color: isVisible
                    ? const Color(0xFF2E7D32)
                    : isDark
                    ? Colors.grey
                    : Colors.grey.shade800,
              ),
              _statusChip(
                icon: isTrending
                    ? Icons.local_fire_department
                    : Icons.local_fire_department_outlined,
                label: isTrending
                    ? 'trending'.tr
                    : 'not trending'.tr,
                color: isTrending
                    ? const Color(0xFFF19210)
                    : isDark
                    ? Colors.grey
                    : Colors.grey.shade800,
              ),

              _statusChip(
                icon: stockIcon,
                label: stockLabel,
                color: stockColor,
              ),

              _statusChip(
                icon: isTrackStock
                    ? Icons.track_changes_rounded
                    : Icons.do_not_disturb_on_outlined,
                label: isTrackStock
                    ? 'tracked'.tr
                    : 'not_tracked'.tr,
                color: isTrackStock
                    ? AppColor.themeGreenColor
                    : isDark
                    ? Colors.grey
                    : Colors.grey.shade800,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REVIEWS CARD
  // ============================================================

  Widget _buildReviewsCard({
    required Color cardColor,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required bool isDark,
  }) {
    return productInfoContainer(
      backgroundColor: cardColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ratings'.tr,
                style: pSemiBold14.copyWith(
                  fontSize: 16.sp,
                  color: primaryTextColor,
                ),
              ),

              Obx(() {
                final hasReview =
                _hasCurrentUserReview();

                return GestureDetector(
                  onTap: hasReview
                      ? null
                      : () {
                    Get.to(
                          () => AddRatingScreen(
                        id: widget.id,
                        categoryId:
                        widget.categoryId,
                        productId:
                        widget.productId,
                        isUpdate: false,
                      ),
                    );
                  },
                  child: Container(
                    // 48dp FLOOR. `vertical: 7.h` around a 12sp line gave this pill 30dp at the
                    // design size and 26.5dp at 320x568 -- the control that opens the review
                    // form, below the 48dp minimum at every size. The constraint grows the pill
                    // and `alignment` centres the icon and label inside it.
                    constraints: const BoxConstraints(
                        minHeight: kMinInteractiveDimension),
                    alignment: Alignment.center,
                    padding:
                    EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 7.h,
                    ),
                    decoration:
                    BoxDecoration(
                      color: hasReview
                          ? Colors.grey
                          .withValues(alpha: 0.12)
                          : AppColor
                          .themeGreenColor
                          .withValues(alpha: 0.1),
                      borderRadius:
                      BorderRadius.circular(
                        20.r,
                      ),
                    ),
                    child: Row(
                      mainAxisSize:
                      MainAxisSize.min,
                      children: [
                        Icon(
                          hasReview
                              ? Icons
                              .check_circle_outline
                              : Icons
                              .rate_review_outlined,
                          size: 16.sp,
                          color: hasReview
                              ? Colors.grey
                              : AppColor
                              .themeGreenColor,
                        ),

                        horizontalSpace(5.w),

                        Text(
                          hasReview
                              ? 'Already Reviewed'.tr
                              : 'write_review'.tr,
                          style:
                          pMedium12.copyWith(
                            color: hasReview
                                ? Colors.grey
                                : AppColor
                                .themeGreenColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),

          verticalSpace(14.h),

          _buildReviewsList(
            primaryTextColor:
            primaryTextColor,
            secondaryTextColor:
            secondaryTextColor,
            borderColor: borderColor,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REVIEWS LIST
  // ============================================================

  Widget _buildReviewsList({
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required Color borderColor,
    required bool isDark,
  }) {
    return Obx(() {
      // The failure branch comes FIRST, and that order is the fix.
      //
      // `/reviewlist` sends `?store_id=`, so repo A now answers 403 on it for
      // a store the caller does not own. Both a denial and a genuinely
      // review-less product leave `reviewList` empty, so testing emptiness
      // first reported "No reviews yet" for a request the server had
      // REFUSED -- an error rendered as an empty success. Only the controller
      // knows which happened, so the view asks it.
      final reviewError =
          reviewController.reviewErrorMessage.value;

      if (reviewError.isNotEmpty) {
        return Padding(
          padding:
          EdgeInsets.symmetric(vertical: 30.h),
          child: Center(
            child: Column(
              children: [
                Icon(
                  Icons.error_outline,
                  size: 42.sp,
                  color: Colors.grey.shade400,
                ),
                verticalSpace(12.h),
                Text(
                  reviewError,
                  textAlign: TextAlign.center,
                  style: pSemiBold14.copyWith(
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      if (reviewController.reviewList.isEmpty) {
        return Padding(
          padding:
          EdgeInsets.symmetric(vertical: 30.h),
          child: Center(
            child: Column(
              children: [
                Icon(
                  Icons.rate_review_outlined,
                  size: 42.sp,
                  color: Colors.grey.shade400,
                ),
                verticalSpace(12.h),
                Text(
                  'no_reviews_yet'.tr,
                  style: pSemiBold14.copyWith(
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return ListView.separated(
        shrinkWrap: true,
        physics:
        const NeverScrollableScrollPhysics(),
        itemCount:
        reviewController.reviewList.length,
        separatorBuilder: (_, __) =>
            verticalSpace(14.h),
        itemBuilder: (context, index) {
          final review =
          reviewController.reviewList[index];

          final currentUserId =
          reviewController.userId.value
              .toString();

          final isMyReview =
              review.userId?.toString() ==
                  currentUserId;

          final time =
              DateTime.tryParse(
                review.createdAt ?? '',
              ) ??
                  DateTime.now();

          final rating =
              double.tryParse(
                review.ratingNo?.toString() ??
                    '0',
              ) ??
                  0;

          final reviewStatus =
              review.status?.toString() ?? '0';

          final isReviewVisible =
              reviewStatus == '1';

          return Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark
                  ? DarkThemeColor
                  .cCardBackground
                  : Colors.white,
              borderRadius:
              BorderRadius.circular(16.r),
              // border: Border.all(
              //   color: borderColor,
              // ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha:
                    isDark ? 0 : 0.03,
                  ),
                  blurRadius: 10,
                  offset:
                  const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42.w,
                      height: 42.w,
                      decoration:
                      BoxDecoration(
                        color: AppColor
                            .themeGreenColor
                            .withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      alignment:
                      Alignment.center,
                      child: Text(
                        (review.userName != null &&
                            review.userName!
                                .trim()
                                .isNotEmpty)
                            ? review.userName!
                            .trim()[0]
                            .toUpperCase()
                            : '?',
                        style:
                        pBold14.copyWith(
                          color: AppColor
                              .themeGreenColor,
                          fontSize: 16.sp,
                        ),
                      ),
                    ),

                    horizontalSpace(10.w),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  review.userName ??
                                      'User',
                                  style:
                                  pSemiBold12
                                      .copyWith(
                                    color:
                                    primaryTextColor,
                                    fontSize:
                                    13.5.sp,
                                  ),
                                  maxLines: 1,
                                  overflow:
                                  TextOverflow
                                      .ellipsis,
                                ),
                              ),

                              // `G4`. A shopper's score is CONTENT, so this reads as one
                              // named node and offers no action. Measured before the change:
                              // `ignoreGestures: true` strips the gestures but leaves five
                              // nodes with no label at all, so the score was never announced
                              // and a reader had five blank stops to walk past.
                              AccessibleRatingBar(
                                rating: rating,
                                itemCount: 5,
                                itemSize: 13.sp,
                                itemBuilder:
                                    (_, __) =>
                                const Icon(
                                  Icons
                                      .star_rounded,
                                  color: Color(
                                    0xFFFFC107,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          verticalSpace(4.h),

                          Row(
                            children: [
                              Icon(
                                Icons
                                    .access_time_rounded,
                                size: 11.sp,
                                color:
                                secondaryTextColor,
                              ),

                              horizontalSpace(
                                  3.w),

                              Text(
                                convertToAgo(
                                    time),
                                style:
                                pRegular10
                                    .copyWith(
                                  color:
                                  secondaryTextColor,
                                ),
                              ),

                              horizontalSpace(
                                  8.w),

                              Container(
                                padding:
                                EdgeInsets
                                    .symmetric(
                                  horizontal:
                                  8.w,
                                  vertical:
                                  3.h,
                                ),
                                decoration:
                                BoxDecoration(
                                  color: (isReviewVisible
                                      ? const Color(
                                    0xFF2E7D32,
                                  )
                                      : Colors
                                      .grey)
                                      .withValues(alpha:
                                      0.1),
                                  borderRadius:
                                  BorderRadius
                                      .circular(
                                    20.r,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize:
                                  MainAxisSize
                                      .min,
                                  children: [
                                    Icon(
                                      isReviewVisible
                                          ? Icons
                                          .visibility_outlined
                                          : Icons
                                          .visibility_off_outlined,
                                      size: 10.sp,
                                      color: isReviewVisible
                                          ? const Color(
                                        0xFF2E7D32,
                                      )
                                          : Colors
                                          .grey
                                          .shade700,
                                    ),

                                    horizontalSpace(
                                        3.w),

                                    Text(
                                      isReviewVisible
                                          ? 'visible'.tr
                                          : 'hidden'.tr,
                                      style:
                                      pMedium12
                                          .copyWith(
                                        fontSize:
                                        9.5.sp,
                                        color: isReviewVisible
                                            ? const Color(
                                          0xFF2E7D32,
                                        )
                                            : Colors
                                            .grey
                                            .shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (review.title != null &&
                    review.title!
                        .isNotEmpty) ...[
                  verticalSpace(10.h),
                  Text(
                    review.title!,
                    style:
                    pSemiBold12.copyWith(
                      color:
                      primaryTextColor,
                      fontSize: 13.sp,
                    ),
                  ),
                ],

                if (review.description != null &&
                    review.description!
                        .isNotEmpty) ...[
                  verticalSpace(6.h),
                  Text(
                    review.description!,
                    style:
                    pRegular12.copyWith(
                      color:
                      secondaryTextColor,
                      height: 1.5,
                    ),
                  ),
                ],

                verticalSpace(10.h),

                Divider(
                  height: 1,
                  thickness: 1,
                  color: borderColor,
                ),

                verticalSpace(6.h),

                /// MODERATION IS OFFERED ON EVERY REVIEW; EDITING AND DELETING STAY ON THE
                /// MERCHANT'S OWN.
                ///
                /// This block used to open with `if (isMyReview)`, so the ONLY review a merchant
                /// could act on from this app was one they had written themselves -- and the
                /// storefront publishes a review only while `status == 1`. An abusive customer
                /// review therefore stayed up, and a pending one stayed down, until somebody
                /// opened a desktop browser.
                ///
                /// WHY HIDE AND NOT EDIT OR DELETE. The server would allow all three on any review
                /// of the store, and the other two are the wrong tools: rewriting a customer's
                /// words and publishing the result under their name is a dishonesty the product
                /// should not offer, and deleting is irreversible where hiding is not. A hidden
                /// review is still on the record and can be published again.
                Row(
                  children: [
                    Obx(() {
                      final bool busy = reviewController
                          .isModerating(review.id?.toString() ?? '');

                      return _reviewActionButton(
                        key: Key(
                          'review-visibility-toggle-${review.id}',
                        ),
                        icon: isReviewVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        label: busy
                            ? 'please_wait'.tr
                            : isReviewVisible
                                ? 'hide_review'.tr
                                : 'publish_review'.tr,
                        color: isReviewVisible
                            ? Colors.grey.shade700
                            : AppColor.themeGreenColor,
                        onTap: busy
                            ? null
                            : () {
                                if (Prefs.getBool(
                                      AppConstant.isDemoMode,
                                    ) ==
                                    true) {
                                  commonToast(
                                    type: AppSnackBarType.info,
                                    AppConstant.demoString,
                                  );
                                  return;
                                }

                                reviewController.toggleReviewVisibility(
                                  reviewId: review.id.toString(),
                                  productId: widget.productId,
                                );
                              },
                      );
                    }),
                    const Spacer(),
                  ],
                ),

                if (isMyReview) ...[
                  verticalSpace(6.h),

                  Row(
                    mainAxisAlignment:
                    MainAxisAlignment.end,
                    children: [
                      _reviewActionButton(
                        icon:
                        Icons.edit_outlined,
                        label: 'edit'.tr,
                        color: AppColor
                            .themeGreenColor,
                        onTap: () {
                          Get.to(
                                () =>
                                AddRatingScreen(
                                  id: widget.id,
                                  categoryId:
                                  widget.categoryId,
                                  productId:
                                  widget.productId,
                                  reviewId:
                                  review.id
                                      .toString(),
                                  isUpdate: true,
                                  rate: rating,
                                  title:
                                  review.title,
                                  description:
                                  review.description,
                                  status:
                                  reviewStatus,
                                ),
                          );
                        },
                      ),

                      horizontalSpace(10.w),

                      _reviewActionButton(
                        icon:
                        Icons.delete_outline,
                        label: 'delete'.tr,
                        color: Colors.red,
                        onTap: () {
                          AppDialog
                              .showCustomDialog(
                            context: context,
                            title:
                            'delete'.tr,
                            message:
                            'are_you_sure_delete_review'
                                .tr,
                            lottieAsset:
                            'assets/lottie/delete_icon.json',
                            confirmColor:
                            Colors.red,
                            onConfirm:
                                () async {
                              await reviewController
                                  .deleteReviewData(
                                reviewId:
                                review.id
                                    .toString(),
                                productId:
                                widget.productId,
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      );
    });
  }

  // ============================================================
  // REVIEW ACTION BUTTON
  // ============================================================

  Widget _reviewActionButton({
    Key? key,
    required IconData icon,
    required String label,
    required Color color,
    /// NULLABLE, so a control with a write in flight is really inert rather than merely looking
    /// it: `InkWell` with a null `onTap` stops responding AND stops reporting itself as tappable
    /// to a screen reader, which a no-op closure would not.
    VoidCallback? onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius:
      BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 10.w,
          vertical: 6.h,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius:
          BorderRadius.circular(20.r),
        ),
        child: Row(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14.sp,
              color: color,
            ),
            horizontalSpace(4.w),
            Text(
              label,
              style: pMedium12.copyWith(
                fontSize: 11.sp,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow({
    required String label,
    required String value,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    IconData? leadingIcon,
  }) {
    return Padding(
      padding:
      EdgeInsets.symmetric(vertical: 9.h),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                if (leadingIcon != null) ...[
                  Icon(
                    leadingIcon,
                    size: 14.sp,
                    color:
                    secondaryTextColor,
                  ),
                  horizontalSpace(4.w),
                ],

                Flexible(
                  child: Text(
                    label,
                    style:
                    pRegular12.copyWith(
                      color:
                      secondaryTextColor,
                      fontSize: 13.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),

          horizontalSpace(10.w),

          Flexible(
            child: Text(
              value,
              textAlign:
              TextAlign.end,
              style:
              pSemiBold12.copyWith(
                color:
                primaryTextColor,
                fontSize: 13.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PROPERTY ROW
  // ============================================================

  Widget _propertyRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    bool isLast = false,
  }) {
    return Column(
      children: [
        ListTile(
          contentPadding:
          EdgeInsets.symmetric(
            vertical: 2.h,
            horizontal: 0,
          ),

          leading: Container(
            padding:
            EdgeInsets.all(7.w),
            decoration: BoxDecoration(
              color: secondaryTextColor
                  .withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 17.sp,
              color:
              secondaryTextColor,
            ),
          ),

          title: Text(
            title,
            style:
            pSemiBold12.copyWith(
              color:
              primaryTextColor,
              fontSize: 13.5.sp,
            ),
          ),

          subtitle: Html(
            data: subtitle,
            style: {
              "body": Style(
                maxLines: 5,
                textOverflow:
                TextOverflow.ellipsis,
                margin: Margins.zero,
                padding:
                HtmlPaddings.zero,
              ),
            },
          ),
        ),

        if (!isLast)
          _thinDivider(
            secondaryTextColor
                .withValues(alpha: 0.12),
          ),
      ],
    );
  }

  // ============================================================
  // STATUS CHIP
  // ============================================================

  Widget _statusChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding:
      EdgeInsets.symmetric(
        horizontal: 12.w,
        vertical: 8.h,
      ),
      decoration: BoxDecoration(
        color:
        color.withValues(alpha: 0.1),
        borderRadius:
        BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15.sp,
            color: color,
          ),

          horizontalSpace(6.w),

          Text(
            label,
            style:
            pMedium12.copyWith(
              color: color,
              fontSize: 12.sp,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _thinDivider(Color color) {
    return Divider(
      height: 1,
      thickness: 1,
      color: color,
    );
  }

  // ============================================================
  // PRODUCT INFO CONTAINER
  // ============================================================

  Widget productInfoContainer({
    required Widget child,
    required Color backgroundColor,
    required Color borderColor,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius:
        BorderRadius.circular(14.r),
        // border: Border.all(
        //   color: borderColor,
        // ),
      ),
      child: child,
    );
  }
}
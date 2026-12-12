import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/core/stock/stock_state.dart';
import '../widget/common_snak_bar_widget.dart';
import 'network_image_widget.dart';

class ProductPickerBottomSheet extends StatefulWidget {
  const ProductPickerBottomSheet({super.key});

  static Future<ProductData?> show(BuildContext context) async {
    final result = await showModalBottomSheet<ProductData>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ProductPickerBottomSheet(),
    );

    final controller = Get.find<ProductController>();

    if (!controller.isClosed) {
      controller.resetProductPickerState();
    }

    return result;
  }


  @override
  State<ProductPickerBottomSheet> createState() =>
      _ProductPickerBottomSheetState();
}

class _ProductPickerBottomSheetState extends State<ProductPickerBottomSheet> {
  final ProductController productController = Get.find<ProductController>();
  final ScrollController scrollController = ScrollController();

  static const Color navyBlue = Color(0xFF172C4E);

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  bool get isSearchMode =>
      productController.listMode.value == ProductListMode.search;

  @override
  void initState() {
    super.initState();

    if (productController.productList.isEmpty &&
        productController.listMode.value == ProductListMode.normal) {
      productController.getProductData(1);
    }

    scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (isSearchMode) return;
    if (!productController.isScroll.value) return;
    if (productController.isLoading.value) return;

    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200) {
      productController.getProductData(
          productController.currantPage.value + 1);
    }
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = isDark ? const Color(0xFF0F1A2E) : Colors.white;
    final textColor = isDark ? Colors.white : navyBlue;
    final secondaryTextColor =
    isDark ? Colors.white70 : const Color(0xFF687386);
    final borderColor = isDark ? Colors.white12 : const Color(0xFFE2E6EC);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, dragController) {
        return Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'select_product'.tr,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        // Accessible name: this control has no visible text.
                        tooltip: 'close'.tr,
                        icon: Icon(Icons.close, color: secondaryTextColor),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: productController.searchController,
                    onChanged: productController.onProductSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'search_product_hint'.tr,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: Obx(() {
                        final loading = productController.isDataAvailable2.value;
                        if (loading) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        }
                        if (productController.searchController.text.isNotEmpty) {
                          return IconButton(
                            // Accessible name: this control has no visible text.
                            tooltip: 'clear'.tr,
                            icon: const Icon(Icons.clear),
                            onPressed: () async {
                              productController.searchController.clear();
                              productController.clearSearch();
                            },
                          );
                        }
                        return const SizedBox.shrink();
                      }),
                      filled: true,
                      fillColor:
                      isDark ? const Color(0xFF18263F) : const Color(0xFFF7F8FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: navyBlue, width: 1.4),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Obx(() {
                    final list = productController.listMode.value == ProductListMode.search
                        ? productController.searchResults
                        : productController.productList;
                    final searching = isSearchMode;

                    final loadingFirstPage = searching
                        ? (productController.isDataAvailable2.value &&
                        list.isEmpty)
                        : (productController.isLoading.value && list.isEmpty);

                    if (loadingFirstPage) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (list.isEmpty) {
                      return Center(
                        child: Text(
                          'no_products_found'.tr,
                          style: TextStyle(color: secondaryTextColor),
                        ),
                      );
                    }

                    final showLoader = !searching && productController.isScroll.value;

                    return ListView.separated(
                      controller: scrollController,
                      padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: list.length + (showLoader ? 1 : 0),
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: borderColor),
                      itemBuilder: (context, index) {
                        if (index >= list.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          );
                        }

                        final product = list[index];

                        final productStock = product.productStock;
                        final isTrack = (product.trackStock ?? 0) == 1;
                        final hasVariant = (product.variantProduct ?? 0) == 1;

                        // P4-F116 / P04-FL-02. THIS SHEET SPENT THE STALE COLUMN TWICE,
                        // AND THE SECOND SPEND SOLD GOODS THAT WERE NOT THERE.
                        //
                        // It read `product.stockStatus` -- the stored `products.stock_status`
                        // column -- unconditionally, exactly as the product list did before
                        // P2-07-10. Here that was worse than a wrong label, because the same
                        // value also drove the gate:
                        //
                        //     final String stock = product.stockStatus ?? '';
                        //     final canSelect =
                        //         stock == 'in_stock' || stock == 'on_backorder';
                        //
                        // `ProductStockService` decrements `product_stock` (and
                        // `product_variants.stock`) with a conditional UPDATE and NEVER
                        // recomputes `stock_status`, so a tracked product sold down to zero
                        // still carries `in_stock`. This sheet therefore OFFERED the sale --
                        // the merchant could put a sold-out product on a manual order while
                        // the product list one screen over called it out of stock. The mirror
                        // case cost them a real sale: a restocked product whose column still
                        // said `out_of_stock` was refused.
                        //
                        // Driven in both directions by
                        // test/ui/manual_order_picker_stock_test.dart, and measured on the
                        // server by tests/Feature/Commerce/ManualOrderPickerStockFieldsTest,
                        // which also pins the half that makes this fix possible at all: the
                        // live figure is ALREADY on the wire, so no API change is needed.
                        //
                        // `resolveStockState()` is not a new rule -- it is the web's own rule
                        // (`product/list.blade.php:115-129`), transcribed under P2-07-10 and
                        // already used by the product list card and the product detail
                        // screen. This sheet was the one surface that never adopted it.
                        final stockState = resolveStockState(
                          hasVariant: hasVariant,
                          trackStock: isTrack,
                          productStock: productStock,
                          stockStatus: product.stockStatus,
                          // The per-store setting, from `productlist`. The controller holds it
                          // across list modes because it is a STORE setting and not a property
                          // of any one response -- `searchProductsByName` does not send it, so
                          // reading it off the row would silently reset the boundary to 0 the
                          // moment the merchant typed in the search box.
                          outOfStockThreshold:
                              productController.outOfStockThreshold.value,
                        );

                        Color getStockColor(StockState state) {
                          switch (state) {
                            case StockState.inStock:
                              return Colors.green;

                            case StockState.onBackorder:
                              return Colors.orange;

                            case StockState.outOfStock:
                              return Colors.red;

                            // NEITHER GREEN NOR RED WOULD BE HONEST. The parent row of a
                            // variant product carries the parent's own `product_stock`, which
                            // is not its stock, and the real quantities live in
                            // `product_variants` rows this endpoint does not send. Grey is the
                            // sheet's existing neutral -- the `not_tracked` chip beside this
                            // one already uses it -- and it claims nothing.
                            case StockState.inVariant:
                              return Colors.grey;
                          }
                        }

                        String getStockLabel(StockState state) {
                          switch (state) {
                            case StockState.inStock:
                              return 'in_stock'.tr;

                            case StockState.onBackorder:
                              return 'on_backorder'.tr;

                            case StockState.outOfStock:
                              return 'out_of_stock'.tr;

                            // The same word the merchant already reads on the product list for
                            // this product, where it replaces the price (`product_widget.dart`
                            // :368). Reusing that key rather than minting one also means there
                            // is no new Arabic string to go missing -- a missing key renders
                            // the ENGLISH on an Arabic screen rather than failing.
                            case StockState.inVariant:
                              return 'multiple_variants'.tr;
                          }
                        }

                        // THE NUMBER IS SHOWN ONLY WHERE IT MEANS SOMETHING. The row used to
                        // print "<label> ($productStock)" always, so an untracked product
                        // whose quantity column nobody maintains read "In Stock (0)", and a
                        // variant product read the parent's 0 while its variants were full.
                        // The product list prints "Stock: -" for both of these cases
                        // (`product_widget.dart` stockText), and this is the same rule.
                        final bool quantityIsMeaningful =
                            isTrack && stockState != StockState.inVariant;

                        final stockColor = getStockColor(stockState);
                        final stockLabel = getStockLabel(stockState);

                        // Only OUT OF STOCK is refused. In stock and on backorder were
                        // selectable before and stay so; a variant product stays selectable
                        // too, because the app cannot tell whether its variants have stock and
                        // refusing it would remove a working path from the manual-order flow
                        // on a guess.
                        final canSelect = stockState != StockState.outOfStock;
                        // ONE `Material` PER ROW, AND IT IS NOT DECORATION.
                        //
                        // `ListTile` paints its background and its ink splash on
                        // the NEAREST `Material` ancestor. In this sheet that is
                        // the one above the `DecoratedBox` that draws the sheet's
                        // own rounded background, so the tile's ink and its
                        // selected-row fill were painted UNDERNEATH that box and
                        // never seen: a picker whose entire job is to show which
                        // row is chosen, giving no feedback when a row is
                        // touched. Flutter asserts on exactly this
                        // ("ListTile background color or ink splashes may be
                        // invisible"), so a debug build threw the moment a
                        // picker opened with rows in it.
                        //
                        // IT WAS INVISIBLE TO EVERY PASS OVER THIS SHEET because
                        // the rows never rendered: the fetch that fills them was
                        // escaping the test's HTTP stub, so the accessibility
                        // sweep had been judging an empty picker. See the premise
                        // assertions in
                        // test/a11y/navigated_surface_accessibility_test.dart.
                        //
                        // `MaterialType.transparency` adds no paint of its own,
                        // so the sheet looks the same and only the ink and the
                        // selection fill change -- which is the whole point.
                        return Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: productNetworkImage(
                                imageUrl: product.coverImageUrl ?? '',
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                backgroundColor:
                                navyBlue.withValues(alpha: isDark ? 0.25 : 0.08),
                                iconColor: isDark
                                    ? Colors.white70
                                    : navyBlue,
                                loadingColor: navyBlue,
                              ),
                            ),
                            title: Text(
                              product.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: textColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: stockColor.withValues(alpha: .10),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: stockColor.withValues(alpha: .20),
                                      ),
                                    ),
                                    child: Text(
                                      quantityIsMeaningful
                                          ? '$stockLabel ($productStock)'
                                          : stockLabel,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: stockColor,
                                      ),
                                    ),
                                  ),

                                  SizedBox(width: 5.w),

                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isTrack
                                          ? Colors.blue.withValues(alpha: .10)
                                          : Colors.grey.withValues(alpha: .10),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isTrack
                                            ? Colors.blue.withValues(alpha: .20)
                                            : Colors.grey.withValues(alpha: .20),
                                      ),
                                    ),
                                    child: Text(
                                      isTrack ? 'tracked'.tr : 'not_tracked'.tr,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: isTrack ? Colors.blue[700] : Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            onTap: canSelect
                                ? () => Navigator.of(context).pop(product)
                                : () => commonToast(
                              type: AppSnackBarType.warning,
                              'this_product_is_out_of_stock'.tr,
                            ),
                            enabled: true,
                          ),
                        );
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
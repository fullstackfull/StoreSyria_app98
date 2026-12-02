import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/product_model.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/config/repository/product_repository.dart';
import 'package:store_go_app/core/controller/home_controller/cahe.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';

import '../../../network/result.dart';

enum ProductListMode { normal, search, category }

class ProductController extends GetxController implements StoreAware {
  static const String _cacheProductKey = 'home_product_list_data';

  ProductRepository productRepository = ProductRepository();
  final RxList<ProductData> categoryResults = <ProductData>[].obs;
  RxString currencySymbol = ''.obs;

  /// P2-07-10. The per-store quantity at or below which a TRACKED product is out of stock, as the
  /// server reports it. 0 is both the fallback and this setting's own default, so an older server
  /// that does not send it behaves as it always did.
  RxInt outOfStockThreshold = 0.obs;

  ProductModel? productModel;
  RxString filterCategory = ''.obs;
  RxString filterCategoryId = ''.obs;
  final RxInt searchTotal = 0.obs;

  Rx<ProductListMode> listMode = ProductListMode.normal.obs;
  RxString searchQuery = ''.obs;

  RxList<ProductData> productList = <ProductData>[].obs;
  final TextEditingController searchController = TextEditingController();

  List<File> selectedSubImages = [];

  RxInt currantPage = 1.obs;
  RxBool isScroll = true.obs;
  RxBool isDataAvailable = false.obs;
  RxBool isDataAvailable2 = false.obs;
  RxBool isLoading = false.obs;
  RxString imageBaseUrl = ''.obs;
  RxString errorMessage = ''.obs;
  final RxList<ProductData> searchResults = <ProductData>[].obs;
  Timer? _productSearchDebounce;

  bool _isNotFound(Object? m) =>
      m is String && m.toLowerCase().contains('not found');

  @override
  void onInit() {
    super.onInit();
    _loadCachedProducts();

    StoreChangeService.instance.register(() => this);
  }

  void _loadCachedProducts() {
    final cached = CacheService.get<Map<String, dynamic>>(_cacheProductKey);

    if (cached == null) return;

    try {
      productModel = ProductModel.fromJson(cached);

      currencySymbol.value = productModel?.data?.currencySymbol ?? '';
      outOfStockThreshold.value = productModel?.data?.outOfStockThreshold ?? 0;

      productList.value = productModel?.data?.data ?? [];

      isScroll.value =
          productModel?.data?.currentPage != productModel?.data?.lastPage;
    } catch (_) {
      productModel = null;
      currencySymbol.value = '';
      outOfStockThreshold.value = 0;
    }
  }

  @override
  void resetForStoreChange() {
    productModel = null;
    productList.clear();

    listMode.value = ProductListMode.normal;
    searchQuery.value = '';

    filterCategory.value = '';
    filterCategoryId.value = '';

    currantPage.value = 1;
    isScroll.value = true;

    CacheService.clear(_cacheProductKey);

    getProductData(1);
  }

  Future<void> getProductData(int page) async {
    if (listMode.value != ProductListMode.normal) {
      return;
    }

    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';

    try {
      final response = await productRepository.getProductData(page);

      response.fold(
        onSuccess: (data) {
          if (data['status'] == 1) {
            productModel = ProductModel.fromJson(data);

            currencySymbol.value = productModel?.data?.currencySymbol ?? '';

            // P2-07-10 / P4-F116. THE THRESHOLD CAME FROM THE CACHE AND NEVER FROM HERE.
            //
            // This method lifted `currency_symbol` off the parsed response and nothing else, so
            // `outOfStockThreshold` had exactly two writers: `_loadCachedProducts()` and two
            // resets to 0. The field was therefore 0 on every path where no cache existed --
            // a fresh install, any launch after storage was cleared, and, worst, immediately
            // after `resetForStoreChange()`, which clears the cache and calls this method. That
            // is precisely when the threshold changes.
            //
            // So the whole of P2-07-10's threshold limb was wired -- `ProductModelData` parses
            // the key, `products_screen.dart` passes it to the card, `resolveStockState()`
            // compares against it -- and on those paths the value compared was 0. A store with
            // a threshold of 5 was told "In Stock" for 5 units where the web said "Out of
            // stock": the disagreement P2-07-10 closed, surviving inside the fix for it. It was
            // invisible because 0 is also this setting's own default, i.e. correct for every
            // store that never changed it.
            //
            // Found by driving `test/ui/manual_order_picker_stock_test.dart`'s threshold case,
            // which stayed red after the picker itself was fixed. Pinned in both directions by
            // test/controllers/product_threshold_from_response_test.dart, whose cache case is a
            // premise so that a later edit cannot "simplify" this back into a cache-only read.
            //
            // The `??` keeps the documented fallback: an older server that does not send the
            // key behaves exactly as it always did.
            outOfStockThreshold.value =
                productModel?.data?.outOfStockThreshold ?? 0;

            final newProducts = productModel?.data?.data ?? <ProductData>[];

            if (page == 1) {
              productList.clear();
              CacheService.save(_cacheProductKey, data);
            }

            productList.addAll(newProducts);

            currantPage.value = page;

            final lastPage = productModel?.data?.lastPage ?? page;

            isScroll.value = page < lastPage;
            return;
          }

          final message =
              (data['data'] is Map ? data['data']['message'] : null) ??
              data['message'] ??
              'Error';

          // The API answers 200 + status 0 + "Product Data not found." when the
          // store has no products (or the page is past the end): treat as empty.
          if (_isNotFound(message)) {
            if (page == 1) {
              productList.clear();
              currantPage.value = 1;
            }
            isScroll.value = false;
            return;
          }

          commonToast(type: AppSnackBarType.error, message.toString());

          if (page > 1 && currantPage.value == page) {
            currantPage.value = page - 1;
          }
        },
        onFailure: (reason, message, validationErrors) {
          errorMessage.value = message;

          commonToast(type: AppSnackBarType.error, message);

          if (page > 1 && currantPage.value == page) {
            currantPage.value = page - 1;
          }
        },
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> searchProductData(String categoryId) async {
    listMode.value = ProductListMode.category;

    searchQuery.value = '';
    isScroll.value = false;

    categoryResults.clear();

    isDataAvailable.value = true;

    final response = await productRepository.searchProductByCategory(
      categoryId: categoryId,
    );

    isDataAvailable.value = false;

    response.fold(
      onSuccess: (data) {
        if (data['status'] == 1) {
          // `final List products = data['data'] ?? []` is a TypeError when
          // `data['data']` is a Map or a scalar: the `??` covers only null,
          // and the declared `List` forces a downcast on everything else.
          categoryResults.assignAll(
            jsonList(data['data'])
                .whereType<Map<String, dynamic>>()
                .map((e) => ProductData.fromJson(e))
                .toList(),
          );
        } else {
          commonToast(
            type: AppSnackBarType.error,
            apiMessage(data, fallback: 'Error'),
          );
        }
      },
      onFailure: (reason, message, validationErrors) {
        errorMessage.value = message;
        commonToast(type: AppSnackBarType.error, message);
      },
    );
  }

  void onProductSearchChanged(String value) {
    _productSearchDebounce?.cancel();

    final query = value.trim();

    if (query.length < 3) {
      if (query.isEmpty && listMode.value == ProductListMode.search) {
        clearSearch();
      }

      return;
    }

    _productSearchDebounce = Timer(const Duration(milliseconds: 600), () {
      searchProductName(query);
    });
  }

  Future<void> searchProductName(String name) async {
    if (name.trim().length < 3) return;

    listMode.value = ProductListMode.search;
    searchQuery.value = name.trim();

    filterCategory.value = '';
    filterCategoryId.value = '';

    isScroll.value = false;

    searchResults.clear();
    errorMessage.value = '';
    isDataAvailable2.value = true;

    final response = await productRepository.searchProductByName(name.trim());

    isDataAvailable2.value = false;

    response.fold(
      onSuccess: (data) {
        if (data['status'] == 1) {
          searchTotal.value = apiValueAt(data, ['data', 'total']) ?? 0;

          final List products = apiValueAt(data, ['data', 'data']) ?? [];

          searchResults.assignAll(
            products.map((e) => ProductData.fromJson(e)).toList(),
          );

          errorMessage.value = '';
        } else {
          searchTotal.value = 0;
          searchResults.clear();
          errorMessage.value = '';
        }
      },
      onFailure: (reason, message, validationErrors) {
        searchTotal.value = 0;
        searchResults.clear();
        isScroll.value = false;

        if (reason == FailureReason.notFound) {
          errorMessage.value = '';
          return;
        }

        errorMessage.value = message;
        commonToast(type: AppSnackBarType.error, message);
      },
    );
  }

  Future<void> deleteProductData({required String productId}) async {
    //Loader.showLoader();

    final response = await productRepository.deleteProductData(productId);

    //Loader.hideLoader();

    response.fold(
      onSuccess: (data) async {
        /* WS K. THE BACKEND REFUSES AT HTTP 200, so a refusal lands HERE, not in
         `onFailure`. Without this the merchant got a green "Deleted" for an
         operation the server declined. */
        if (apiRefused(data)) {
          commonToast(
            type: AppSnackBarType.error,
            apiMessage(data, fallback: 'failed_to_delete'.tr),
          );
          return;
        }

        commonToast(
          type: AppSnackBarType.success,
          apiMessage(data, fallback: 'Deleted'),
        );

        productList.clear();
        currantPage.value = 1;

        await getProductData(1);
      },
      onFailure: (reason, message, validationErrors) {
        errorMessage.value = message;
        commonToast(type: AppSnackBarType.error, message);
      },
    );
  }

  void resetProductPickerState() {
    if (isClosed) return;

    searchQuery.value = '';
    listMode.value = ProductListMode.normal;

    filterCategory.value = '';
    filterCategoryId.value = '';

    searchTotal.value = 0;

    errorMessage.value = '';
    isDataAvailable2.value = false;

    currantPage.value = 1;
    isScroll.value = true;
  }

  void clearSearch() {
    _productSearchDebounce?.cancel();

    searchController.clear();

    searchQuery.value = '';
    listMode.value = ProductListMode.normal;

    filterCategory.value = '';
    filterCategoryId.value = '';

    searchTotal.value = 0;
    searchResults.clear();

    errorMessage.value = '';
    isDataAvailable2.value = false;

    currantPage.value = 1;
    isScroll.value = true;
  }

  @override
  void onClose() {
    _productSearchDebounce?.cancel();
    searchController.dispose();
    super.onClose();
  }
}

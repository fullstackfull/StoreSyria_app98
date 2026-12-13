import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:store_go_app/config/repository/product_repository.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_detail_controller.dart';
import 'package:store_go_app/core/model/create_product_model.dart';
import 'package:store_go_app/core/model/product_taxonomy.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/network/result.dart';
import '../../../utils/pick_file.dart';

class AddProductController extends GetxController {
  ProductController productController = Get.find();
  ProductRepository productRepository = ProductRepository();

  static const _taxOptions = ['none', 'taxable', 'shipping'];

  RxBool isTrending = true.obs;
  RxBool isStatus = true.obs;
  RxBool isStock = true.obs;
  RxBool isVariant = false.obs;
  RxBool isAddLoading = false.obs;
  RxBool isDetailLoading = false.obs;

  var productName = TextEditingController().obs;
  var stockQtyController = TextEditingController().obs;
  var productCategoriesController = TextEditingController().obs;
  var productTaxController = TextEditingController().obs;
  var variantName = TextEditingController().obs;
  var productDescriptionController = TextEditingController().obs;
  var discountAmountController = TextEditingController().obs;
  var otherDescriptionController = TextEditingController().obs;
  var moreInfoController = TextEditingController().obs;
  var priceController = TextEditingController().obs;
  var costPriceController = TextEditingController().obs;
  var salePriceController = TextEditingController().obs;
  var taxIdController = TextEditingController().obs;
  var shippingIdController = TextEditingController().obs;
  var productWeightController = TextEditingController().obs;

  RxString taxStatus = 'none'.obs;
  RxString trackStock = '1'.obs;
  RxString lastPrice = ''.obs;
  RxString trending = '1'.obs;
  RxString status = '1'.obs;
  RxString stockStatus = 'in_stock'.obs;
  RxString category = ''.obs;
  RxString variantType = '0'.obs;

  RxList<Category> categoryTypeList = <Category>[].obs;
  RxList<Category> variantList = <Category>[].obs;
  RxList selectedVariantList = [].obs;
  RxList variantTextFieldList = [].obs;
  RxList controllerList = [].obs;
  RxList chipList = [].obs;

  RxString filePath = ''.obs;
  RxString otherDescriptionImage = ''.obs;
  RxString moreInformationImage = ''.obs;
  RxString coverImage = ''.obs;

  RxString newTag = 'new'.obs;
  RxString bestSeller = 'best seller'.obs;
  RxString none = 'none'.obs;
  RxString groupValue = 'none'.obs;

  RxList<String> selectedSubImages = <String>[].obs;

  RxString categoryId = ''.obs;
  RxString existingCoverImageUrl = ''.obs;
  RxList<String> existingSubImages = <String>[].obs;

  CreateProductModel? createProductModel;

  // ===============================================================================================
  // `N-C2` -- THE BRAND AND LABEL PICKERS.
  // ===============================================================================================
  //
  // THREE PIECES OF STATE PER FIELD AND NOT ONE, because the form has to be able to say three
  // different things to the server (keep / clear / set) and two different things to the merchant
  // (here are your brands / this list was refused).
  //
  //   * the rows, from `GET productbrandlist` -- empty is a legitimate answer and not an error
  //   * the SELECTION, which defaults to `untouched` so an edit that touches nothing posts nothing
  //   * the stored id, read off the product being edited, which is what the picker DISPLAYS while
  //     the selection is still untouched
  //
  // `storedBrandId` IS DISPLAY-ONLY AND IS NEVER POSTED. Echoing it back would make a product whose
  // brand this tenant does not own permanently unsaveable in this app -- the server vouches a
  // posted id and refuses the whole save -- on a field the merchant never touched. The reasoning is
  // in `ProductTaxonomySelection`'s own docblock.
  final RxList<ProductTaxonomyTerm> brandList = <ProductTaxonomyTerm>[].obs;
  final RxList<ProductTaxonomyTerm> labelList = <ProductTaxonomyTerm>[].obs;

  final Rx<ProductTaxonomySelection> brandSelection =
      const ProductTaxonomySelection.untouched().obs;
  final Rx<ProductTaxonomySelection> labelSelection =
      const ProductTaxonomySelection.untouched().obs;

  final RxnInt storedBrandId = RxnInt();
  final RxnInt storedLabelId = RxnInt();

  /// The server's own words when a picker's list was REFUSED, or empty when it was not.
  ///
  /// A REFUSAL IS NOT A FAULT AND MUST NOT READ AS ONE. Both doors are gated on
  /// `Manage Product Brand` / `Manage Product Label` -- deliberately NOT on `Create Product` -- so
  /// a staff member who may create products and does not hold the management name gets a 403 here
  /// and can still save the product. Showing "failed to load" would tell them to retry something
  /// that will never succeed, which is the dishonesty `failureMessage` exists to end.
  final RxString brandListRefusal = ''.obs;
  final RxString labelListRefusal = ''.obs;

  Future<void> getImages() async {
    final picker = ImagePicker();

    final pickedFile = await picker.pickMultiImage(
      imageQuality: 100,
      maxHeight: 1000,
      maxWidth: 1000,
    );

    if (pickedFile.isNotEmpty) {
      for (var i = 0; i < pickedFile.length; i++) {
        selectedSubImages.add(pickedFile[i].path);
      }
      selectedSubImages.refresh();
    } else {
      commonToast(type: AppSnackBarType.info, "Nothing is selected");
    }
  }

  Future<String?> pickImage() async {
    return await FileHelper.pickImage();
  }

  Future<void> fetchProductDetailForUpdate(String productId) async {
    if (productId.isEmpty) return;

    isDetailLoading.value = true;

    try {
      final detailController = Get.put(ProductDetailController());
      await detailController.getProductDetail(productId);

      final product = detailController.productDetailModel?.data?.product;
      final subImages = detailController.productDetailModel?.data?.subImages ?? [];

      // الصور الفرعية
      final urls = subImages
          .map((img) {
        final fullUrl = img.imagePathFullUrl?.trim() ?? '';
        if (fullUrl.isNotEmpty) return fullUrl;
        return img.imagePath?.trim() ?? '';
      })
          .where((url) => url.isNotEmpty)
          .toList();
      existingSubImages.assignAll(urls);

      // الوزن
      productWeightController.value.text =
          product?.productWeight?.toString() ?? '';

      // حالة الضريبة والحقول المرتبطة بيها
      final fetchedTaxStatus = product?.taxStatus;
      taxStatus.value = (fetchedTaxStatus != null &&
          _taxOptions.contains(fetchedTaxStatus))
          ? fetchedTaxStatus
          : 'none';
      taxIdController.value.text = product?.taxId?.toString() ?? '';
      shippingIdController.value.text = product?.shippingId?.toString() ?? '';

      trackStock.value = product?.trackStock?.toString() ?? '1';
      stockStatus.value = product?.stockStatus.toString() ?? 'in_stock';

      // `N-C2`. The product's OWN brand and label, for the pickers to display. `vieworder`'s
      // sibling `viewproduct` serialises the whole row (`$Products->toArray()` with no `$hidden`),
      // so both columns have always been on this wire -- `ProductData.fromJson` parsed them and
      // nothing read them.
      //
      // DISPLAY ONLY. The selections stay `untouched`, so a merchant who edits a price posts
      // neither key and the stored values stand.
      storedBrandId.value = product?.brandId;
      storedLabelId.value = product?.labelId;

    } finally {
      isDetailLoading.value = false;
    }
  }

  /// Load both pickers' rows.
  ///
  /// SEQUENTIAL, AND THE COST IS ONE ROUND TRIP ON A FORM OPEN. `Future.wait` would overlap them
  /// and is not wrong -- `_loadTaxonomy` folds a `Result` and never throws, so neither call can
  /// abandon the other either way. Sequencing is kept because the two permissions are granted
  /// separately (`Manage Product Brand` and `Manage Product Label`), so these are two independent
  /// outcomes rather than one fetch in two parts, and reading them in order is how the code says
  /// that. Two small GETs on a form the merchant is about to spend a minute in.
  Future<void> getProductTaxonomy() async {
    await _loadTaxonomy(
      fetch: productRepository.getProductBrandList,
      into: brandList,
      refusal: brandListRefusal,
      // TRANSLATED AT THE LITERAL, for the reason the picker's call sites record: `.tr` on a
      // variable is a key no source census can resolve, and this one pins the count of such sites.
      fallback: 'brand_list_unavailable'.tr,
    );
    await _loadTaxonomy(
      fetch: productRepository.getProductLabelList,
      into: labelList,
      refusal: labelListRefusal,
      fallback: 'label_list_unavailable'.tr,
    );
  }

  /// ONE BODY FOR BOTH DOORS. They answer the same envelope with the same rules and differ only in
  /// which columns the rows carry, none of which this picker reads -- so a second copy would be a
  /// second place for the refusal rule to drift.
  Future<void> _loadTaxonomy({
    required Future<Result<Map<String, dynamic>>> Function() fetch,
    required RxList<ProductTaxonomyTerm> into,
    required RxString refusal,
    required String fallback,
  }) async {
    final Result<Map<String, dynamic>> response = await fetch();

    response.fold(
      onSuccess: (data) {
        // A REFUSAL ARRIVES HERE. `ApiResponser::error()` is HTTP 200 with `{status: 0}`, so the
        // transport succeeded and the operation did not; `Result.fold` cannot tell the difference
        // and only the body can. Without this the picker would render an empty list for a refusal
        // and the merchant would read "you have no brands" where "you may not read them" was said.
        if (apiRefused(data)) {
          into.clear();
          refusal.value = apiMessage(data, fallback: fallback);

          return;
        }

        refusal.value = '';
        into.assignAll(ProductTaxonomyTerm.listFrom(data));
      },
      onFailure: (reason, message, validationErrors) {
        into.clear();
        // `failureMessage` keeps a 403's own words and falls back to the screen's wording for a
        // fault, which is the distinction this door needs: a permission refusal is permanent and a
        // timeout is worth retrying, and telling a merchant to retry a permission is the defect
        // that helper was written for. 403 is NOT a 401 here -- it does not clear the session.
        refusal.value = failureMessage(reason, message, fallback);
      },
    );
  }

  /// True while a create request is in flight, so the dialog can disable its own submit.
  ///
  /// ONE FLAG FOR BOTH DOORS, because only one dialog is open at a time -- the dialog owns the
  /// modal barrier. Two flags would let a reader think the two can overlap.
  final RxBool creatingTaxonomyTerm = false.obs;

  /// Create a brand and leave it selected (`P02-K8`).
  ///
  /// Returns the server's own sentence when it refused, and `null` when it did not. The CALLER
  /// decides what to do with it: the dialog keeps itself open and shows the sentence, because a
  /// `Create Product Brand` refusal is permanent and closing the dialog would lose what the
  /// merchant typed for nothing.
  Future<String?> createBrand({
    required String name,
    required String logoPath,
  }) {
    return _createTaxonomyTerm(
      send: () => productRepository.addProductBrand(name: name, logoPath: logoPath),
      reload: () => _loadTaxonomy(
        fetch: productRepository.getProductBrandList,
        into: brandList,
        refusal: brandListRefusal,
        fallback: 'brand_list_unavailable'.tr,
      ),
      into: brandList,
      select: (term) => brandSelection.value = ProductTaxonomySelection.fromPicked(term),
      name: name,
      fallback: 'taxonomy_term_not_created'.tr,
    );
  }

  /// Create a label and leave it selected. Every decision in [createBrand] applies unchanged.
  Future<String?> createLabel({required String name}) {
    return _createTaxonomyTerm(
      send: () => productRepository.addProductLabel(name: name),
      reload: () => _loadTaxonomy(
        fetch: productRepository.getProductLabelList,
        into: labelList,
        refusal: labelListRefusal,
        fallback: 'label_list_unavailable'.tr,
      ),
      into: labelList,
      select: (term) => labelSelection.value = ProductTaxonomySelection.fromPicked(term),
      name: name,
      fallback: 'taxonomy_term_not_created'.tr,
    );
  }

  /// ONE BODY FOR BOTH CREATE DOORS, for the reason [_loadTaxonomy] has one: they answer the same
  /// envelope under the same rules and differ only in what they post.
  ///
  /// WHY THIS RE-READS THE LIST INSTEAD OF APPENDING A ROW. Neither handler returns the row it
  /// created -- both answer `{message: "... successfully created."}` and nothing else, so this
  /// client does not know the new id. Appending a locally-built term would invent one, and posting
  /// an invented `brand_id` with the product is exactly the silent discard `N-C2` was written to
  /// end. Re-reading costs one GET on a dialog the merchant has just submitted and gives the real
  /// id, the real `status` and the server's own ordering.
  ///
  /// AND THE MATCH IS BY NAME, WHICH IS THE ONE PLACE THIS CAN BE WRONG. `slugs()` may make the
  /// stored name unique, and a store may already hold a brand with this name. So the LAST matching
  /// row is taken -- `orderBy('name')` makes equal names adjacent and the newest of them sorts no
  /// earlier -- and when nothing matches, the term is simply not selected: the list is still
  /// refreshed and the merchant can pick it. Selecting the WRONG term would attach the wrong brand
  /// to the product, so "no selection" is the fail-closed direction and is deliberate.
  Future<String?> _createTaxonomyTerm({
    required Future<Result<Map<String, dynamic>>> Function() send,
    required Future<void> Function() reload,
    required RxList<ProductTaxonomyTerm> into,
    required void Function(ProductTaxonomyTerm) select,
    required String name,
    required String fallback,
  }) async {
    creatingTaxonomyTerm.value = true;

    try {
      final Result<Map<String, dynamic>> response = await send();

      String? refusal;

      response.fold(
        onSuccess: (data) {
          // A REFUSAL ARRIVES HERE, for the reason `_loadTaxonomy` records: `ApiResponser::error()`
          // is HTTP 200 with `{status: 0}`, so the transport succeeded and the operation did not.
          // `apiMessage` reads `data.message` first, which is where the storage-quota sentence and
          // the permission refusal both land.
          if (apiRefused(data)) {
            refusal = apiMessage(data, fallback: fallback);
          }
        },
        onFailure: (reason, message, validationErrors) {
          refusal = failureMessage(reason, message, fallback);
        },
      );

      if (refusal != null) return refusal;

      await reload();

      // Walked backwards rather than with `lastWhereOrNull`, which `package:collection` provides
      // and this file does not import: GetX re-exports `firstWhereOrNull` and not its twin, so the
      // tidier spelling compiles here only by accident of another import.
      final String wanted = name.trim();
      for (int i = into.length - 1; i >= 0; i--) {
        if (into[i].name.trim() == wanted) {
          select(into[i]);
          break;
        }
      }

      return null;
    } finally {
      creatingTaxonomyTerm.value = false;
    }
  }

  Future<void> getCreateProductData({required bool isUpdate}) async {
    final response = await productRepository.getCreateProductData();

    response.fold(
      onSuccess: (data) {
        categoryTypeList.clear();

        if (data['status'] == 1) {
          createProductModel = CreateProductModel.fromJson(data);

          final cats = createProductModel?.data?.category;
          if (cats != null && cats.isNotEmpty) {
            categoryTypeList.assignAll(cats);

            Category? selected;
            if (isUpdate) {
              selected = cats.firstWhereOrNull(
                    (c) => c.id.toString() == categoryId.value,
              ) ??
                  cats.firstWhereOrNull((c) => c.name == category.value);
            }
            selected ??= cats.first;

            category.value = selected.name ?? '';
            categoryId.value = selected.id.toString();
          } else {
            category.value = "No Categories";
            categoryId.value = "";
          }

          variantList.assignAll(createProductModel?.data?.variant ?? []);

          final details =
              createProductModel?.data?.details?.productOtherDescription;

          if (isUpdate) {
            otherDescriptionController.value.text =
                details?.productOtherDescriptionOtherDescription ?? '';
            moreInfoController.value.text =
                details?.productOtherDescriptionMoreInformations ?? '';
          } else {
            otherDescriptionController.value.clear();
            moreInfoController.value.clear();
          }
        }
      },
      onFailure: (reason, message, validationErrors) {
        commonToast(type: AppSnackBarType.error, message);
      },
    );
  }

  Future<String?> _downloadToTemp(String url, String name) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      final response =
      await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;

      final bytes = await consolidateHttpClientResponseBytes(response)
          .timeout(const Duration(seconds: 60));
      final ext = url.split('?').first.split('.').last;
      final safeExt = (ext.isNotEmpty && ext.length <= 4) ? ext : 'jpg';
      final file = File('${Directory.systemTemp.path}/$name.$safeExt');
      await file.writeAsBytes(bytes);
      return file.path;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> addProductData({
    required String name,
    required bool isUpdate,
    required String status,
    required String variant,
    required String categoryId,
    required String productId,
    required String description,
    required String price,
    required String costPrice,
    required String salePrice,
    required String existingCoverImageUrl,
    required String productStock,
    required String trending,
    required String coverImage,
    required List<String> selectedSubImages,
    required String taxId,
    required String taxStatus,
    required String shippingId,
    required String productWeight,
    required String trackStock,
    required String stockStatus,
  }) async {
    if (isAddLoading.value) return;

    isAddLoading.value = true;

    // أي return أو exception جوّا الـ try بيمرّ على finally وبيوقف اللودر
    try {
      final fields = <String, String>{
        'store_id': Prefs.getStoreID(),
        'name': name,
        'category_id': categoryId,
        'description': description,
        'price': price,
        'sale_price': salePrice,
        'product_stock': productStock.isEmpty ? '0' : productStock,
        'trending': trending,
        'cost_price': costPrice,
        'status': status,
        'tax_id': taxId,
        'tax_status': taxStatus,
        'shipping_id': shippingId,
        'product_weight': productWeight,
        'track_stock': trackStock,
        'stock_status': stockStatus,
        'variant_product': variant,
      };

      if (isUpdate) {
        fields['product_id'] = productId;
      }

      // `N-C2`. THE ONLY TWO COLUMNS ON THIS FORM THAT ARE NOT WRITTEN UNCONDITIONALLY, and the
      // asymmetry is the whole point: every other key above is assigned whatever the form holds,
      // which is the shape that would blank a brand on any client that does not know the field.
      // `writeTo` omits the key for an untouched field, posts it EMPTY for a cleared one, and posts
      // the id for a chosen one -- the three requests `ProductTaxonomyOwnership::wasPosted()` tells
      // apart. A truth test on the value here would silently drop "remove the brand", which is the
      // live defect the web form shipped.
      brandSelection.value.writeTo(fields, 'brand_id');
      labelSelection.value.writeTo(fields, 'label_id');

      final files = <String, String>{};

      if (coverImage.isNotEmpty) {
        files['cover_image'] = coverImage;
      } else if (existingCoverImageUrl.isNotEmpty) {
        // ما اختار صورة جديدة → نبعت القديمة كملف
        final path = await _downloadToTemp(
          existingCoverImageUrl,
          'cover_${DateTime.now().millisecondsSinceEpoch}',
        );
        if (path == null) {
          commonToast(type: AppSnackBarType.error, 
              "Failed to load the current cover image, please check your internet or pick it again");
          return;
        }
        files['cover_image'] = path;
      }

      final response = await productRepository
          .addProduct(
        isUpdate: isUpdate,
        fields: fields,
        files: files,
        multiFiles: selectedSubImages,
      )
          .timeout(const Duration(seconds: 60));

      var success = false;
      String? successMessage;
      String? errorMessage;

      response.fold(
        onSuccess: (data) {
          // ===================================================================================
          // A REFUSED SAVE WAS REPORTED AS A SUCCESS, AND THIS IS THE ONLY WRITER IN THE APP
          // THAT DID IT.
          // ===================================================================================
          //
          // `ApiResponser::error()` answers HTTP **200** with `{status: 0}`, so every refusal on
          // `addproduct` / `updateproduct` -- the plan's product limit, a validator message, and
          // now `Brand not found.` / `Label not found.` -- arrived in THIS closure. `success` was
          // set to true regardless: the merchant got a GREEN toast, the form closed, the list
          // re-fetched, and the product they had just described did not exist. `AddProduct()`
          // refuses the two taxonomy ids ABOVE every upload precisely so that nothing is stored on
          // a refusal, and this client was telling them it had been.
          //
          // WHY THE RATCHET DID NOT SEE IT. `success_toast_requires_status_check_test` flags an
          // `onSuccess` closure that contains `AppSnackBarType.success` without a status check.
          // Here the toast is OUTSIDE the closure, behind a `success` flag -- the same claim in a
          // spelling the census does not recognise. Fifteen other call sites use the flag shape and
          // all fifteen check the body; this was the one that did not. The census now reads the
          // shape as well, so the gap cannot reopen.
          if (apiRefused(data)) {
            errorMessage = apiMessage(data, fallback: 'something_went_wrong'.tr);

            return;
          }

          success = true;
          successMessage = apiMessage(data, fallback: 'Success');
        },
        onFailure: (reason, message, validationErrors) {
          errorMessage = message.toString();
        },
      );

      if (success) {
        productController.getProductData(1);


        if (Get.isSnackbarOpen) {
          await Get.closeCurrentSnackbar();
        }
        Get.back(result: true);
        commonToast(type: AppSnackBarType.success, successMessage ?? 'Success');
      } else {
        commonToast(type: AppSnackBarType.error, errorMessage ?? 'Something went wrong');
      }
    } on TimeoutException {
      commonToast(type: AppSnackBarType.error, 'Request timed out, please check your internet connection');
    } on SocketException {
      commonToast(type: AppSnackBarType.error, 'No internet connection');
    } catch (_) {
      commonToast(type: AppSnackBarType.error, 'Something went wrong, please try again');
    } finally {
      isAddLoading.value = false;
    }
  }

  void clear() {
    productName.value.clear();
    stockQtyController.value.clear();
    productCategoriesController.value.clear();
    productTaxController.value.clear();

    taxIdController.value.clear();
    shippingIdController.value.clear();
    productWeightController.value.clear();

    variantName.value.clear();
    productDescriptionController.value.clear();
    otherDescriptionController.value.clear();
    moreInfoController.value.clear();
    priceController.value.clear();
    costPriceController.value.clear();
    salePriceController.value.clear();

    selectedSubImages.clear();
    existingSubImages.clear();

    coverImage.value = '';
    existingCoverImageUrl.value = '';
    otherDescriptionImage.value = '';
    moreInformationImage.value = '';

    category.value = '';
    categoryId.value = '';
    status.value = '1';
    trending.value = '1';
    variantType.value = '0';

    taxStatus.value = 'none';
    trackStock.value = '1';
    stockStatus.value = 'in_stock';
    groupValue.value = 'none';

    // `N-C2`. The SELECTIONS reset and the ROWS do not: `clear()` runs when the create form opens,
    // and dropping a list that was just fetched would empty both pickers for the whole session.
    // The stored ids reset because they belong to whichever product was last edited.
    brandSelection.value = const ProductTaxonomySelection.untouched();
    labelSelection.value = const ProductTaxonomySelection.untouched();
    storedBrandId.value = null;
    storedLabelId.value = null;

    isTrending.value = true;
    isStatus.value = true;
    isVariant.value = false;

    isAddLoading.value = false;
    isDetailLoading.value = false;
  }
}
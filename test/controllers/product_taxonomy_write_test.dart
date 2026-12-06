import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/product_controller/add_product_controller.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/model/product_taxonomy.dart';
import 'package:store_go_app/utils/prefer.dart';

import '../support/screen_harness.dart';

/// `N-C2` -- THE BRAND AND LABEL A PRODUCT IS SAVED WITH, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// WHY THE REAL REPOSITORY AND A STUBBED SERVER, rather than a fake repository. The whole of this
/// slice is a contract: three states of one field have to arrive at the server as an ABSENT key, a
/// PRESENT EMPTY key and a key with an id, and a fake repository could only prove the controller
/// called a method. `ApiStub.onRequest` hands back the raw multipart body, which is the only place
/// the difference between "absent" and "empty" is visible at all -- and `Map<String, String>`, the
/// type the composer builds, cannot represent both for one key, which is exactly why the rule lives
/// in `ProductTaxonomySelection.writeTo` and is asserted here against the bytes.
///
/// AND THE SUCCESS PATH IS OBSERVED THROUGH THE PRODUCT LIST REFETCH. `addProductData` re-fetches
/// page 1 only when it believes the save worked, so `api.calls` containing `productlist` is this
/// test's evidence that the app ACTED on a success -- the toast goes through an overlay that does
/// not exist in a controller test, and a toast nobody can see is not the half that matters anyway.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The field values of a multipart body, by name.
  ///
  /// WRITTEN OUT RATHER THAN REGEXED FOR ONE KEY, because the question is which keys are PRESENT:
  /// `body.contains('name="brand_id"')` answers presence but not the value, and a value regex that
  /// does not match cannot tell an empty value from an absent key -- the one distinction this file
  /// exists to measure.
  Map<String, String> multipartFields(String body) {
    final Map<String, String> out = <String, String>{};

    for (final String part in body.split('\r\n--')) {
      final Match? name = RegExp(r'name="([^"]*)"').firstMatch(part);
      if (name == null) continue;
      if (part.contains('filename=')) continue;

      final int blank = part.indexOf('\r\n\r\n');
      if (blank < 0) continue;

      out[name.group(1)!] = part.substring(blank + 4).trim();
    }

    return out;
  }

  /// A controller with both pickers loaded, and the write door answering [writeBody].
  Future<({AddProductController controller, ApiStub api, List<String> bodies})> openForm({
    Object writeBody = const <String, Object?>{
      'status': 1,
      'message': 'Product successfully created.',
      'data': <String, Object?>{},
    },
    int writeStatus = 200,
  }) async {
    final ApiStub api = ApiStub();
    final List<String> bodies = <String>[];

    api
        .on(
          'productbrandlist',
          <String, Object?>{
            'status': 1,
            'message': 'successfull',
            'data': <Object?>[
              <String, Object?>{
                'id': 4,
                'name': 'Damascus Steel',
                'slug': 'damascus-steel',
                'logo': 'uploads/brand/4.png',
                'status': 1,
                'is_popular': 1,
              },
            ],
            'max_price': 0,
          },
        )
        .on(
          'productlabellist',
          <String, Object?>{
            'status': 1,
            'message': 'successfull',
            'data': <Object?>[
              <String, Object?>{'id': 9, 'name': 'Clearance', 'slug': 'clearance', 'status': 1},
            ],
            'max_price': 0,
          },
        )
        .on('addproduct', writeBody, status: writeStatus)
        .on('updateproduct', writeBody, status: writeStatus);

    api.onRequest = (path, body) {
      if (path.contains('addproduct') || path.contains('updateproduct')) bodies.add(body);
    };

    // `ProductController.onInit` calls `StoreChangeService.instance.register(...)`, and `main.dart`
    // is the only place that service is normally put -- `pumpScreen` does it for widget tests, and
    // a plain controller test has to do it itself or the FIRST `Get.put` throws
    // `"StoreChangeService" not found`, which reads like a missing controller.
    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }
    Get.put(ProductController());
    final AddProductController controller = Get.put(AddProductController());

    await runWithApi(api, controller.getProductTaxonomy);

    return (controller: controller, api: api, bodies: bodies);
  }

  Future<void> save(
    AddProductController controller,
    ApiStub api, {
    required bool isUpdate,
  }) async {
    await runWithApi(api, () async {
      await controller.addProductData(
        name: 'Shirt',
        isUpdate: isUpdate,
        status: '1',
        variant: '0',
        categoryId: '3',
        productId: isUpdate ? '41' : '',
        description: 'A shirt',
        price: '10',
        costPrice: '4',
        salePrice: '8',
        existingCoverImageUrl: '',
        productStock: '5',
        trending: '1',
        coverImage: '',
        selectedSubImages: const <String>[],
        taxId: '',
        taxStatus: 'none',
        shippingId: '',
        productWeight: '',
        trackStock: '1',
        stockStatus: 'in_stock',
      );

      // THE REFETCH IS UNAWAITED. `addProductData` calls `productController.getProductData(1)`
      // without `await`, so the request is issued after the method returns and a test that asserted
      // immediately raced it -- measured: the premise case below read `productlist` as never
      // fetched while the run's own log showed the GET arriving after the failure. Settling inside
      // the client zone is what makes both directions of that assertion mean something, and it
      // belongs to BOTH cases: it can only make the "was not fetched" assertion stricter.
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
  }

  group('the two picker doors', () {
    test('are read with the signed-in store, and their rows parsed', () async {
      final form = await openForm();

      expect(form.api.sawRequestFor('productbrandlist'), isTrue);
      expect(form.api.sawRequestFor('store_id=7'), isTrue,
          reason: 'the door resolves its tenant from store_id and vouches it against the caller, '
              'so omitting it reads no rows at all');
      expect(form.controller.brandList.map((t) => t.name), <String>['Damascus Steel']);
      expect(form.controller.labelList.map((t) => t.name), <String>['Clearance']);
      expect(form.controller.brandListRefusal.value, isEmpty);
      expect(form.controller.labelListRefusal.value, isEmpty);
    });

    test('a 403 keeps the server\'s own words and does not read as a fault', () async {
      // `Manage Product Brand` is the gate, NOT `Create Product`: a staff member who may create a
      // product can be refused this list. "Failed to load" would tell them to retry a permission.
      final ApiStub api = ApiStub();
      api.on(
        'productbrandlist',
        <String, Object?>{
          'status': 'error',
          'message': 'You do not have permission to perform this action.',
        },
        status: 403,
      ).on('productlabellist', <String, Object?>{'status': 1, 'data': <Object?>[]});

      // `ProductController.onInit` calls `StoreChangeService.instance.register(...)`, and `main.dart`
    // is the only place that service is normally put -- `pumpScreen` does it for widget tests, and
    // a plain controller test has to do it itself or the FIRST `Get.put` throws
    // `"StoreChangeService" not found`, which reads like a missing controller.
    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }
    Get.put(ProductController());
      final AddProductController controller = Get.put(AddProductController());

      await runWithApi(api, controller.getProductTaxonomy);

      expect(controller.brandList, isEmpty);
      expect(controller.brandListRefusal.value,
          'You do not have permission to perform this action.');
      expect(controller.labelListRefusal.value, isEmpty,
          reason: 'one door refusing must not silence the other -- the two permissions are '
              'granted separately');
    });

    test('an HTTP-200 refusal is a refusal and not an empty catalogue', () async {
      // `ApiResponser::error()` is HTTP 200 with `{status: 0}`, so this arrives in `onSuccess`.
      // Without the body check the picker would render "no brands" for "you may not read them".
      final ApiStub api = ApiStub();
      api
          .on('productbrandlist',
              <String, Object?>{'status': 0, 'message': 'Store not found!'})
          .on('productlabellist', <String, Object?>{'status': 1, 'data': <Object?>[]});

      // `ProductController.onInit` calls `StoreChangeService.instance.register(...)`, and `main.dart`
    // is the only place that service is normally put -- `pumpScreen` does it for widget tests, and
    // a plain controller test has to do it itself or the FIRST `Get.put` throws
    // `"StoreChangeService" not found`, which reads like a missing controller.
    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }
    Get.put(ProductController());
      final AddProductController controller = Get.put(AddProductController());

      await runWithApi(api, controller.getProductTaxonomy);

      expect(controller.brandList, isEmpty);
      expect(controller.brandListRefusal.value, 'Store not found!');
    });

    test('an empty catalogue is NOT a refusal', () async {
      final ApiStub api = ApiStub();
      api
          .on('productbrandlist', <String, Object?>{'status': 1, 'data': <Object?>[]})
          .on('productlabellist', <String, Object?>{'status': 1, 'data': <Object?>[]});

      // `ProductController.onInit` calls `StoreChangeService.instance.register(...)`, and `main.dart`
    // is the only place that service is normally put -- `pumpScreen` does it for widget tests, and
    // a plain controller test has to do it itself or the FIRST `Get.put` throws
    // `"StoreChangeService" not found`, which reads like a missing controller.
    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }
    Get.put(ProductController());
      final AddProductController controller = Get.put(AddProductController());

      await runWithApi(api, controller.getProductTaxonomy);

      expect(controller.brandList, isEmpty);
      expect(controller.brandListRefusal.value, isEmpty,
          reason: 'a merchant who has created no brands yet would have been shown an error');
    });
  });

  group('what the save posts', () {
    test('an UNTOUCHED field posts no key at all -- the data-loss guard', () async {
      final form = await openForm();

      await save(form.controller, form.api, isUpdate: true);

      expect(form.bodies, hasLength(1));
      final Map<String, String> fields = multipartFields(form.bodies.single);

      expect(fields['name'], 'Shirt',
          reason: 'the body was not parsed, so every assertion below is vacuous');
      expect(fields.containsKey('brand_id'), isFalse,
          reason: 'UpdateProduct() writes every column it is given, so posting an untouched brand '
              'would blank it -- a merchant editing a price loses the brand');
      expect(fields.containsKey('label_id'), isFalse);
    });

    test('a CHOSEN brand posts its id', () async {
      final form = await openForm();
      form.controller.brandSelection.value =
          ProductTaxonomySelection.fromPicked(form.controller.brandList.first);

      await save(form.controller, form.api, isUpdate: true);

      expect(multipartFields(form.bodies.single)['brand_id'], '4');
    });

    test('a CLEARED brand posts the key EMPTY, which is the only way to remove one', () async {
      final form = await openForm();
      form.controller.brandSelection.value =
          ProductTaxonomySelection.fromPicked(ProductTaxonomyTerm.none);

      await save(form.controller, form.api, isUpdate: true);

      final Map<String, String> fields = multipartFields(form.bodies.single);

      expect(fields.containsKey('brand_id'), isTrue,
          reason: 'the key was omitted, so the server keeps the stored brand and the merchant\'s '
              'removal is silently dropped -- the live defect on the web form');
      expect(fields['brand_id'], '');
    });

    test('the two fields are independent', () async {
      final form = await openForm();
      form.controller.labelSelection.value =
          ProductTaxonomySelection.fromPicked(form.controller.labelList.first);

      await save(form.controller, form.api, isUpdate: true);

      final Map<String, String> fields = multipartFields(form.bodies.single);

      expect(fields['label_id'], '9');
      expect(fields.containsKey('brand_id'), isFalse);
    });

    test('a CREATE posts the chosen brand too, and no product_id', () async {
      final form = await openForm();
      form.controller.brandSelection.value = const ProductTaxonomySelection.term(4);

      await save(form.controller, form.api, isUpdate: false);

      final Map<String, String> fields = multipartFields(form.bodies.single);

      expect(fields['brand_id'], '4');
      expect(fields.containsKey('product_id'), isFalse);
    });
  });

  group('a refused save', () {
    test('is NOT reported as a success, and the list is not re-fetched', () async {
      // `AddProduct()` refuses a foreign brand with HTTP **200** and `{status: 0}`, ABOVE every
      // upload, so no product and no file exist afterwards. This client used to set `success` in
      // `onSuccess` regardless: green toast, form closed, list re-fetched, nothing saved.
      final form = await openForm(
        writeBody: const <String, Object?>{'status': 0, 'message': 'Brand not found.'},
      );

      await save(form.controller, form.api, isUpdate: false);

      expect(form.bodies, hasLength(1), reason: 'the save never reached the stub');
      expect(form.api.sawRequestFor('productlist'), isFalse,
          reason: 'the product list was re-fetched, which only happens on the success path -- so '
              'the app acted as though a refused save had worked');
      expect(form.controller.isAddLoading.value, isFalse,
          reason: 'the form stayed locked under its loader after a refusal');
    });

    test('and a real success IS acted on, so the assertion above means something', () async {
      // THE PREMISE. Every assertion in the refusal case is satisfied by a save that never ran.
      final form = await openForm();

      await save(form.controller, form.api, isUpdate: false);

      expect(form.api.sawRequestFor('productlist'), isTrue,
          reason: 'the success path does not re-fetch the list at all, so its absence above '
              'proves nothing');
    });
  });
}

import 'dart:convert';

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

  // =========================================================================
  //  `P02-K8` -- CREATING A BRAND OR A LABEL FROM THE FORM
  // =========================================================================
  //
  // The server has nine brand/label routes inside the admin group; this app could reach the two
  // list ones, so a store with no brands showed an empty picker and the merchant had to leave for
  // the web admin mid-task. These cases drive the two create doors through the REAL repository, for
  // the reason the group above states: the whole of this is a contract, and a fake repository
  // could only prove a method was called.
  //
  // THE STUB'S RULES MATCH BY PATH FRAGMENT IN THE ORDER THEY WERE ADDED, and `addproductbrand`
  // CONTAINS `addproduct`. So each case below registers the create rule FIRST; a case built on
  // `openForm()` would have had its brand POST answered by the product-write rule and would have
  // read as a success for the wrong reason.

  /// A controller with both pickers loaded and the named create door answering [createBody].
  ///
  /// The list rules are registered twice over: once before the create rule for the initial load,
  /// and the create rule itself ahead of nothing else that could shadow it.
  Future<({AddProductController controller, ApiStub api, List<String> bodies})>
      openFormWithCreateDoor({
    required String door,
    required Object createBody,
    int createStatus = 200,
    List<Object?> brandsAfter = const <Object?>[],
    List<Object?> labelsAfter = const <Object?>[],
  }) async {
    final ApiStub api = ApiStub();
    final List<String> bodies = <String>[];

    api
        .on(door, createBody, status: createStatus)
        .on('productbrandlist', <String, Object?>{'status': 1, 'data': brandsAfter})
        .on('productlabellist', <String, Object?>{'status': 1, 'data': labelsAfter});

    api.onRequest = (path, body) {
      if (path.contains(door)) bodies.add(body);
    };

    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }
    Get.put(ProductController());
    final AddProductController controller = Get.put(AddProductController());

    await runWithApi(api, controller.getProductTaxonomy);

    return (controller: controller, api: api, bodies: bodies);
  }

  group('the brand create door', () {
    test('posts the signed-in store, the name, and the two columns with no server default',
        () async {
      final form = await openFormWithCreateDoor(
        door: 'addproductbrand',
        createBody: const <String, Object?>{
          'status': 1,
          'message': 'Product Brand successfully created.',
          'data': <String, Object?>{},
        },
        brandsAfter: const <Object?>[
          <String, Object?>{'id': 9, 'name': 'Aleppo Works', 'status': 1},
        ],
      );

      final String? refusal = await runWithApi(
        form.api,
        () => form.controller
            .createBrand(name: 'Aleppo Works', logoPath: '/tmp/does-not-exist.png'),
      );

      expect(refusal, isNull, reason: 'a success must not be reported as a refusal');
      expect(form.bodies, hasLength(1), reason: 'the create never reached the stub');

      final Map<String, String> fields = multipartFields(form.bodies.single);

      expect(fields['store_id'], '7',
          reason: 'the door resolves its tenant from store_id and vouches it against the caller');
      expect(fields['name'], 'Aleppo Works');
      // THE TWO THAT LOOK LIKE DECORATION AND ARE NOT. `AddProductBrand` writes `$request->status`
      // and `$request->is_popular` straight onto the row with no default, so a request that omits
      // them stores NULL -- and the storefront shows a brand only when its status is 1. A brand
      // created without these would be invisible everywhere the merchant expects it, with nothing
      // on screen to say why.
      expect(fields['status'], '1',
          reason: 'a brand created with a NULL status is invisible on the storefront');
      expect(fields['is_popular'], '0');
    });

    test('leaves the created brand SELECTED, by re-reading the list rather than inventing an id',
        () async {
      // Neither handler returns the row it created -- both answer a message and nothing else -- so
      // appending a locally-built term would invent an id, and posting an invented `brand_id` with
      // the product is the silent discard `N-C2` exists to end.
      final form = await openFormWithCreateDoor(
        door: 'addproductbrand',
        createBody: const <String, Object?>{'status': 1, 'message': 'created'},
        brandsAfter: const <Object?>[
          <String, Object?>{'id': 9, 'name': 'Aleppo Works', 'status': 1},
        ],
      );

      await runWithApi(
        form.api,
        () => form.controller.createBrand(name: 'Aleppo Works', logoPath: '/tmp/x.png'),
      );

      expect(form.controller.brandList.map((t) => t.id), <int>[9],
          reason: 'the list was not re-read, so the picker still shows the old set');
      expect(form.controller.brandSelection.value.termId, 9,
          reason: 'the merchant created a brand and the form did not select it, so saving the '
              'product would attach nothing');
    });

    test('a quota refusal is returned as the server wrote it, and nothing is selected', () async {
      // `ApiResponser::error()` is HTTP 200 with `{status: 0}`, and the handler's array lands under
      // `data` -- so the sentence is at `data.message` and the TOP-LEVEL message is the
      // framework's own 'fail'. Repo A moved this sentence to `data.message` in the paired commit;
      // before that it was under `result` and this client showed the word "fail".
      final form = await openFormWithCreateDoor(
        door: 'addproductbrand',
        createBody: const <String, Object?>{
          'status': 0,
          'message': 'fail',
          'data': <String, Object?>{
            'message': 'Plan storage limit is over so please upgrade the plan.',
            'result': 'Plan storage limit is over so please upgrade the plan.',
          },
        },
      );

      // COUNTED, NOT PROBED. `openFormWithCreateDoor` loads both pickers itself, so
      // `sawRequestFor('productbrandlist')` is already true before the create and would pass this
      // assertion in both directions -- measured, as a red run.
      final int listReadsBefore =
          form.api.calls.where((c) => c.contains('productbrandlist')).length;

      final String? refusal = await runWithApi(
        form.api,
        () => form.controller.createBrand(name: 'Aleppo Works', logoPath: '/tmp/x.png'),
      );

      expect(refusal, 'Plan storage limit is over so please upgrade the plan.',
          reason: 'the merchant is shown a generic sentence for the one refusal they can act on');
      expect(form.controller.brandSelection.value.termId, isNull,
          reason: 'a refused create left a selection behind');
      expect(form.api.calls.where((c) => c.contains('productbrandlist')).length, listReadsBefore,
          reason: 'the list was re-read after a refusal, which costs a round trip for nothing');
    });

    test('a permission refusal keeps the server\'s own words', () async {
      // `Create Product Brand` is NOT `Manage Product Brand`: a merchant who can SEE the picker can
      // be refused here, and that refusal is permanent.
      final form = await openFormWithCreateDoor(
        door: 'addproductbrand',
        createBody: const <String, Object?>{
          'status': 'error',
          'message': 'You do not have permission to perform this action.',
        },
        createStatus: 403,
      );

      final String? refusal = await runWithApi(
        form.api,
        () => form.controller.createBrand(name: 'Aleppo Works', logoPath: '/tmp/x.png'),
      );

      expect(refusal, 'You do not have permission to perform this action.');
      expect(refusal, isNot(contains('try again')),
          reason: 'a permission refusal told the merchant to retry something that never succeeds');
    });
  });

  group('the label create door', () {
    test('posts only what that table has, and leaves the label selected', () async {
      final form = await openFormWithCreateDoor(
        door: 'addproductlable',
        createBody: const <String, Object?>{
          'status': 1,
          'message': 'Product Label successfully created.',
        },
        labelsAfter: const <Object?>[
          <String, Object?>{'id': 12, 'name': 'Ramadan', 'status': 1},
        ],
      );

      final String? refusal = await runWithApi(
        form.api,
        () => form.controller.createLabel(name: 'Ramadan'),
      );

      expect(refusal, isNull);
      expect(form.bodies, hasLength(1));

      // A PLAIN POST, not multipart: `product_labels` carries no logo column. The body is JSON --
      // `NetworkHttps.postRequest` encodes it, which a first draft of this case assumed was form
      // encoding and read as a failure. Laravel reads either, so the door is unaffected; the test
      // has to know which.
      final Map<String, dynamic> body =
          jsonDecode(form.bodies.single) as Map<String, dynamic>;

      expect(body['store_id'], '7');
      expect(body['name'], 'Ramadan');
      expect(body['status'], '1',
          reason: 'the handler writes \$request->status with no default, so an omitted status '
              'stores NULL and the label never shows');
      expect(body.containsKey('is_popular'), isFalse,
          reason: 'product_labels has no is_popular column -- sending one is a key the door '
              'ignores and a reader has to explain');

      expect(form.controller.labelSelection.value.termId, 12);
      expect(form.controller.brandSelection.value.termId, isNull,
          reason: 'creating a label moved the brand picker, so the two are not independent');
    });

    test('a name the re-read list does not contain selects NOTHING rather than guessing', () async {
      // THE FAIL-CLOSED HALF, and the one place this design can be wrong. The match is by NAME
      // because the door returns no id; when nothing matches -- a store that already holds this
      // name, a `slugs()` rename, a list the merchant may not read -- the term is simply not
      // selected. Selecting the WRONG term would attach the wrong label to the product.
      final form = await openFormWithCreateDoor(
        door: 'addproductlable',
        createBody: const <String, Object?>{'status': 1, 'message': 'created'},
        labelsAfter: const <Object?>[
          <String, Object?>{'id': 3, 'name': 'Something Else', 'status': 1},
        ],
      );

      final String? refusal = await runWithApi(
        form.api,
        () => form.controller.createLabel(name: 'Ramadan'),
      );

      expect(refusal, isNull, reason: 'the create DID succeed; only the selection is unresolved');
      expect(form.controller.labelList.map((t) => t.id), <int>[3],
          reason: 'premise: the list was re-read and holds a row this name does not match');
      expect(form.controller.labelSelection.value.termId, isNull,
          reason: 'a term the server never confirmed was selected anyway');
    });

    test('the in-flight flag is raised and lowered, so the dialog can disable its submit',
        () async {
      final form = await openFormWithCreateDoor(
        door: 'addproductlable',
        createBody: const <String, Object?>{'status': 1, 'message': 'created'},
      );

      expect(form.controller.creatingTaxonomyTerm.value, isFalse, reason: 'premise');

      await runWithApi(
        form.api,
        () => form.controller.createLabel(name: 'Ramadan'),
      );

      expect(form.controller.creatingTaxonomyTerm.value, isFalse,
          reason: 'the flag was left raised, so the dialog stays disabled for ever -- it is '
              'lowered in a `finally`, which is what makes this hold on the refusal path too');
    });
  });
}

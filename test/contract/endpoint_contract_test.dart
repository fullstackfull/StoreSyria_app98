// Cross-repo API contract guard -- the CLIENT half.
//
// WHY THIS EXISTS. Every path below is a constant compiled into APKs and IPAs
// that are already installed on merchants' phones. An installed copy cannot be
// told that the server renamed a route: it will keep requesting the old path
// until the merchant updates, which for a long tail of devices is never. So a
// server-side rename is not a refactor, it is a silent outage scoped to
// whoever has not updated -- and it fails on the device, where nobody watching
// the server will see it.
//
// The server side of this contract lives in repo A at
// tests/Support/ApiContract/, which holds a generated manifest
// (manifests/flutter-endpoints.json) extracted from THIS file. That guards the
// server against dropping a route the app calls. It cannot guard the app
// against changing a path out from under the server, because it is generated
// FROM the app -- regenerate it and the drift is absorbed silently. This test
// is the other jaw of the vice: the expected values are written out by hand
// here, so changing base_api.dart fails until someone edits this file too, and
// editing this file is the moment to check the server agrees.
//
// RE-MEASURED against repo A's committed manifest
// (tests/Support/ApiContract/manifests/flutter-endpoints.json: base_path
// "/api/admin", 89 endpoint entries of which 81 uncommented, 16 fragments).
// All 81 endpoint paths are byte-identical in both directions and all 16
// fragment field names match: zero drift.
//
// TWO GAPS that measurement exposed, which is why this file grew:
//
//   1. THREE endpoints were missing from both sides. order_repository.dart
//      wrote "/orders/update-status", "/orders/notes/create" and
//      "/orders/notes/delete" as literals instead of declaring them here, so
//      they were absent from the manifest and from this contract: three live
//      endpoints that the server side had no record of the app calling. They
//      are now API constants, which brings the client half to 84. Repo A's
//      manifest still lists 81 and must be regenerated -- recorded as a
//      cross-repo dependency, not edited from here.
//   2. The manifest records fragments by field NAME ONLY, with no values, so
//      a fragment VALUE change (`?store_id=` to `?storeId=`) is invisible to
//      the server-side checker. The published declaration this file keeps in
//      sync (client-endpoints.json) carries the values, so the server side
//      can diff them.
//
// These tests read the real compiled `API` fields rather than grepping the
// source, so a field that is RENAMED or DELETED breaks compilation here --
// which is the loudest possible failure and exactly what is wanted. A field
// that is ADDED cannot break compilation, so `the contract covers every
// endpoint the class declares` parses the source to catch that case.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/utils/base_api.dart';

import '../support/source_tree.dart';

void main() {
  // Keyed by field name so a failure names the constant, not just a path.
  // Values are referenced through `API.<field>` below, so this map and the
  // class cannot drift apart without a compile error or a test failure.
  const expectedEndpoints = <String, String>{
    'addBalanceUrl': '/wallet/add-balance',
    'addCategoryUrl': '/addcategory',
    'addCouponUrl': '/addcoupon',
    'addCustomerUrl': '/AddCustomer',
    'addDeliveryBoyUrl': '/deliveryboyStore',
    'addProductUrl': '/addproduct',
    'addReviewUrl': '/addreview',
    'addShippingUrl': '/addshipping',
    'addTaxUrl': '/addtax',
    'announcementsUrl': '/announcements',
    'assignOrderUrl': '/assignOrders',
    'categoryListUrl': '/categorylist',
    'changeCurrencyUrl': '/updateCurrencyApi',
    'changeLanguageUrl': '/updateStoreLanguage',
    'changeStoreUrl': '/changestore',
    'couponListUrl': '/couponlist',
    'createOrderNoteUrl': '/orders/notes/create',
    'createOrderUrl': '/createOrderViaApi',
    'createProductUrl': '/createproduct',
    'currenciesUrl': '/getCurrenciesApi',
    'customerOrdersUrl': '/customer/orders',
    'customersUrl': '/customerlist',
    'dashboardUrl': '/dashboard',
    'deductBalanceUrl': '/wallet/deduct-balance',
    'deleteCategoryUrl': '/deletecategory',
    'deleteCouponUrl': '/deletecoupon',
    'deleteCustomerUrl': '/destroyCustomer',
    'deleteDeliveryBoyUrl': '/deliveryboysDestroy',
    'deleteOrderNoteUrl': '/orders/notes/delete',
    'deleteOrderUrl': '/deleteorder',
    'deleteProductListUrl': '/deleteproduct',
    'deleteReviewUrl': '/deletereview/',
    'deleteShippingUrl': '/deleteshipping',
    'deleteStoreUrl': '/deletestore',
    'deleteTaxUrl': '/deletetax',
    'deliveryBoysUrl': '/deliveryboysIndex',
    'editOrderNoteUrl': '/orders/notes/update',
    'editProfileUrl': '/editprofile',
    'emailSettingUrl': '/emailsetting',
    'fcmTokenUrl': '/store/fcm-token',
    'generateCodeUrl': '/generatecode',
    'getCurrencyRatesUrl': '/get-currency-rates',
    'getEmailSettingUrl': '/getemailsetting',
    'getLoyaltySettingUrl': '/getloyalitysetting',
    'getStatesUrl': '/getStatesByCountry',
    'getCountriesUrl': '/countries',
    'getCitiesUrl': '/getCitiesByState',
    'getStoreCurrencyLangUrl': '/getCurrentLanguageAndCurrency',
    'getStoreInfoUrl': '/getStoreInfo',
    'helpTopicsUrl': '/help-topics',
    'imageBaseUrl': '/base_url',
    'languagesUrl': '/getAvailableLanguages',
    'loginUrl': '/adminlogin',
    'logoutUrl': '/adminlogout',
    'loyaltySettingUrl': '/loyalitysetting',
    'merchantReleaseNotesUrl': '/merchant-release-notes',
    'myFeaturesUrl': '/my-features',
    'myPlanUrl': '/indexAllPlan',
    'notificationMarkAllReadUrl': '/notification/mark-all-as-read',
    'notificationMarkReadUrl': '/notification/mark-as-read',
    'notificationUrl': '/notification',
    'orderListUrl': '/orderlist',
    'paymentTypesUrl': '/getActivePaymentMethods',
    'productBrandListUrl': '/productbrandlist',
    'productLabelListUrl': '/productlabellist',
    'addProductBrandUrl': '/addproductbrand',
    'addProductLabelUrl': '/addproductlable',
    'stockHoldReleaseUrl': '/stock-holds/{hold}/release',
    'stockHoldsUrl': '/stock-holds',
    'warehousesUrl': '/warehouses',
    'warehouseStockUrl': '/warehouses/stock',
    'warehouseAllocateUrl': '/warehouses/stock/{product}',
    'warehouseTransferUrl': '/warehouses/transfer/{product}',
    'warehousePlaceUrl': '/warehouses/{warehouse}',
    'stocktakeUrl': '/stocktake',
    'stocktakeCountUrl': '/stocktake/count',
    'stocktakeAdjustUrl': '/stocktake/adjust',
    'customerSegmentTierUrl': '/customer-segments/{segment}/tier',
    'customerSegmentsUrl': '/customer-segments',
    'customerSegmentUrl': '/customer-segments/{segment}',
    'customerSegmentMembersUrl': '/customer-segments/{segment}/members',
    'customerSegmentMemberUrl': '/customer-segments/{segment}/members/{customer}',
    'orderPickListUrl': '/orders/pick-list',
    // RET-003 / RET-004, 2026-12-17. The exchange doors, added on BOTH sides in the same change:
    // repo A declares `GET api/admin/order-exchanges` and `POST api/admin/order-exchange` inside
    // the single `Route::prefix('admin')->as('admin.')->group(...)` with `custom.auth` +
    // `AdminApiLog`, and its generated manifest was regenerated from this file in the same pass.
    'orderExchangesUrl': '/order-exchanges',
    'recordOrderExchangeUrl': '/order-exchange',
    'orderReturnsUrl': '/order-returns',
    'orderReturnInspectionUrl': '/order-return-inspection',
    'orderStatusReportUrl': '/order-status-report',
    'recoveryQueueUrl': '/recovery-queue',
    'subscriptionInvoicesUrl': '/subscription-invoices',
    'subscriptionInvoiceUrl': '/subscription-invoice',
    'priceExplanationUrl': '/product-price-explanation',
    'backorderPolicyUrl': '/backorder-policy',
    'backorderPolicyDefaultUrl': '/backorder-policy/default',
    'backorderPolicyPromiseUrl': '/backorder-policy/products/{product}/promise',
    'appStudioUrl': '/app-studio',
    'appStudioProjectUrl': '/app-studio/project',
    'appStudioDraftUrl': '/app-studio/draft',
    'appStudioAssetsUrl': '/app-studio/assets',
    'appStudioValidateUrl': '/app-studio/validate',
    'appStudioCapabilitiesUrl': '/app-studio/capabilities',
    'appStudioGenerateUrl': '/app-studio/generate',
    'appStudioExportsUrl': '/app-studio/exports',
    'priceListsUrl': '/price-lists',
    'priceListRowUrl': '/price-lists/{priceList}',
    'storeMarketsUrl': '/store-markets',
    'inventoryUrl': '/inventory',
    'inventoryHistoryUrl': '/inventory-history',
    'shippingZonesUrl': '/shipping-zones',
    'loyaltyProgrammeUrl': '/loyalty-programme',
    'referralProgrammeUrl': '/referral-programme',
    'marketingCampaignsUrl': '/marketing-campaigns',
    'orderFollowUpUrl': '/order-follow-up',
    'returnPolicyUrl': '/return-policy',
    'salesChannelsUrl': '/sales-channels',
    'merchantAnalyticsUrl': '/merchant-analytics',
    'analyticsCustomReportsUrl': '/analytics-custom-reports',
    'analyticsCustomReportRunUrl': '/analytics-custom-report-run',
    'storeStaffUrl': '/store-staff',
    'storeRolesUrl': '/store-roles',
    'taxRatesUrl': '/tax-rates',
    'addTaxMethodUrl': '/addtaxmethod',
    'updateTaxMethodUrl': '/updatetaxmethod',
    'deleteTaxMethodUrl': '/deletetaxmethod',
    'productListUrl': '/productlist',
    'reviewListUrl': '/reviewlist',
    'reviewStatusUrl': '/reviewstatus',
    'searchCustomerUrl': '/searchCustomerByName',
    'searchDataUrl': '/searchdata',
    'searchProductListUrl': '/searchproduct',
    'searchProductUrl': '/searchProductsByName',
    'shippingListUrl': '/shippinglist',
    'staticsDataUrl': '/staticsdata',
    'taxListUrl': '/taxlist',
    'testMailUrl': '/testmail',
    'toggleCurrencyStatusUrl': '/toggle-currency-status',
    'topOrdersUrl': '/Top_orders',
    'updateCategoryUrl': '/updatecategory',
    'updateCouponUrl': '/updatecoupon',
    'updateCurrencyRateUrl': '/update-currency-rate',
    'updateCustomerUrl': '/update-customer',
    'updateDeliveryBoyUrl': '/deliveryboysUpdate',
    // ORD-008, 2026-11-30. The fulfilment-stage write, added on BOTH sides in the same change:
    // repo A declares `POST api/admin/orders/fulfilment-stage` inside its
    // `Route::prefix('admin')` group with `custom.auth` + `AdminApiLog`, and its generated
    // manifest was regenerated from this file in the same pass (94 -> 95 endpoints).
    'recordCodCollectionUrl': '/orders/cod-collection',
    // `INV-008`, 2026-12-05. The two shipment doors, added on BOTH sides in the same change: repo A
    // declares `POST api/admin/orders/shipment` and `POST api/admin/orders/shipment-state` inside
    // the single `Route::prefix('admin')->as('admin.')->group(...)` declaration with
    // `custom.auth` + `AdminApiLog`.
    'recordOrderShipmentUrl': '/orders/shipment',
    'updateFulfilmentStageUrl': '/orders/fulfilment-stage',
    'updateOrderShipmentStateUrl': '/orders/shipment-state',
    'updateOrderStatusUrl': '/orders/update-status',
    'updatePassDeliveryBoyUrl': '/deliveryboysReset-password',
    'updatePasswordUrl': '/updatepassword',
    'updateProductUrl': '/updateproduct',
    'updateReviewUrl': '/updatereview',
    'updateShippingUrl': '/updateshipping',
    'updateStoreInfoUrl': '/updateStoreOwnerInfo',
    'updateTaxUrl': '/updatetax',
    'viewOrderUrl': '/vieworder',
    'viewProductUrl': '/viewproduct',
    'viewUsedCouponUrl': '/view-used-coupon',
    'walletUrl': '/wallet/transactions',
  };

  const expectedFragments = <String, String>{
    'andFromDateUrl': '&from_date=',
    'andOrdersUrl': '&orders[]=',
    'andPageUrl': '&page=',
    'andStatusUrl': '&delivered_status=',
    'andStoreIdUrl': '&store_id=',
    'andSurfaceUrl': '&surface=',
    'andToDateUrl': '&to_date=',
    'categoryIdUrl': '&category_id=',
    'couponIdUrl': '&coupon_id=',
    'countryQueryUrl': '?country_id=',
    'customerIdUrl': '?customer_id=',
    'deliveryBoyIdUrl': '/',
    'langUrl': '?lang=',
    'mainCategoryUrl': '&maincategory_id=',
    'orderIdUrl': '&order_id=',
    'pageUrl': '?page=',
    'productIdUrl': '&product_id=',
    'shippingIdUrl': '&shipping_id=',
    'storeIdUrl': '?store_id=',
    'taxIdUrl': '&tax_id=',
    'taxMethodIdUrl': '&tax_method_id=',
  };

  // Mirrors the map above onto the real fields. Written out rather than
  // generated because reflection does not exist in Dart AOT, and because a
  // generated version would re-derive the values from the same source it is
  // supposed to be checking.
  final actualEndpoints = <String, String>{
    'addBalanceUrl': API.addBalanceUrl,
    'addCategoryUrl': API.addCategoryUrl,
    'addCouponUrl': API.addCouponUrl,
    'addCustomerUrl': API.addCustomerUrl,
    'addDeliveryBoyUrl': API.addDeliveryBoyUrl,
    'addProductUrl': API.addProductUrl,
    'addReviewUrl': API.addReviewUrl,
    'addShippingUrl': API.addShippingUrl,
    'addTaxUrl': API.addTaxUrl,
    'announcementsUrl': API.announcementsUrl,
    'assignOrderUrl': API.assignOrderUrl,
    'categoryListUrl': API.categoryListUrl,
    'changeCurrencyUrl': API.changeCurrencyUrl,
    'changeLanguageUrl': API.changeLanguageUrl,
    'changeStoreUrl': API.changeStoreUrl,
    'couponListUrl': API.couponListUrl,
    'createOrderNoteUrl': API.createOrderNoteUrl,
    'createOrderUrl': API.createOrderUrl,
    'createProductUrl': API.createProductUrl,
    'currenciesUrl': API.currenciesUrl,
    'customerOrdersUrl': API.customerOrdersUrl,
    'customersUrl': API.customersUrl,
    'dashboardUrl': API.dashboardUrl,
    'deductBalanceUrl': API.deductBalanceUrl,
    'deleteCategoryUrl': API.deleteCategoryUrl,
    'deleteCouponUrl': API.deleteCouponUrl,
    'deleteCustomerUrl': API.deleteCustomerUrl,
    'deleteDeliveryBoyUrl': API.deleteDeliveryBoyUrl,
    'deleteOrderNoteUrl': API.deleteOrderNoteUrl,
    'deleteOrderUrl': API.deleteOrderUrl,
    'deleteProductListUrl': API.deleteProductListUrl,
    'deleteReviewUrl': API.deleteReviewUrl,
    'deleteShippingUrl': API.deleteShippingUrl,
    'deleteStoreUrl': API.deleteStoreUrl,
    'deleteTaxUrl': API.deleteTaxUrl,
    'deliveryBoysUrl': API.deliveryBoysUrl,
    'editOrderNoteUrl': API.editOrderNoteUrl,
    'editProfileUrl': API.editProfileUrl,
    'emailSettingUrl': API.emailSettingUrl,
    'fcmTokenUrl': API.fcmTokenUrl,
    'generateCodeUrl': API.generateCodeUrl,
    'getCurrencyRatesUrl': API.getCurrencyRatesUrl,
    'getEmailSettingUrl': API.getEmailSettingUrl,
    'getLoyaltySettingUrl': API.getLoyaltySettingUrl,
    'getStatesUrl': API.getStatesUrl,
    'getCountriesUrl': API.getCountriesUrl,
    'getCitiesUrl': API.getCitiesUrl,
    'getStoreCurrencyLangUrl': API.getStoreCurrencyLangUrl,
    'getStoreInfoUrl': API.getStoreInfoUrl,
    'helpTopicsUrl': API.helpTopicsUrl,
    'imageBaseUrl': API.imageBaseUrl,
    'languagesUrl': API.languagesUrl,
    'loginUrl': API.loginUrl,
    'logoutUrl': API.logoutUrl,
    'loyaltySettingUrl': API.loyaltySettingUrl,
    'merchantReleaseNotesUrl': API.merchantReleaseNotesUrl,
    'myFeaturesUrl': API.myFeaturesUrl,
    'myPlanUrl': API.myPlanUrl,
    'notificationMarkAllReadUrl': API.notificationMarkAllReadUrl,
    'notificationMarkReadUrl': API.notificationMarkReadUrl,
    'notificationUrl': API.notificationUrl,
    'orderListUrl': API.orderListUrl,
    'paymentTypesUrl': API.paymentTypesUrl,
    'productBrandListUrl': API.productBrandListUrl,
    'productLabelListUrl': API.productLabelListUrl,
    'addProductBrandUrl': API.addProductBrandUrl,
    'addProductLabelUrl': API.addProductLabelUrl,
    'stockHoldReleaseUrl': API.stockHoldReleaseUrl,
    'stockHoldsUrl': API.stockHoldsUrl,
    'warehousesUrl': API.warehousesUrl,
    'warehouseStockUrl': API.warehouseStockUrl,
    'warehouseAllocateUrl': API.warehouseAllocateUrl,
    'warehouseTransferUrl': API.warehouseTransferUrl,
    'warehousePlaceUrl': API.warehousePlaceUrl,
    'stocktakeUrl': API.stocktakeUrl,
    'stocktakeCountUrl': API.stocktakeCountUrl,
    'stocktakeAdjustUrl': API.stocktakeAdjustUrl,
    'customerSegmentTierUrl': API.customerSegmentTierUrl,
    'customerSegmentsUrl': API.customerSegmentsUrl,
    'customerSegmentUrl': API.customerSegmentUrl,
    'customerSegmentMembersUrl': API.customerSegmentMembersUrl,
    'customerSegmentMemberUrl': API.customerSegmentMemberUrl,
    'orderPickListUrl': API.orderPickListUrl,
    'orderExchangesUrl': API.orderExchangesUrl,
    'recordOrderExchangeUrl': API.recordOrderExchangeUrl,
    'orderReturnsUrl': API.orderReturnsUrl,
    'orderReturnInspectionUrl': API.orderReturnInspectionUrl,
    'orderStatusReportUrl': API.orderStatusReportUrl,
    'recoveryQueueUrl': API.recoveryQueueUrl,
    'subscriptionInvoicesUrl': API.subscriptionInvoicesUrl,
    'subscriptionInvoiceUrl': API.subscriptionInvoiceUrl,
    'priceExplanationUrl': API.priceExplanationUrl,
    'backorderPolicyUrl': API.backorderPolicyUrl,
    'backorderPolicyDefaultUrl': API.backorderPolicyDefaultUrl,
    'backorderPolicyPromiseUrl': API.backorderPolicyPromiseUrl,
    'appStudioUrl': API.appStudioUrl,
    'appStudioProjectUrl': API.appStudioProjectUrl,
    'appStudioDraftUrl': API.appStudioDraftUrl,
    'appStudioAssetsUrl': API.appStudioAssetsUrl,
    'appStudioValidateUrl': API.appStudioValidateUrl,
    'appStudioCapabilitiesUrl': API.appStudioCapabilitiesUrl,
    'appStudioGenerateUrl': API.appStudioGenerateUrl,
    'appStudioExportsUrl': API.appStudioExportsUrl,
    'priceListsUrl': API.priceListsUrl,
    'priceListRowUrl': API.priceListRowUrl,
    'storeMarketsUrl': API.storeMarketsUrl,
    'inventoryUrl': API.inventoryUrl,
    'inventoryHistoryUrl': API.inventoryHistoryUrl,
    'shippingZonesUrl': API.shippingZonesUrl,
    'loyaltyProgrammeUrl': API.loyaltyProgrammeUrl,
    'referralProgrammeUrl': API.referralProgrammeUrl,
    'marketingCampaignsUrl': API.marketingCampaignsUrl,
    'orderFollowUpUrl': API.orderFollowUpUrl,
    'returnPolicyUrl': API.returnPolicyUrl,
    'salesChannelsUrl': API.salesChannelsUrl,
    'merchantAnalyticsUrl': API.merchantAnalyticsUrl,
    'analyticsCustomReportsUrl': API.analyticsCustomReportsUrl,
    'analyticsCustomReportRunUrl': API.analyticsCustomReportRunUrl,
    'storeStaffUrl': API.storeStaffUrl,
    'storeRolesUrl': API.storeRolesUrl,
    'taxRatesUrl': API.taxRatesUrl,
    'addTaxMethodUrl': API.addTaxMethodUrl,
    'updateTaxMethodUrl': API.updateTaxMethodUrl,
    'deleteTaxMethodUrl': API.deleteTaxMethodUrl,
    'productListUrl': API.productListUrl,
    'recordCodCollectionUrl': API.recordCodCollectionUrl,
    'recordOrderShipmentUrl': API.recordOrderShipmentUrl,
    'reviewListUrl': API.reviewListUrl,
    'reviewStatusUrl': API.reviewStatusUrl,
    'searchCustomerUrl': API.searchCustomerUrl,
    'searchDataUrl': API.searchDataUrl,
    'searchProductListUrl': API.searchProductListUrl,
    'searchProductUrl': API.searchProductUrl,
    'shippingListUrl': API.shippingListUrl,
    'staticsDataUrl': API.staticsDataUrl,
    'taxListUrl': API.taxListUrl,
    'testMailUrl': API.testMailUrl,
    'toggleCurrencyStatusUrl': API.toggleCurrencyStatusUrl,
    'topOrdersUrl': API.topOrdersUrl,
    'updateCategoryUrl': API.updateCategoryUrl,
    'updateCouponUrl': API.updateCouponUrl,
    'updateCurrencyRateUrl': API.updateCurrencyRateUrl,
    'updateCustomerUrl': API.updateCustomerUrl,
    'updateDeliveryBoyUrl': API.updateDeliveryBoyUrl,
    'updateFulfilmentStageUrl': API.updateFulfilmentStageUrl,
    'updateOrderShipmentStateUrl': API.updateOrderShipmentStateUrl,
    'updateOrderStatusUrl': API.updateOrderStatusUrl,
    'updatePassDeliveryBoyUrl': API.updatePassDeliveryBoyUrl,
    'updatePasswordUrl': API.updatePasswordUrl,
    'updateProductUrl': API.updateProductUrl,
    'updateReviewUrl': API.updateReviewUrl,
    'updateShippingUrl': API.updateShippingUrl,
    'updateStoreInfoUrl': API.updateStoreInfoUrl,
    'updateTaxUrl': API.updateTaxUrl,
    'viewOrderUrl': API.viewOrderUrl,
    'viewProductUrl': API.viewProductUrl,
    'viewUsedCouponUrl': API.viewUsedCouponUrl,
    'walletUrl': API.walletUrl,
  };

  final actualFragments = <String, String>{
    'andFromDateUrl': API.andFromDateUrl,
    'andOrdersUrl': API.andOrdersUrl,
    'andPageUrl': API.andPageUrl,
    'andStatusUrl': API.andStatusUrl,
    'andStoreIdUrl': API.andStoreIdUrl,
    'andSurfaceUrl': API.andSurfaceUrl,
    'andToDateUrl': API.andToDateUrl,
    'categoryIdUrl': API.categoryIdUrl,
    'couponIdUrl': API.couponIdUrl,
    'countryQueryUrl': API.countryQueryUrl,
    'customerIdUrl': API.customerIdUrl,
    'deliveryBoyIdUrl': API.deliveryBoyIdUrl,
    'langUrl': API.langUrl,
    'mainCategoryUrl': API.mainCategoryUrl,
    'orderIdUrl': API.orderIdUrl,
    'pageUrl': API.pageUrl,
    'productIdUrl': API.productIdUrl,
    'shippingIdUrl': API.shippingIdUrl,
    'storeIdUrl': API.storeIdUrl,
    'taxIdUrl': API.taxIdUrl,
    'taxMethodIdUrl': API.taxMethodIdUrl,
  };

  group('endpoint paths are pinned', () {
    test('every endpoint constant still has its contracted value', () {
      // One expect per field so the failure message names the offender
      // instead of dumping an 81-entry map diff.
      for (final entry in expectedEndpoints.entries) {
        expect(
          actualEndpoints[entry.key],
          entry.value,
          reason:
              'API.${entry.key} changed from "${entry.value}" to '
              '"${actualEndpoints[entry.key]}". Installed app builds still '
              'request the old path, so the server must keep answering it '
              '(or this is a breaking release). Update repo A\'s route and '
              'its manifest together with this line.',
        );
      }
    });

    test('the mirror covers every pinned endpoint', () {
      // Guards the test itself: a field added to expectedEndpoints but not to
      // actualEndpoints would otherwise compare null against null-safe absence.
      expect(actualEndpoints.keys.toSet(), expectedEndpoints.keys.toSet());
    });

    test('every query fragment still has its contracted value', () {
      for (final entry in expectedFragments.entries) {
        expect(
          actualFragments[entry.key],
          entry.value,
          reason: 'API.${entry.key} changed; query strings will not parse '
              'server-side the way the controllers expect.',
        );
      }
    });

    test('the mirror covers every pinned fragment', () {
      expect(actualFragments.keys.toSet(), expectedFragments.keys.toSet());
    });
  });

  group('the contract is complete', () {
    test('every endpoint the class declares is covered by the contract', () {
      // A RENAMED or DELETED field is a compile error above. An ADDED one is
      // not, so parse the declarations and insist the contract knows them all.
      // Without this, a new endpoint could ship with no server-side route and
      // nothing here would notice.
      final source = File(
        '${packageRoot().path}/lib/utils/base_api.dart',
      ).readAsStringSync();

      // Comments are blanked first so the commented-out legacy constants
      // (createReviewUrl, the six payment ones) stay out -- they are
      // deliberately dead, and repo A's manifest marks them commented too.
      // (reviewStatusUrl was in that dead set until 0da8cbf made it a live,
      // contracted endpoint -- it is now covered, so it no longer belongs
      // here.) Only the NAMES are needed here; codeOnly() blanks
      // string literals, so the values are not recoverable from it and the
      // value checks are done against the real fields further up.
      final declaredNames = <String>{};
      for (final m in RegExp(
        r'static\s+(?:const\s+)?String\s+(\w+)\s*=',
      ).allMatches(codeOnly(source))) {
        declaredNames.add(m.group(1)!);
      }

      final covered = {
        ...expectedEndpoints.keys,
        ...expectedFragments.keys,
        'baseUrl', // the host, asserted separately below
      };

      final uncovered = declaredNames.difference(covered);

      expect(
        uncovered,
        isEmpty,
        reason:
            'These API constants are declared but not in the contract: '
            '$uncovered. Add each one here AND confirm repo A actually serves '
            'it, then regenerate '
            'tests/Support/ApiContract/manifests/flutter-endpoints.json.',
      );

      // Sanity: the parse found roughly what it should, so a regex that
      // silently matched nothing cannot make this test vacuous.
      expect(
        declaredNames.length,
        greaterThanOrEqualTo(97),
        reason: 'The declaration regex matched only ${declaredNames.length} '
            'constants, which means it has stopped matching base_api.dart and '
            'this test has gone vacuous.',
      );
    });
  });

  group('the base URL', () {
    test('is https, not cleartext', () {
      // An http:// base would send the bearer token in the clear on every
      // request. There is a separate guard for this in
      // test/security/no_certificate_validation_override_test.dart; this one
      // states it as part of the contract.
      expect(API.baseUrl, startsWith('https://'));
    });

    test('carries the /api/admin base path the server contract declares', () {
      // The manifest's "base_path" is exactly this. Every path above is
      // relative to it, so a change here moves all 81 endpoints at once --
      // the single most destructive edit possible in this file.
      expect(API.baseUrl, endsWith('/api/admin'));
    });

    test('has no trailing slash, so joins do not produce a double slash', () {
      // Paths all begin with '/', so a trailing slash here yields
      // "https://host/api/admin//dashboard". Laravel's router does not match
      // that, and it would fail on every endpoint simultaneously.
      expect(API.baseUrl, isNot(endsWith('/')));
    });
  });

  group('path and fragment shapes', () {
    test('every endpoint begins with a single slash', () {
      for (final entry in actualEndpoints.entries) {
        expect(entry.value, startsWith('/'), reason: 'API.${entry.key}');
        expect(
          entry.value,
          isNot(startsWith('//')),
          reason: 'API.${entry.key} would produce a protocol-relative join',
        );
      }
    });

    test('no endpoint contains whitespace or a query string', () {
      // A literal '?' baked into a path constant breaks the moment a caller
      // appends a fragment, because the result has two '?' separators.
      for (final entry in actualEndpoints.entries) {
        expect(
          entry.value,
          isNot(contains(RegExp(r'\s'))),
          reason: 'API.${entry.key} contains whitespace',
        );
        expect(
          entry.value,
          isNot(contains('?')),
          reason: 'API.${entry.key} must not embed a query separator; that is '
              'what the fragment constants are for',
        );
      }
    });

    test('a fragment is either a first-param or a subsequent-param glue', () {
      // These are concatenated onto a URL, so the separator decides whether
      // the result parses at all: '?' must be the first parameter and '&' a
      // later one. Mixing them up yields "...?store_id=1?page=2", where
      // Laravel reads the whole tail as one parameter value.
      for (final entry in actualFragments.entries) {
        if (entry.key == 'deliveryBoyIdUrl') continue; // a path separator
        expect(
          entry.value,
          anyOf(startsWith('?'), startsWith('&')),
          reason: 'API.${entry.key} is neither a "?" nor an "&" fragment',
        );
        expect(
          entry.value,
          endsWith('='),
          reason: 'API.${entry.key} must end with "=" so a value appends '
              'directly',
        );
      }
    });

    test('the "and"-prefixed fragments really are the "&" variants', () {
      // andStoreIdUrl vs storeIdUrl is the whole convention: callers pick by
      // prefix, so a flipped separator is invisible at the call site.
      for (final entry in actualFragments.entries) {
        if (entry.key.startsWith('and')) {
          expect(
            entry.value,
            startsWith('&'),
            reason: 'API.${entry.key} is named "and..." but is not an "&" '
                'fragment',
          );
        }
      }
    });

    test('storeIdUrl and andStoreIdUrl name the same parameter', () {
      // Tenancy rides on store_id. If the two spellings diverged, roughly half
      // the calls would silently drop the tenant discriminator.
      expect(API.storeIdUrl, '?store_id=');
      expect(API.andStoreIdUrl, '&store_id=');
    });
  });

  // =========================================================================
  // Nothing may bypass the API class.
  //
  // Everything above tests the CONSTANTS. All of it is worth nothing if a
  // repository writes its path inline, because then neither this file nor
  // repo A's generated manifest can see that endpoint at all. That was not
  // hypothetical: order_repository.dart did it three times, and those three
  // endpoints were missing from the manifest the server side checks against.
  //
  // The scan reads raw source with line comments dropped -- deliberately NOT
  // codeOnly(), which blanks string literals and would be blind to exactly
  // what is being looked for here.
  // =========================================================================

  group('nothing bypasses the API class', () {
    List<String> codeLines(File file) => file
        .readAsStringSync()
        .split('\n')
        .map((l) => l.trimLeft().startsWith('//') ? '' : l)
        .toList();

    test('no endPoint is assigned a literal path', () {
      final offenders = <String>[];
      var assignments = 0;

      // Either quote style. The double-quote form is the one that shipped,
      // and a single-quote-only grep is how it stayed hidden.
      final literal = RegExp('endPoint' r'\s*=\s*' '["' "']/");
      final anyAssignment = RegExp('endPoint' r'\s*=');

      for (final file in libDartFiles()) {
        final lines = codeLines(file);

        for (var i = 0; i < lines.length; i++) {
          if (anyAssignment.hasMatch(lines[i])) assignments++;
          if (literal.hasMatch(lines[i])) {
            offenders.add('${relative(file)}:${i + 1}:${lines[i].trim()}');
          }
        }
      }

      expect(
        assignments,
        greaterThanOrEqualTo(25),
        reason: 'Only $assignments endPoint assignments were found, so this '
            'scan has stopped matching the repositories and has gone vacuous.',
      );

      expect(
        offenders,
        isEmpty,
        reason: 'Declare the path in lib/utils/base_api.dart and add it to '
            'this contract, then regenerate repo A\'s manifest. A path only '
            'the repository knows about is a route the server can delete '
            'without anything failing until a merchant\'s phone calls it.\n'
            '${offenders.join('\n')}',
      );
    });

    test('no literal path is handed straight to the network layer', () {
      final offenders = <String>[];

      final inline = RegExp(
        r'(getRequest|postRequest|putRequest|deleteRequest|patchRequest)\s*\(\s*'
        '["' "']/",
      );

      for (final file in libDartFiles()) {
        final lines = codeLines(file);

        for (var i = 0; i < lines.length; i++) {
          if (inline.hasMatch(lines[i])) {
            offenders.add('${relative(file)}:${i + 1}:${lines[i].trim()}');
          }
        }
      }

      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });

    test('the regexes match the defect they are supposed to catch', () {
      // The three literals that really shipped, so a typo cannot make the two
      // scans above silently green.
      final literal = RegExp('endPoint' r'\s*=\s*' '["' "']/");

      expect(
        literal.hasMatch('    String endPoint = "/orders/update-status";'),
        isTrue,
      );
      expect(
        literal.hasMatch("    String endPoint = '/orders/notes/create';"),
        isTrue,
      );
      expect(
        literal.hasMatch(
          '    String endPoint = "\${API.taxListUrl}\${API.storeIdUrl}";',
        ),
        isFalse,
      );
    });

    test('only base_api.dart knows the /api/ base path', () {
      // A full URL pasted into a controller would survive every test above
      // and would not move when the base path does.
      final offenders = <String>[];

      for (final file in libDartFiles()) {
        final path = relative(file);
        if (path == 'lib/utils/base_api.dart') continue;

        final lines = codeLines(file);

        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('/api/')) {
            offenders.add('$path:${i + 1}:${lines[i].trim()}');
          }
        }
      }

      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });

  // =========================================================================
  // The published declaration.
  //
  // Repo A's manifest is GENERATED FROM this app, so regenerating it absorbs
  // drift silently -- the known weakness of the server-side jaw.
  // test/contract/client-endpoints.json is the opposite: committed HERE and
  // verified against the real constants, so the server side has a file it can
  // diff rather than a generator it has to trust. It also carries the
  // fragment VALUES, which the manifest does not record at all.
  // =========================================================================

  group('the published client declaration stays in sync', () {
    late Map<String, dynamic> published;

    setUpAll(() {
      published = jsonDecode(
        File('${packageRoot().path}/test/contract/client-endpoints.json')
            .readAsStringSync(),
      ) as Map<String, dynamic>;
    });

    test('its endpoints are exactly the contracted endpoints', () {
      expect(
        Map<String, String>.from(published['endpoints'] as Map),
        expectedEndpoints,
        reason: 'test/contract/client-endpoints.json and this contract '
            'disagree. The JSON is what the server side diffs against, so it '
            'has to move in the same commit as the constant.',
      );
    });

    test('its fragments are exactly the contracted fragments', () {
      expect(
        Map<String, String>.from(published['fragments'] as Map),
        expectedFragments,
      );
    });

    test('it publishes the live base url and base path', () {
      expect(published['base_url'], API.baseUrl);
      expect(API.baseUrl, endsWith(published['base_path'] as String));
    });

    test('the counts are stated, so a silent addition cannot pass', () {
      // 84 -> 86 endpoints and 16 -> 18 fragments on 2026-11-27 [SUPPORT-002],
      // and the regeneration question this counter exists to force WAS asked
      // and answered: repo A's manifest was regenerated in the same change
      // (flutter-endpoints.json 92 -> 94 entries, server-api-routes.json
      // 208 -> 210) and its pinned field-to-path hash moved with it.
      //
      // THE DELTA:
      //   announcementsUrl  /announcements     GET, api/admin
      //   helpTopicsUrl     /help-topics       GET, api/admin
      //   langUrl           ?lang=
      //   andSurfaceUrl     &surface=
      //
      // SUPPORT-002 is contextual help and announcements on the web AND
      // Flutter. The web panel has carried a platform announcement banner
      // since CTRL-003 and api/admin was left untouched, so a merchant who
      // only uses this app was told nothing at all when the platform
      // announced maintenance. These are that surface.
      //
      // 86 -> 87 endpoints on 2026-11-30 [ORD-008], fragments unchanged at 18,
      // and the same regeneration question asked and answered: repo A declares
      // the route in the same change and its manifest was regenerated from
      // this file (flutter-endpoints.json 94 -> 95 entries, with its pinned
      // field-to-path hash and server-api-routes.json moving in step).
      //
      // THE DELTA:
      //   updateFulfilmentStageUrl  /orders/fulfilment-stage   POST, api/admin
      //
      // The picked/packed fulfilment stage. A SEPARATE endpoint from
      // `/orders/update-status` because it writes a separate table and never
      // touches `orders` -- which is what keeps a staged order reporting a
      // `delivered_status` every installed copy of this app already
      // understands. The server could already REPORT the stage on `vieworder`
      // and had no token-authenticated way to MOVE one.
      //
      // 86 -> 87 endpoints on 2026-12-05 [`P04-FL-03` / `J57`], fragments
      // unchanged at 18. The regeneration question this counter exists to force
      // is ASKED AND NOT YET ANSWERED, and it is recorded that way rather than
      // claimed: repo A declares the route on branch `claude/w11-e-cod`, which
      // is NOT MERGED, so its manifest cannot be regenerated from here and the
      // integrator carries it. This app's half is complete and this count is
      // what makes the other half's absence visible.
      //
      // THE DELTA:
      //   recordCodCollectionUrl  /orders/cod-collection   POST, api/admin
      //
      // The COD cash-collection recording door. The same promotion that created
      // it also closed the payment-status door this app has always used, so
      // without this endpoint a merchant is told to record a collection in an
      // app with nowhere to record one -- which is the locked door owner ruling
      // `J57` refused in terms.
      //
      // ── A MISSING LINE, AND IT COST A FINDING ───────────────────────────────
      //
      // THE TWO BLOCKS ABOVE BOTH SAY "86 -> 87", AND BOTH ARE CORRECT: `8a1a3c7`
      // ("Drop the duplicate deleteProductUrl, and move both counts with it")
      // sits BETWEEN them and took the count 87 -> 86, leaving no delta line of
      // its own. So the real sequence is 84 -> 86 -> 87 -> 86 -> 87, and reading
      // the two blocks side by side makes it look off by one.
      //
      // A REMOVAL IS A CENSUS EDIT TOO, which is the half nobody expects: it
      // reads as a tidy-up rather than as a change to a counted set, and this
      // repository has recorded the same class landing on an integrator three
      // censuses at a time. A provisional "one of these comments is off by one"
      // finding was raised against this block and is WITHDRAWN here -- the
      // instrument was the git history of the file, not a comparison of two
      // comments, and that is the cheap check worth copying.
      //
      // 87 -> 89 endpoints on 2026-12-05 [`INV-008`], fragments unchanged at 18,
      // and the regeneration question this counter exists to force is ASKED AND
      // NOT YET ANSWERED, recorded that way rather than claimed: repo A declares
      // both routes on branch `claude/m-e-ship`, which is NOT MERGED, so its
      // manifest cannot be regenerated from here and the integrator carries it.
      // This app's half is complete and this count is what makes the other
      // half's absence visible.
      //
      // THE DELTA:
      //   recordOrderShipmentUrl       /orders/shipment         POST, api/admin
      //   updateOrderShipmentStateUrl  /orders/shipment-state   POST, api/admin
      //
      // Recorded shipments: a parcel with its own lines, quantities, carrier and
      // waybill, and the four-state machine that moves it. TWO endpoints and not
      // one, because recording a parcel and moving an existing parcel's state
      // are different writes with different refusals -- and BOTH are separate
      // from `/orders/update-status` and from `/orders/fulfilment-stage`, which
      // is what keeps a partially shipped order reporting a `delivered_status`
      // every installed copy of this app already understands.
      //
      // 89 -> 91 on 2026-12-06 [`P02-K12`]. THE DELTA:
      //   notificationMarkReadUrl     /notification/mark-as-read      POST, api/admin
      //   notificationMarkAllReadUrl  /notification/mark-all-as-read  POST, api/admin
      //
      // The merchant's notification read state, written back. SINGULAR
      // `notification`, matching this app's own list path, and the plural is
      // not available: `api/admin/notifications/mark-as-read` and
      // `notifications/mark-all-as-read` already exist in the same route group
      // bound to `DeliveryBoyNotificationController` -- a different principal's
      // notifications on a different table -- and re-declaring either path
      // would REPLACE the courier's route rather than add one.
      //
      // TWO endpoints and not one, for the reason the shipment pair records:
      // marking one row read and marking a whole store's rows read are
      // different writes. The second cannot be a loop over the first on the
      // client, because the list holds one page of twenty and the fact is about
      // every row the caller may read.
      //
      // 91 -> 93 on 2026-12-06 [`N-C2`], fragments unchanged at 18. THE DELTA:
      //   productBrandListUrl  /productbrandlist  GET, api/admin
      //   productLabelListUrl  /productlabellist  GET, api/admin
      //
      // The product form's two taxonomy pickers. `products.brand_id` and
      // `products.label_id` have existed since 2024 and both product writers
      // now accept them, and NINE brand/label routes were already declared in
      // the same route group -- add, update, delete, status and popular for
      // each -- of which NOT ONE reads the set. So this app could create,
      // rename, delete and toggle a brand it could never list, and could never
      // put one on a product.
      //
      // Both are unpaginated BY DESIGN: a brand set is a picker the form has to
      // show in full, and a second request to complete a dropdown is a worse
      // contract than one call.
      //
      // THE REGENERATION QUESTION THIS COUNTER EXISTS TO FORCE IS ASKED AND NOT
      // YET ANSWERED, and recorded that way rather than claimed: repo A
      // declares both routes on branch `claude/p-n-apicontract`, which is NOT
      // MERGED, so its manifest cannot be regenerated from here and the
      // integrator carries it. This app's half is complete and this count is
      // what makes the other half's absence visible.
      //
      // 93 -> 94 on 2026-12-06, fragments unchanged at 18. THE DELTA:
      //   reviewStatusUrl  /reviewstatus  GET, api/admin
      //
      // The review-moderation status read, served by repo A at `routes/api.php`
      // (`Api\DashboardController::ReviewStatus`), verified in repo A rather than
      // assumed. `0da8cbf` declared it in base_api.dart, in the contract map and
      // its API mirror above, and in client-endpoints.json -- but did NOT move
      // this count, so the count test is what caught the omission, which is
      // exactly what it exists for (a silent addition cannot pass). Repo A's
      // tests/Support/ApiContract/manifests/flutter-endpoints.json regeneration
      // is OWED and carried by the integrator.
      //
      // 94 -> 96 on 2026-12-13, fragments unchanged at 18. THE DELTA:
      //   addProductBrandUrl  /addproductbrand   POST multipart, api/admin
      //   addProductLabelUrl  /addproductlable   POST,           api/admin
      //
      // `P02-K8`. The nine brand/label routes this counter's own note above
      // calls out are still nine, and this closes the two of them a merchant
      // actually needs from the product form: a store with no brands used to
      // show an empty picker and send the merchant to the web admin mid-task.
      // Rename, delete and the status/popular toggles stay unreachable ON
      // PURPOSE -- the product form is not a taxonomy manager, and the note
      // above should not be read as owing them.
      //
      // THE LABEL SPELLING IS THE SERVER'S: `addproductlable`, with the typo,
      // is the declared route. Correcting it here would 404.
      //
      // AND THE REGENERATION THE NOTE ABOVE RECORDED AS OWED IS NO LONGER
      // OWED FOR THE LIST PAIR: repo A's flutter-endpoints.json was
      // regenerated on 2026-12-13 (94 -> 95 fields, hash moved, both pins in
      // FlutterEndpointManifestTest moved in the same commit), so that
      // paragraph's "cannot be regenerated from here" is now history rather
      // than status. What IS owed by THIS change is the same regeneration
      // again, for these two fields, and it is carried in repo A in the
      // commit that pairs with this one rather than left to the integrator.
      // 96 -> 98 on 2026-12-13, fragments unchanged at 18. THE DELTA:
      //   stockHoldsUrl         /stock-holds                  GET + POST
      //   stockHoldReleaseUrl   /stock-holds/{hold}/release    POST
      //
      // `INV-002`. The server declared three reserved-stock doors inside the
      // admin group with the note that "no installed copy of the app calls it
      // yet", so what a merchant had PROMISED out of their stock was visible
      // only in a desktop browser. These two constants are all three doors:
      // the list and the place call share `/stock-holds` and differ by verb,
      // which the server's own route comment records as not colliding because
      // the later-declaration-replaces rule is per method+URI.
      //
      // THE RELEASE CONSTANT CARRIES THE SERVER'S `{hold}` PLACEHOLDER, and
      // that is the point rather than documentation: `ContractChecker` matches
      // a route-parameter segment against anything, so this resolves EXACTLY
      // against the registered `api/admin/stock-holds/{hold}/release` and a
      // rename on the server reddens the gate. A path assembled inline from a
      // bare id would have been invisible to it. It is this app's only
      // parameterised endpoint constant.
      //
      // Repo A's flutter-endpoints.json regeneration and both pins in
      // FlutterEndpointManifestTest are carried in the commit that pairs with
      // this one, not left to the integrator.
      //
      // 98 -> 101 endpoints and 18 -> 19 fragments on 2026-12-13. THE DELTA:
      //   customerSegmentsUrl      /customer-segments                 GET
      //   customerSegmentTierUrl   /customer-segments/{segment}/tier  GET
      //   orderPickListUrl         /orders/pick-list                  GET
      //   andOrdersUrl             &orders[]=
      //
      // `MKT-005`/`GAP-191` and `ORD-008` -- TWO PARITY ITEMS THAT NEEDED A NEW
      // SERVER ROUTE, AND THAT IS WHY THEY ARE LATE RATHER THAN MISSED. Both
      // were reported as residuals by an earlier lane precisely because no
      // `api/admin` door existed to call: the membership tier was declared ONLY
      // in `routes/web.php`'s panel group, and the wave pick list was a web GET
      // returning a Blade keyed on `?orders[]=`. Adding the routes was
      // authorised; the three constants here are the client half.
      //
      // THREE CONSTANTS FOR TWO ITEMS, because a tier door needs a LIST door to
      // be reachable at all: nothing in this app carried a segment id, measured
      // before either was built (`segment` occurred in three files of `lib/` and
      // in none of them as an identifier). A detail endpoint whose only caller
      // would be a merchant typing a primary key is not parity.
      //
      // `customerSegmentTierUrl` CARRIES THE SERVER'S `{segment}` PLACEHOLDER,
      // in `stockHoldReleaseUrl`'s style and for the same reason rather than for
      // documentation: `ContractChecker` matches a route-parameter segment
      // against anything, so it resolves EXACTLY against the registered
      // `api/admin/customer-segments/{id}/tier` and a server-side rename reddens
      // the gate, while a path assembled inline from a bare id would be
      // invisible to it. It is now this app's SECOND parameterised endpoint
      // constant -- the note on `stockHoldReleaseUrl` above says "only", which
      // was true when it was written.
      //
      // `andOrdersUrl` IS THE FIRST REPEATED FRAGMENT IN THIS FILE. A wave names
      // several orders, so the client appends it once per id -- PHP reads
      // `orders[]=1&orders[]=2` as an array, and a comma-joined single value
      // would arrive as one string the server drops.
      //
      // Repo A's flutter-endpoints.json regeneration and the pins in
      // FlutterEndpointManifestTest are carried in the commit that pairs with
      // this one, not left to the integrator.
      //
      // 101 -> 103 on 2026-12-15 [INV-001 / INV-002, repo A's P04-P4-02 gap (b)]:
      //   warehousesUrl       /warehouses         GET
      //   warehouseStockUrl   /warehouses/stock   GET
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declared both routes in the
      // paired commit, so flutter-endpoints.json goes 102 -> 104 and
      // server-api-routes.json 224 -> 226. Every delta before the segment/pick-list
      // one was a client reaching a door that already existed; this is the second
      // where the route did not exist, and the pair of counts is what says which
      // kind of change a delta was.
      //
      // WHY THIS APP NEEDED THEM. The merchant web panel has shipped warehouse
      // screens since Phase 04; `api/admin` had NO warehouse route at all, so a
      // merchant holding only this app could read a product's total stock and
      // never which warehouse held it. The six `warehouse` matches that were in
      // `lib/` before this change were all order and pick-list files.
      //
      // **THIS PARAGRAPH SAID "ONLY THE READS" AND WAS SUPERSEDED THE SAME DAY**,
      // on this reasoning: *"`warehouses.allocate` and `.transfer` are not
      // contracted here because repo A did not publish them: they rest on
      // `lockForUpdate()`, which compiles to nothing on the SQLite its suites run
      // against, so the concurrency guarantee a stock-MOVE door would rest on
      // cannot be measured there."* Every clause is true and the conclusion was
      // not: the doors call mutators the web panel has used since `INV-001`, whose
      // locks ARE measured on MariaDB by two harnesses that already existed in
      // repo A. The last sentence of that paragraph still stands and is why this
      // file moved in the same breath as the server: a constant for a route the
      // server does not serve reddens `check-contract.php`.
      //
      // 103 -> 105 on 2026-12-15 [INV-001 / INV-003, the write half]:
      //   warehouseAllocateUrl   /warehouses/stock/{product}      POST
      //   warehouseTransferUrl   /warehouses/transfer/{product}   POST
      //
      // THE SERVER SIDE MOVES WITH THIS ONE TOO: flutter-endpoints.json 104 -> 106
      // and server-api-routes.json 226 -> 228, so the pair again says a new SURFACE
      // rather than a new caller of an old one.
      //
      // BOTH ARE PARAMETERISED, so the count of parameterised constants goes 2 -> 4.
      // `{product}` is a PATH segment, which `ContractChecker` does see -- unlike
      // `?page=` and `?product_id=`, which is why the two READ doors did not move
      // that count and these two do.
      //
      // NEITHER IS PARAMETERISED, so the count of parameterised constants stays at
      // two. `/warehouses/stock` takes `?page=` and `?product_id=` as QUERY values
      // and `ContractChecker` never sees a query string, which is why the
      // pagination contract lives in repo A's Inv001WarehouseApiContractTest and
      // the composition is asserted further down this file instead.
      //
      // 105 -> 108 on 2026-12-15 [INV-003, stocktake and adjustment]:
      //   stocktakeUrl         /stocktake          GET
      //   stocktakeCountUrl    /stocktake/count    POST
      //   stocktakeAdjustUrl   /stocktake/adjust   POST
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: flutter-endpoints.json 106 -> 109 and
      // server-api-routes.json 228 -> 231, so the pair again says a NEW SURFACE
      // rather than a new caller of an old one.
      //
      // AND THE SURFACE IS OLDER THAN THE DOORS. The merchant web panel has had
      // `stocktake`, `stocktake/count` and `stocktake/adjust` since 2026-12-06 --
      // `StocktakeController`, its three routes and its own Blade views -- while
      // `api/admin` declared no stocktake route at all. A merchant holding only
      // this app could read a stock figure and had no way to correct it from the
      // device they were holding while standing at the shelf; the whole gap was
      // the admin door and this app's screen, which is what `INV-003` names:
      // «حركات مخزنية وجرد وتحويلات وتسويات».
      //
      // NONE OF THE THREE IS PARAMETERISED, so the count of parameterised
      // constants stays at FOUR. The product and the variant travel in the POST
      // BODY and the store in a QUERY value, and `ContractChecker` sees neither --
      // which is why the body's own shape is pinned in repo A's
      // Inv003StocktakeApiContractTest rather than here.
      //
      // `WarehouseApiController`'s docblock said a stocktake door was an OWNER
      // DECISION and this change does not refute it: the owner took it, on
      // 2026-12-15. The note there is marked superseded rather than deleted,
      // because the reasoning was sound when it was written and a reader who
      // finds the route needs to know which it was.
      // 108 -> 110 on 2026-12-16 [GAP-1045, the last two thirds of a three-part
      // parity row]:
      //   merchantReleaseNotesUrl   /merchant-release-notes   GET
      //   myFeaturesUrl             /my-features              GET
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: flutter-endpoints.json 109 -> 111 and
      // server-api-routes.json 231 -> 233, so the pair again says a new SURFACE
      // rather than a new caller of an old one.
      //
      // THE ROW ASKED FOR THREE AND ONE WAS ALREADY BUILT, which is worth stating
      // here because the arithmetic looks short otherwise. `announcementsUrl` and
      // `helpTopicsUrl` above are `J45`'s half, published earlier with their own
      // screen; only `J46`'s release notes and `J47`'s feature explanation were
      // missing. The register row carries the dated correction.
      //
      // NEITHER IS PARAMETERISED, so the count of parameterised constants stays at
      // FOUR. Each takes `?lang=` as a QUERY value, which `ContractChecker` never
      // sees -- the same reason the warehouse READ doors did not move that count.
      //
      // NEITHER ADDS A `response_keys_read` ENTRY, AND THAT IS A DECISION RATHER
      // THAN AN OMISSION. That block carries keys whose absence would blank a
      // shipped tile while the screen looks normal AND which the server's own
      // suites do not know this app reads -- the second half is what makes it a
      // cross-repo guard. It does not hold here: repo A's
      // Gap1045ReleaseNotesAndFeaturesContractTest pins the exact key SET of both
      // payloads in BOTH directions, written from these screens' readers in the
      // same change, so dropping `sentence` or `released_at` reddens a blocking
      // suite over there rather than silently blanking a row here. Publishing them
      // would add a second, weaker copy of a guard that already exists.
      //
      // 110 -> 112 on 2026-12-17 [RET-003 / RET-004, the exchange doors]:
      //   orderExchangesUrl        /order-exchanges   GET
      //   recordOrderExchangeUrl   /order-exchange    POST
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declares both routes in the
      // paired commit, so flutter-endpoints.json goes 111 -> 113 and
      // server-api-routes.json 233 -> 235, so the pair again says a new SURFACE
      // rather than a new caller of an old one. The merchant web panel has
      // recorded exchanges against a delivered order since `RET-003`
      // (`OrderController::order_exchange`); `api/admin` had no exchange route at
      // all, so a merchant holding only this app could not serve an exchange from
      // the device at the counter.
      //
      // NEITHER IS PARAMETERISED, so the count of parameterised constants stays at
      // FOUR. The order id travels as a QUERY value on the GET and in the POST
      // BODY on the write, and `ContractChecker` sees neither -- which is why the
      // body's own shape and the never-401 refusal envelope are pinned in repo A's
      // OrderExchangeApiContractTest rather than here, the same division the
      // stocktake and warehouse doors took.
      //
      // NEITHER ADDS A `response_keys_read` ENTRY, for the reason the GAP-1045 pair
      // above records: repo A's OrderExchangeApiContractTest pins the exact row key
      // set of both the read list and the write response, written from this app's
      // `ExchangeRecord.fromJson` in the same change, so dropping a field reddens a
      // blocking suite over there rather than silently blanking this screen.
      //
      // 112 -> 113 on 2026-12-17 [RET-002, the return-inspection worklist read door]:
      //   orderReturnsUrl   /order-returns   GET
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declares the route in the paired
      // commit, so flutter-endpoints.json goes 113 -> 114 and server-api-routes.json
      // 235 -> 236 -- a new SURFACE, not a new caller of an old one. The merchant web
      // panel has shown the return-inspection queue since `RET-002`
      // (`OrderReturnQueueController`); `api/admin` had no door, so a merchant holding
      // only this app could not work the return worklist from the counter.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. The
      // state, page and per-page travel as INLINE query fragments (`&return_state=`,
      // `&page=`, `&per_page=`), built in the repository rather than declared as `API.`
      // constants, so `expectedFragments` does not move. The envelope, the no-money
      // guarantee and the never-401 refusal are pinned in repo A's
      // OrderReturnQueueApiContractTest, the same division the exchange doors took.
      //
      // 113 -> 114 on 2026-12-17 [RET-002, the return-inspection WRITE door]:
      //   orderReturnInspectionUrl   /order-return-inspection   POST
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declares the POST route in the
      // paired commit, so flutter-endpoints.json goes 114 -> 115 and
      // server-api-routes.json 236 -> 237 -- a new SURFACE (the write twin of the web
      // panel's `order.return.inspection`), not a new caller of an old one. The read
      // door above lists the worklist; this one records a line's verdict, so a merchant
      // holding only this app could read returns but not clear them from the counter.
      //
      // NOT PARAMETERISED, so the count stays at FOUR. `lang` rides the query and the
      // order/line/verdict travel in the POST body, so `expectedFragments` does not
      // move. The recorded-verdict envelope, the no-money guarantee and the never-401
      // refusal are pinned in repo A's OrderReturnQueueApiContractTest.
      //
      // 114 -> 115 on 2026-12-17 [ANA-002, the order-status count READ door]:
      //   orderStatusReportUrl   /order-status-report   GET
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declares the GET route in the paired
      // commit, so flutter-endpoints.json goes 115 -> 116 and server-api-routes.json
      // 237 -> 238 -- a new SURFACE (the admin-API twin of the web order-status report),
      // not a new caller of an old one. `routes/api.php` held no order-status route
      // before this change, while the web report has shown the count since ANA-002.
      //
      // NOT PARAMETERISED, so the count stays at FOUR. `lang` and the opt-in `ss_period`
      // ride the query as inline fragments, so `expectedFragments` does not move. The
      // counts/total/period envelope, the no-money guarantee and the never-401 refusal
      // are pinned in repo A's OrderStatusAnalyticsApiContractTest.
      //
      // 115 -> 116 on 2026-12-17 [MKT-007, the recovery-queue READ door]:
      //   recoveryQueueUrl   /recovery-queue   GET
      //
      // THE SERVER SIDE MOVES WITH THIS ONE: repo A declares the GET route in the paired
      // commit, so flutter-endpoints.json goes 116 -> 117 and server-api-routes.json
      // 239 -> 240 -- a new SURFACE (the admin-API twin of the web recovery queue), not a
      // new caller of an old one. `routes/api.php` held no recovery-queue route before
      // this change, while the web panel has shown the queue since MKT-007.
      //
      // NOT PARAMETERISED, so the count stays at FOUR. `lang` rides the query and the
      // `limit`/`offset` page the read as inline fragments, so `expectedFragments` does
      // not move. The candidates/total/sending envelope, the no-money guarantee (the table
      // has no amount column) and the never-401 refusal are pinned in repo A's
      // RecoveryQueueApiContractTest. The `sending.enabled` literal false -- there is no
      // send control on this door -- is asserted there too.
      //
      // 116 -> 118 on 2026-12-17 [SAAS-001, the subscription-invoice READ doors]:
      //   subscriptionInvoicesUrl   /subscription-invoices       GET  (list)
      //   subscriptionInvoiceUrl    /subscription-invoice         GET  (one in full)
      //
      // TWO new callers in one slice, both GET. THE SERVER SIDE MOVES WITH THEM: repo A
      // declares both GET routes in the paired commit, so flutter-endpoints.json goes
      // 117 -> 119 and server-api-routes.json 240 -> 242 -- a new SURFACE (the admin-API
      // twin of the web billing screen's invoice list and single-invoice view), not a new
      // caller of an old route. `routes/api.php` held no subscription-invoice route before.
      //
      // NOT PARAMETERISED, so the count stays at FOUR. `lang` rides the query and the single
      // door's `number` is an inline `?number=` fragment, so `expectedFragments` does not
      // move. The list/single envelopes, the money-IS-present guarantee (an invoice is a
      // statement, quoted as a two-place string) and the never-401 refusal are pinned in
      // repo A's Saas001SubscriptionInvoicesApiContractTest.
      //
      // 118 -> 119 on 2026-12-18 [PRICE-006, the price-explanation READ door]:
      //   priceExplanationUrl   /product-price-explanation   GET
      //
      // A NEW CALLER OF A DOOR THAT ALREADY EXISTED, not a new surface: repo A declared
      // `GET api/admin/product-price-explanation` under PRICE-006 with the note that no installed
      // copy of the app called it yet, so the server route and its server-api-routes.json entry
      // predate this constant. The web panel has shown the price-explanation preview since PRICE-006;
      // a merchant holding only this app could not ask a product why it costs what it costs. So repo
      // A's flutter-endpoints.json moves (119 -> 120, a client gap closing against an existing door)
      // while server-api-routes.json does NOT -- the pair of counts says which kind of change this
      // was, the division this file's own deltas record.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `id`, the optional
      // `variant_id`/`qty` and `lang` all ride the query, built inline in the repository, so
      // `expectedFragments` does not move. The envelope -- `product`, `explanation` with its eleven
      // keys, `notes`, the money that legitimately travels, the `reconciled` flag and the never-401
      // refusal -- is pinned in repo A's ProductPriceExplanationApiContractTest, the same division the
      // stocktake, warehouse, exchange and return doors took.
      //
      // 119 -> 120 on 2026-12-18 [INV-006(b), the backorder-policy READ door]:
      //   backorderPolicyUrl   /backorder-policy   GET
      //
      // A NEW CALLER OF A DOOR THAT ALREADY EXISTED, not a new surface: repo A declared
      // `GET api/admin/backorder-policy` under INV-006(a) with the note that no installed copy of the
      // app called it yet, so the server route and its server-api-routes.json entry (242 -> 243)
      // predate this constant. The web panel has shown the backorder policy since INV-006; a merchant
      // holding only this app could not see which products accept backorders or when they restock. So
      // repo A's flutter-endpoints.json moves (120 -> 121, a client gap closing against an existing
      // door) while server-api-routes.json does NOT -- the pair of counts says which kind of change
      // this was.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `per_page`, `page`
      // and `lang` all ride the query, built inline in the repository, so `expectedFragments` does not
      // move. The envelope -- `store_default`, `choices`, `products` with their four keys, the page
      // window, the `max_price` constant and the never-401 refusal -- plus the NO-MONEY guarantee (a
      // backorder is a permission and a date) are pinned in repo A's BackorderPolicyApiContractTest.
      //
      // 120 -> 121 on 2026-12-18 [PRICE-002(b), the price-lists READ door]:
      //   priceListsUrl   /price-lists   GET
      //
      // A NEW CALLER OF A DOOR THAT ALREADY EXISTED, not a new surface: repo A declared
      // `GET api/admin/price-lists` under PRICE-002(a) with the note that no installed copy of the
      // app called it yet, so the server route and its server-api-routes.json entry (243 -> 244)
      // predate this constant. The web panel has shown the price-list screen since PRICE-002; a
      // merchant holding only this app could not see the configured prices their shoppers are charged
      // against. So repo A's flutter-endpoints.json moves (121 -> 122, a client gap closing against an
      // existing door) while server-api-routes.json does NOT -- the pair of counts says which kind of
      // change this was.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `per_page`, `page`
      // and `lang` all ride the query, built inline in the repository, so `expectedFragments` does not
      // move. The envelope -- `rows` with their eleven keys, the page window, the trimmed `unit_price`
      // string, the `max_price` constant and the never-401 refusal -- plus the no-steering guarantee
      // (no store/market/segment id is sent) are pinned in repo A's PriceListApiContractTest.
      //
      // 121 -> 122 on 2026-12-18 [PRICE-002(c), the store-markets READ door]:
      //   storeMarketsUrl   /store-markets   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/store-markets` in the SAME change (server-api-routes.json 244 -> 245), so both
      // manifests move together here, unlike the two steps above where only the client half moved.
      // The web panel has shown the markets screen since PRICE-002; a merchant holding only this app
      // could not see the regions their price lists target. So repo A's flutter-endpoints.json moves
      // (122 -> 123) alongside the server manifest -- the pair of counts says this was a brand-new
      // door, not a client catching up to an existing one.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `per_page`, `page`
      // and `lang` all ride the query, built inline in the repository, so `expectedFragments` does not
      // move. The envelope -- `markets` with their six keys, `default_market_id`, the page window, the
      // `max_price` constant and the never-401 refusal -- plus the NO-MONEY guarantee (a market is a
      // name, a handle and two flags; the only number is a price-row count) and the no-naming
      // guarantee (no `market_id` is sent) are pinned in repo A's StoreMarketApiContractTest.
      //
      // 122 -> 123 on 2026-12-18 [INV-009(a), the stock-levels READ door]:
      //   inventoryUrl   /inventory   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/inventory` in the SAME change (server-api-routes.json 245 -> 246), so both
      // manifests move together here. The web panel has shown the stock-levels screen since INV-002;
      // a merchant holding only this app could read a reserved-stock ledger (stock-holds) but not the
      // whole catalogue of recorded/held/available figures a reorder decision needs. So repo A's
      // flutter-endpoints.json moves (123 -> 124) alongside the server manifest -- the pair of counts
      // says this was a brand-new door, not a client catching up to an existing one.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `per_page`, `page`
      // and `lang` all ride the query, built inline in the repository, so `expectedFragments` does not
      // move. The envelope -- `products` rows each carrying a `product` line and its `variants`, the
      // sixteen line keys, the `warehouses_installed`/`ledger_installed` flags, the page window, the
      // `max_price` constant and the never-401 refusal -- plus the INV-009 clamp (a negative recorded
      // reads as zero available) and the no-steering guarantee (no store id is sent) are pinned in
      // repo A's InventoryApiContractTest. It REUSES StockHoldLine, not a second line parser.
      //
      // 123 -> 124 on 2026-12-18 [SHIP-ZONES(a), the shipping-zones READ door]:
      //   shippingZonesUrl   /shipping-zones   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/shipping-zones` in the SAME change (server-api-routes.json 246 -> 247), so
      // both manifests move together. The web panel has shown the shipping-zones screen since the
      // platform shipped; a merchant holding only this app could not see which regions their store
      // ships to or which methods each region offers.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `per_page`, `page`
      // and `lang` all ride the query, built inline in the repository, so `expectedFragments` does not
      // move. The envelope -- `zones` each carrying `zone_name`, the region (country/state names) and
      // the `method_names` list + `method_count`, plus the page window and the `max_price` constant --
      // and the NO-MONEY guarantee (a zone is a name, a region and a list of method names; no
      // `shipping_methods.cost` is ever read, asserted by the absence of any `cost` key in the body)
      // are pinned in repo A's ShippingZoneApiContractTest.
      //
      // 124 -> 125 on 2026-12-18 [MKT-005(a), the first-party loyalty-programme READ door]:
      //   loyaltyProgrammeUrl   /loyalty-programme   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/loyalty-programme` in the SAME change (server-api-routes.json 247 -> 248), so
      // both manifests move together. This is the FIRST-PARTY programme, distinct from the vendored
      // reward-point settings the legacy `loyaltySettingUrl` targets; the web panel has shown it since
      // MKT-005, and a merchant holding only this app could not read their own loyalty rules or how the
      // programme was performing.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR. `lang` is the only
      // input and rides the query, so `expectedFragments` does not move. The envelope -- a `programme`
      // block (the merchant's rules), a `summary` block (members/earned/redeemed/reversed/outstanding/
      // redemptions), the `substrate_available`/`vendored_installed` flags and an `availability` word,
      // plus the `max_price` constant and the never-401 refusal -- and the NO-TENANT-OWNER-PASS gate
      // and the two money figures travelling as strings are pinned in repo A's
      // LoyaltyProgrammeApiContractTest.
      //
      // 125 -> 126 on 2026-12-18 [INV-003, the product stock-movement history READ door]:
      //   inventoryHistoryUrl   /inventory-history   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/inventory-history` in the SAME change (server-api-routes.json 248 -> 249), so
      // both manifests move together. The time-ordered answer to "why is this 7 and not 9" -- what
      // orders took and gave back interleaved with what a person or an import set -- reached from a
      // stock-levels product card; the web panel has shown it since INV-003 and a merchant holding
      // only this app could not read a product's history at all.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- the product id
      // rides the query (`?product=`), like the stock-holds door's own `?product=`, not the path.
      // `lang` and `limit` ride the query too, so `expectedFragments` does not move. The envelope --
      // a `product` header, a `variants` list, a `records_available` three-state flag, a `history`
      // list whose rows keep movements and corrections distinguishable, with NO balance/total and NO
      // money, plus the `max_price` constant and the never-401 refusal (not_found / foreign_product /
      // no_store / not_authorised) -- is pinned in repo A's Inv003StockHistoryApiContractTest.
      //
      // 126 -> 127 on 2026-12-18 [ORD-009, the "needs follow-up" centre READ door]:
      //   orderFollowUpUrl   /order-follow-up   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/order-follow-up` in the SAME change (server-api-routes.json 249 -> 250), so
      // both manifests move together. Every order waiting on the merchant grouped by the REASON each
      // one is, onto the SAME `OrderFollowUp::reasonsFor` authority the web screen renders; reached
      // from an orders app-bar action, and a merchant holding only this app could not see which
      // orders needed a human or what to do about each.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- `lang`, `page`
      // and `per_page` all ride the query, so `expectedFragments` does not move. The envelope -- an
      // `orders` list whose rows each carry `reference`/`order_date`/`status`/`state`/
      // `fulfilment_stage` and a `reasons` list of {key,label,guidance} server-composed and
      // translated, plus `counts`/`reasons`/the page window/the `max_price` constant and the
      // never-401 refusal (no_store / not_authorised) -- and the NO-MONEY guarantee and the
      // STORE-SCOPED permission gate are pinned in repo A's Ord009FollowUpApiContractTest.
      //
      // 127 -> 128 on 2026-12-18 [RET-02, the return-window READ door]:
      //   returnPolicyUrl   /return-policy   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/return-policy` in the SAME change (server-api-routes.json 250 -> 251), so both
      // manifests move together. The web Refund-tab panel (Owner Decision 10) WRITES the window; this
      // door only READS it, onto the SAME `ReturnWindowPolicy` authority the storefront refund gate
      // uses, so the app shows exactly what a shopper's return is measured against; reached from the
      // returns worklist's app bar.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- only `lang` rides
      // the query and `expectedFragments` does not move. The envelope -- `window_days` (with the
      // authorised fallback already applied), `default_window_days`, `max_window_days`, `basis`,
      // `terms_version`, a `protected_reasons` list of the exact stored carve-out strings, plus the
      // echoed `store_id`/`locale`, the `max_price` constant and the never-401 refusal (no_store /
      // not_authorised) -- and the NO-MONEY guarantee and the STORE-UNAWARE permission gate (faithful
      // parity with the web twin's own gate) are pinned in repo A's Ret02ReturnPolicyApiContractTest.
      //
      // 128 -> 129 on 2026-12-18 [CHAN-001, the sales-channels READ door]:
      //   salesChannelsUrl   /sales-channels   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/sales-channels` in the SAME change (server-api-routes.json 251 -> 252), so both
      // manifests move together. The web `MerchantChannelController::index` screen WRITES channels
      // (register, the switches, the rules, the imports) behind `OperatorCatalogueWrite`; this door
      // only READS them, onto the SAME channel services through `MerchantChannelAccess`, so the app
      // shows exactly what the web panel shows; reached from the Settings hub on `Manage Products`.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- only `lang` rides
      // the query and `expectedFragments` does not move. The envelope -- a `channels` list whose rows
      // each carry id/code/name/is_enabled/is_ready/catalogue_authority/default_publication/rule_count
      // and a `sync` tally {synced,failed,refused}, an `imports` list projected to
      // channel_code/channel_store_id/external_order_id/first_seen_at/last_seen_at, the server's
      // `authorities`/`publication_states`/`sync_states` vocabularies, `available`/`sync_available`,
      // plus the echoed `store_id`/`locale`, the `max_price` constant and the never-401 refusal
      // (no_store / not_authorised) -- and the NO-MONEY guarantee and the STORE-UNAWARE permission gate
      // (faithful parity with the web twin's own `MerchantChannelAccess` gate) are pinned in repo A's
      // Chan001SalesChannelApiContractTest.
      //
      // 129 -> 130 on 2026-12-18 [ANA-SUMMARY, the merchant-analytics READ door]:
      //   merchantAnalyticsUrl   /merchant-analytics   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/merchant-analytics` in the SAME change (server-api-routes.json 252 -> 253), so
      // both manifests move together. A new DOOR, the Flutter READ twin of the web `/analytics`
      // dashboard (`MerchantAnalyticsController::index`), onto the SAME
      // `MerchantAnalyticsFigures::forStore` reader; a merchant holding only repo B could not see the
      // store's headline figures away from a browser.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- `lang` and the
      // opt-in `ss_period` both ride the query, so `expectedFragments` does not move. The envelope --
      // five operational KPIs (orders/visits/conversion/customers/retention), each a
      // {value, caveats(machine keys), authoritative} triple, plus the period window and the echoed
      // `store_id`/`locale` -- is pinned by repo A's AnaSummaryMerchantAnalyticsApiContractTest. NO
      // money travels (the payments/profit tiles stay on the web dashboard; `max_price` constant
      // pinned to 0 on the raw body), and the permission gate is STORE-UNAWARE (`ReportAccess::permits`
      // on `Manage Reports`, faithful parity with the web `ReportPermission` middleware).
      //
      // 130 -> 131 on 2026-12-18 [TAX-RATES, the tax-rates READ door]:
      //   taxRatesUrl   /tax-rates   GET
      //
      // A NEW SURFACE, not just a new caller: repo A declared the server route
      // `GET api/admin/tax-rates` in the SAME change (server-api-routes.json 253 -> 254), so both
      // manifests move together. A new DOOR, the Flutter READ twin of the web `TaxController::index`
      // (the classes) + `::show` (one class's rate methods) rendered in one list, onto the SAME
      // store-scoped `taxes`/`tax_methods` tables; the admin API exposed only the bare class names
      // (`taxlist`) and never the rates, so a merchant holding only repo B saw a "VAT" class existed
      // but not what percentage it charges or where it applies.
      //
      // NOT PARAMETERISED, so the count of parameterised constants stays at FOUR -- only `lang` rides
      // the query, so `expectedFragments` does not move. The envelope -- `tax_enabled`, a `classes`
      // list each carrying its `methods` (rate, priority, shipping flag, country/state/city
      // jurisdiction), the page window and `store_id`/`locale` -- is pinned by repo A's
      // TaxRateApiContractTest. NO money travels (a tax rate is a percentage, a policy parameter, not
      // a currency amount; `max_price` constant pinned to 0 plus a money-key regex over the body),
      // and the permission gate is `Manage Tax`, the web `TaxController::index`'s own (faithful
      // parity, operator-first, tenant-owner limb, store from the principal).
      //
      // 131 -> 134 on 2026-12-18 [TAX-RATES, the tax-method WRITE doors]:
      //   addTaxMethodUrl      /addtaxmethod      POST
      //   updateTaxMethodUrl   /updatetaxmethod   POST
      //   deleteTaxMethodUrl   /deletetaxmethod   DELETE
      //
      // The WRITE half of the same surface: the read door above surfaced the classes and their rates;
      // these three let the merchant create, edit and delete a RATE (a tax method) in the app. The tax
      // CLASSES themselves are still managed on the web. Repo A declared all three server routes in the
      // SAME change (server-api-routes.json 254 -> 257) onto `DashboardController::AddTaxMethod` /
      // `UpdateTaxMethod` / `DeleteTaxMethod`, which re-check ownership (`resolveOwnedStore`), the F263
      // `tax_id`-through-store rule and the AUD-4 jurisdiction rule; the client invents none of that.
      //
      // expectedFragments 19 -> 20: `taxMethodIdUrl` (`&tax_method_id=`) is the one new fragment, the
      // DELETE's row selector, built inline in the repository beside the existing `storeIdUrl`. NO
      // money travels on any of the three (a rate is a percentage; the POST bodies carry name, rate,
      // priority, a shipping flag and the round-tripped jurisdiction ids, never a currency amount).
      //
      // 134 -> 135 on 2026-12-18 [INV-001 PLACE CRUD, the warehouse-place write doors]:
      //   warehousePlaceUrl   /warehouses/{warehouse}   POST (rename), DELETE (remove)
      //
      // ONE new endpoint field for TWO verbs on one path, plus the CREATE which reuses the existing
      // `warehousesUrl` (POST to the same path the GET list reads). The app could list warehouses and
      // move stock between them, but not add, rename or remove the PLACES themselves -- the remaining
      // write parity with the web `warehouses` resource. Repo A declared the route in the SAME change
      // (server-api-routes.json 257 -> 258: the one new path is `warehouses/{warehouse}`; `warehouses`
      // already existed for the GET and now also carries the create POST) onto
      // `Api\WarehouseApiController::storePlace`/`updatePlace`/`destroyPlace`, which share the read
      // door's resolver and the web twin's own `WarehouseController::permits()` gate and field rules;
      // the client invents none of it. RENAME is a POST and not a PUT, the `api/admin` write
      // convention. `expectedFragments` does NOT move: the store id rides the existing `storeIdUrl`
      // and the warehouse id is a PATH placeholder, not a query fragment. NO money travels (a place
      // answers WHERE it is; the success envelope is the warehouse LIST shape, `max_price` constant 0).
      //
      // 135 -> 136 on 2026-12-18 [PRICE-002 WRITE, the price-list write doors]:
      //   priceListRowUrl   /price-lists/{priceList}   POST (re-price), DELETE (remove)
      //
      // ONE new endpoint field for TWO verbs on one path, plus the CREATE which reuses the existing
      // `priceListsUrl` (POST to the same path the GET list reads) -- the same shape as the warehouse
      // place doors above. The app could read the store's price lists but not create, re-price or
      // remove one. Repo A declared the routes in the SAME change (server-api-routes.json 258 -> 259:
      // the one new path is `price-lists/{priceList}`; `price-lists` already existed for the GET and
      // now also carries the create POST) onto `Api\PriceListApiController::store`/`update`/`destroy`,
      // which reuse the web twin's own store-scoped `PriceListDirectory::create/update/delete` and its
      // product/segment/market ownership checks; the client invents no pricing rule. RENAME is a POST
      // not a PUT, the `api/admin` write convention. `expectedFragments` does NOT move: the store id is
      // resolved server-side (none sent) and the row id is a PATH placeholder, not a query fragment. A
      // `unit_price` travels (a merchant re-prices by typing one) but the server rounds it to 2 dp and
      // its `where('store_id')` is the whole tenancy control; customer-segment targeting stays on the
      // web (no segment catalogue on the admin API), so a row created in-app is every-customer.
      //
      // 136 -> 138 on 2026-12-18 [INV-006 WRITE, the backorder-policy write doors]:
      //   backorderPolicyDefaultUrl   /backorder-policy/default                      POST
      //   backorderPolicyPromiseUrl   /backorder-policy/products/{product}/promise   POST
      //
      // TWO new endpoint fields for the two write doors beside the existing `backorderPolicyUrl` read.
      // The app could read the store's backorder policy but not set the store default or promise a
      // product's restock date. Repo A declared both routes in the SAME change
      // (server-api-routes.json 259 -> 261: two new paths, `backorder-policy/default` and
      // `backorder-policy/products/{product}/promise`) onto
      // `Api\BackorderPolicyApiController::storeDefault`/`promise`, which reuse the web twin's own
      // `Edit Products`-gated `BackorderPromises::rememberDefault`/`rememberPromise` and its store +
      // product-ownership checks; the client invents no rule. The promise id is a PATH placeholder
      // resolved by `.replaceFirst`, the `membership_tier_repository` idiom, so no path text is
      // contributed at the call site. `expectedFragments` does NOT move: the store is resolved
      // server-side (none sent) and the product id is a PATH placeholder, not a query fragment. NO
      // money travels (a backorder is a permission and a date, not a figure).
      // ORD-005 (2026-12-18): +1 endpoint, `editOrderNoteUrl`
      // (`/orders/notes/update`, server-api-routes.json 261 -> 262) onto
      // `Api\DashboardController::UpdateOrderNote`, the EDIT twin of the existing
      // create/delete note doors. The server reproduces OrderNotePolicy::update()
      // (author-only, both Create+Delete Order Note, text-only), inventing no
      // rule. `expectedFragments` does NOT move: the store is resolved
      // server-side and the note id travels in the body like its delete sibling,
      // not as a query fragment. NO money travels (a note is free text).
      //
      // 139 -> 141 endpoints and 20 -> 21 fragments on 2026-12-18 [TAX-RATES region picker]:
      //   getCountriesUrl   /countries            GET
      //   getCitiesUrl      /getCitiesByState     GET
      //   countryQueryUrl   ?country_id=
      //
      // The tax-rate form's jurisdiction picker (country -> state -> city). All THREE geo doors
      // already exist and are declared in repo A's `Route::prefix('admin')` group with `custom.auth`
      // (`getCountries`, `getStatesByCountry`, `getCitiesByState`); `getStatesUrl` was ALREADY
      // contracted (its only caller before this was `customer_repository.dart`), so only the two new
      // read doors and the shared `?country_id=` fragment move the count. `countryQueryUrl` is the
      // `?` first-parameter form because every one of these doors takes `country_id` as its sole
      // query parameter (the cities door filters by country, not state, despite its name). NO money
      // travels on any of them — a jurisdiction is a policy parameter, and the chosen ids ride the
      // EXISTING `AddTaxMethod`/`UpdateTaxMethod` writes, where the server enforces the AUD-4 cascade
      // and the F263 store ownership. Repo A's manifest is regenerated from this file in the same
      // change (its generator reads these maps), so the server-side jaw moves with the client half.
      //
      // 141 -> 142 endpoints on 2026-12-18 [MKT-004 segment create+delete]:
      //   customerSegmentUrl   /customer-segments/{segment}   (DELETE)
      //
      // The segment lifecycle's create and delete, so a merchant can make a membership segment and
      // remove one from the phone. CREATE reuses the EXISTING `customerSegmentsUrl` path (POST to the
      // list URI, the web UPSERT — same shape as the warehouse create against `warehousesUrl`), so it
      // adds NO constant; only the DELETE's selector is new. `customerSegmentUrl` carries the server's
      // `{segment}` placeholder VERBATIM so `ContractChecker::resolve()` matches the registered
      // `customer-segments/{id}` URI and a rename reddens the cross-repo check; the id is substituted
      // with `.replaceFirst` in `membership_tier_repository`, so no path text is contributed at the
      // call site. `expectedFragments` does NOT move: `store_id`/`lang` ride the query on both doors
      // and the id is a PATH placeholder, not a fragment. Repo A declared both routes in the SAME
      // change (server-api-routes.json 262 -> 263: the one new `customer-segments/{id}` path; the POST
      // shares the existing `customer-segments` path) onto
      // `CustomerSegmentTierApiController::store`/`destroy`, faithful ports of the web
      // `CustomerSegmentController` gated on `Manage Customer`. NO money travels (a segment is a name,
      // a kind and a tier label).
      //
      // 142 -> 143 endpoints on 2026-12-18 [MKT-005(a) referral programme]:
      //   referralProgrammeUrl   /referral-programme   GET
      //
      // The first-party referral programme, the sibling of `loyaltyProgrammeUrl`. The admin-API twin
      // of the web referral screen, reusing `ReferralProgramme::summaryFor`. Repo A declared the
      // server route in the SAME change (server-api-routes.json 263 -> 264). `expectedFragments` does
      // NOT move: the store comes from the principal (none sent) and `lang` is an existing fragment.
      // SUMMARY ONLY (no reward ledger row); the two money figures (payout threshold, total granted)
      // travel as STRINGS. READ ONLY — the rule lives in the vendored `affiliate_settings`.
      //
      // 143 -> 145 endpoints on 2026-12-18 [MKT-004 static-segment member management]:
      //   customerSegmentMembersUrl   /customer-segments/{segment}/members              GET + POST
      //   customerSegmentMemberUrl    /customer-segments/{segment}/members/{customer}   DELETE
      //
      // Curating a static segment's membership from the phone. The LIST (GET) and ADD (POST) share
      // `customerSegmentMembersUrl`, the server keying them by method; the REMOVE selector is the
      // second constant. Both carry the server's `{segment}`/`{customer}` placeholders VERBATIM
      // (substituted with `.replaceFirst` in `segment_member_repository`), so `ContractChecker` matches
      // the registered URIs and no path text is contributed at the call site. `expectedFragments` does
      // NOT move: the add's customer id rides the POST BODY, the remove's is a PATH segment, and
      // `store_id`/`lang` ride the query. Repo A declared all three routes in the SAME change
      // (server-api-routes.json 264 -> 266) onto `CustomerSegmentTierApiController::members`/
      // `addMember`/`removeMember`, faithful ports of the web controller gated on `Manage Customer`.
      // NO money and NO e-mail travel (the members list is id + name only).
      //
      // 145 -> 146 endpoints on 2026-12-19 [MKT-camp marketing campaigns list]:
      //   marketingCampaignsUrl   /marketing-campaigns   GET
      //
      // The third marketing read surface (after loyalty and referral). The admin-API twin of the web
      // campaigns screen, reusing `Campaigns::page`. Repo A declared the server route in the SAME
      // change (server-api-routes.json 266 -> 267). `expectedFragments` does NOT move: the store
      // comes from the principal (none sent) and `lang` is an existing fragment. READ ONLY — sending
      // stays on the web (consent-gated) — so NO message body travels, and NO money (send counts are
      // integers). `status` travels as a machine key + an English label so the app owns its label.
      //
      // 146 -> 147 endpoints on 2026-12-19 [ANA-003 custom report definitions]:
      //   analyticsCustomReportsUrl   /analytics-custom-reports   GET + POST + DELETE
      //
      // ONE endpoint constant, THREE verbs on the one path (list / save-or-replace / delete) — so the
      // endpoint count moves by one, not three. The admin-API twin of the web `analytics/reports`
      // journey, reusing `CustomReportDefinition`/`CustomReportDefinitions`. Repo A declared the three
      // server routes in the SAME change (server-api-routes.json 266 -> 269; they collapse to one
      // admin path plus its storefront mirror). `expectedFragments` does NOT move: the store comes
      // from the principal (none sent), and `lang` and the DELETE's `name` both ride the query as
      // existing/non-parameterised fragments. A definition is METADATA — one grouping, one-to-five
      // measures, an optional order-state filter and a name — so NO figure is computed and NO money or
      // PII travels; the figures a definition produces stay on the web dashboard.
      //
      // 147 -> 148 endpoints on 2026-12-19 [ANA-003 run door]:
      //   analyticsCustomReportRunUrl   /analytics-custom-report-run   GET
      //
      // The COMPLETION of the ANA-003 journey: run a saved definition and get its result table.
      // Repo A declared the server route in the SAME change (server-api-routes.json 269 -> 270). THE
      // ONE door of this family that carries money — a report result with its figures removed
      // explains nothing — and it carries it as a SERVER-COMPOSED STRING, never a float; counts as
      // integers. `expectedFragments` does NOT move: the store comes from the principal, and `lang`,
      // `report` and the opt-in `ss_period` all ride the query as existing/non-parameterised fragments.
      //
      // 148 -> 149 endpoints on 2026-12-19 [STAFF-001 store-staff roster]:
      //   storeStaffUrl   /store-staff   GET
      //
      // The merchant's own team roster, READ ONLY (inviting/editing stay on the web). Repo A
      // declared the server route in the SAME change (server-api-routes.json 270 -> 271).
      // `expectedFragments` does NOT move: the store comes from the principal, `lang` is existing.
      // NO contact PII travels — name, role names, type and two status flags, never email or phone.
      //
      // 149 -> 150 endpoints on 2026-12-19 [ROLE-001 store-roles roster]:
      //   storeRolesUrl   /store-roles   GET
      //
      // The companion to store-staff — the tenant's roles and the permission names each grants.
      // READ ONLY. Repo A declared the server route in the SAME change (server-api-routes.json
      // 271 -> 272). `expectedFragments` does NOT move (store from the principal, `lang` existing).
      // NO PII — role and permission names only.
      //
      // 154 -> 155 endpoints on 2026-12-21 [AB-04 v4 App Builder simulated validation preview]:
      //   appStudioValidateUrl   /app-studio/validate   GET
      //
      // A platform-side SIMULATED validation preview of the saved draft (no generator, persists
      // nothing); answers {simulated:true, ok, issues} with issue code/field/severity only. NO source,
      // NO export/download, NO money, NO PII. `expectedFragments` does NOT move (store from the
      // principal, `lang` existing).
      //
      // 155 -> 156 endpoints on 2026-12-21 [AB-04 v5 App Builder capability menu]:
      //   appStudioCapabilitiesUrl   /app-studio/capabilities   GET
      //
      // The template's optional-feature menu (operator-defined, bilingual labels) merged with the
      // merchant's saved choices; READ ONLY — choices are saved through the draft-save door. NO source,
      // NO export/download, NO money, NO PII. `expectedFragments` does NOT move.
      //
      // 156 -> 158 endpoints on 2026-12-22 [AB-04 v6 App Builder build request and history]:
      //   appStudioGenerateUrl   /app-studio/generate   POST
      //   appStudioExportsUrl    /app-studio/exports    GET
      //
      // Ask for a build and follow it. State and times only: no source, no archive path, no link, no
      // money, no PII. `expectedFragments` does NOT move.
      expect(expectedEndpoints.length, 158);
      expect(expectedFragments.length, 21);
      expect((published['endpoints'] as Map).length, 158);
      expect((published['fragments'] as Map).length, 21);
    });
  });

  // =========================================================================
  // Composition. The shape tests above check each constant alone; these
  // assemble the real strings the repositories build and parse them, because
  // a '?' and an '&' in the wrong order produce a URL that is perfectly valid
  // and carries the wrong parameters.
  // =========================================================================

  group('composed URLs parse the way the server reads them', () {
    test('a list endpoint carries store_id and page as separate parameters',
        () {
      // Verbatim the composition in tax_repository.dart:8,
      // category_repository.dart:7, shipping_repository.dart:8,
      // coupon_repository.dart:7 and order_repository.dart:30.
      final uri = Uri.parse(
        '${API.baseUrl}${API.taxListUrl}${API.storeIdUrl}7${API.andPageUrl}2',
      );

      expect(uri.scheme, 'https');
      expect(uri.path, '/api/admin/taxlist');
      expect(uri.queryParameters, {'store_id': '7', 'page': '2'});
    });

    test('an id endpoint carries store_id and the record id', () {
      // order_repository.dart:140 and :75.
      final uri = Uri.parse(
        '${API.baseUrl}${API.viewOrderUrl}${API.storeIdUrl}7'
        '${API.orderIdUrl}1234',
      );

      expect(uri.path, '/api/admin/vieworder');
      expect(uri.queryParameters, {'store_id': '7', 'order_id': '1234'});
    });

    test('the delivery-boy fragment is a path segment, not a parameter', () {
      // deliveryBoyIdUrl is '/', so the id lands in the PATH and store_id is
      // still the first query parameter. delivery_boy_repository.dart:33.
      final uri = Uri.parse(
        '${API.baseUrl}${API.updateDeliveryBoyUrl}${API.deliveryBoyIdUrl}9'
        '${API.storeIdUrl}7',
      );

      expect(uri.path, '/api/admin/deliveryboysUpdate/9');
      expect(uri.queryParameters, {'store_id': '7'});
    });

    test('the order-note delete URL is unchanged by being de-inlined', () {
      // order_repository.dart:128 built this as one literal with the path
      // baked in. The constant plus fragments must produce the SAME bytes --
      // a difference here would be a wire change, not a refactor.
      final composed =
          '${API.deleteOrderNoteUrl}${API.storeIdUrl}7&order_id=12&note_id=3';

      expect(
        composed,
        '/orders/notes/delete?store_id=7&order_id=12&note_id=3',
      );

      final uri = Uri.parse('${API.baseUrl}$composed');

      expect(uri.path, '/api/admin/orders/notes/delete');
      expect(uri.queryParameters, {
        'store_id': '7',
        'order_id': '12',
        'note_id': '3',
      });
    });

    test('and the two order-note POST paths are unchanged too', () {
      expect(API.updateOrderStatusUrl, '/orders/update-status');
      expect(API.createOrderNoteUrl, '/orders/notes/create');
    });

    test('a swapped separator really does break, so these have teeth', () {
      // With '?' used twice, Uri still parses -- it just reads the whole tail
      // as ONE parameter value, which is why this class of defect is
      // invisible without parsing. Asserted so the tests above are known to
      // be capable of failing.
      final wrong = Uri.parse(
        '${API.baseUrl}${API.taxListUrl}${API.storeIdUrl}7${API.pageUrl}2',
      );

      expect(wrong.queryParameters, {'store_id': '7?page=2'});
      expect(wrong.queryParameters.containsKey('page'), isFalse);
    });
  });
}

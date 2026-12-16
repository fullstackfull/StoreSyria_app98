import 'package:store_go_app/utils/app_log.dart';

import 'order_bundle_line.dart';
import 'order_customisation_line.dart';
import 'package:store_go_app/network/result.dart';
import 'order_shipment.dart';
import 'shopper_shipment_view.dart';

import 'cod_collection.dart';


String myPaymnetType = '';

class OrderDetailModel {
  int? status;
  String? message;
  OrderDetailData? data;

  OrderDetailModel({this.status, this.message, this.data});

  OrderDetailModel.fromJson(Map<String, dynamic> json) {
    status = json['status'];
    message = json['message'];
    data = json['data'] is Map ? OrderDetailData.fromJson(jsonMap(json['data'])) : null;
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['status'] = this.status;
    data['message'] = this.message;
    if (this.data != null) {
      data['data'] = this.data!.toJson();
    }
    return data;
  }
}

class OrderDetailData {
  int? id;
  int? isGuest;
  String? orderId;
  String? deliveryDate;
  double? orderRewardPoint;
  String? returnPrice;
  dynamic returnStatusMessage;
  String? returnDate;
  String? orderStatusText;
  int? orderStatus;
  String? orderStatusMessage;
  List<Product>? product;
  int? isReview;
  BillingInformations? billingInformations;
  BillingInformations? deliveryInformations;
  String? paymnetType;
  String? paymnet;
  String? paymentStatus;
  String? delivery;
  String? deliveryId;
  String? deliveryBoyId;
  String? deliveredCharge;
  String? currencySymbol;
  CouponInfo? couponInfo;
  List<Tax>? tax;
  String? subTotal;
  String? taxPrice;
  String? finalPrice;
  List<Note>? notes;

  /// ORD-008 -- THE FULFILMENT STAGE, A SEPARATE DIMENSION FROM [orderStatus].
  ///
  /// Four additive keys the server sends on `api/admin/vieworder` and on the stage-write endpoint.
  /// [fulfilmentStage] is the STABLE key (`not_started`, `picked`, `packed`) and is what the screen
  /// branches on; [fulfilmentStageLabel] is the server's rendered string and is kept here for
  /// completeness only -- the admin API does not run `SetLocate`, so it arrives in the APPLICATION
  /// default language rather than the merchant's, which is the same reason this screen translates
  /// `order_status` client-side instead of printing `order_status_text`.
  ///
  /// NONE OF THESE DISPLACES ANYTHING. `orderStatus` reports exactly what it always did for a
  /// picked or packed order, because the server never writes `orders` for a stage change.
  String? fulfilmentStage;
  String? fulfilmentStageLabel;
  String? fulfilmentPickedAt;
  String? fulfilmentPackedAt;

  /// `P04-FL-03` -- THE AUTHORITATIVE COD COLLECTION STATE, a third dimension beside [orderStatus]
  /// and [fulfilmentStage].
  ///
  /// Ten additive keys the server sends on `api/admin/vieworder`, owner-approved on 2026-12-05 as a
  /// public API contract change. **NONE OF THEM DISPLACES ANYTHING**: recording a cash collection
  /// writes a separate table and never `orders`, so [orderStatus] and [paymentStatus] report exactly
  /// what they always did -- the server's
  /// `CodCollectionStateContractTest::test_not_one_existing_key_of_the_detail_payload_moves`
  /// asserts the whole payload minus these ten, in both directions.
  ///
  /// NEVER NULL after [OrderDetailData.fromJson], even against a server that sends none of the
  /// keys: [CodCollectionState.fromOrderDetail] then answers
  /// [CodCollectionStates.notApplicable], which claims nothing about cash. So a caller reads
  /// [CodCollectionState.isApplicable] rather than testing this field for null.
  CodCollectionState? codCollection;
  /// `P04-RET-02` -- THE RETURN WINDOW, OWNER DECISION 10, 2026-12-05.
  ///
  /// Five additive keys on `api/admin/vieworder`, published in
  /// `test/contract/client-endpoints.json` and parsed through this model by
  /// `test/contract/response_keys_read_test.dart`, because their ABSENCE WOULD BLANK A TILE while
  /// leaving the screen looking entirely normal -- the design for an order with no recorded policy
  /// is to draw nothing at all.
  ///
  /// [returnWindowState] is the STABLE key the screen branches on, one of `ReturnWindow.states`.
  /// The other four are the figures it prints. NONE IS DERIVED HERE: the server computes the window
  /// from the terms SNAPSHOTTED onto the order at creation, against `orders.delivery_date` -- a
  /// `date` column MySQL truncates and SQLite does not -- and repo A verifies the arithmetic on a
  /// real MariaDB. A second count on a phone, against a clock the merchant can set, would be a
  /// third answer nobody verified. See `ReturnWindow`'s own header.
  ///
  /// NONE OF THESE DISPLACES ANYTHING. [returnDate] still reports exactly what it always did: it is
  /// the stamped column for a return that HAPPENED, and this is the policy that governs one that
  /// has not -- repo A's `ReturnDateIsTheStampedColumnTest` holds the distinction.
  String? returnWindowState;
  int? returnWindowDays;
  String? returnWindowClosesOn;
  int? returnWindowDaysLeft;
  bool? returnWindowOpen;
  /// `INV-008` -- THE RECORDED PARCELS AND WHAT IS STILL SHIPPABLE, A THIRD DIMENSION.
  ///
  /// Seven additive keys the server sends on `api/admin/vieworder` and on both shipment-write
  /// endpoints, read through one class so the read and the writes cannot be parsed two ways.
  ///
  /// IT IS NEVER NULL. An order whose payload carries none of the keys -- an older server, or the
  /// migrations not installed -- gets [ShipmentPosition.empty], which reports `unreadable` and a
  /// remainder of ZERO. Failing closed is deliberate: a screen that offered the whole order to ship
  /// again because it could not read the record is how units already gone out get shipped twice.
  ///
  /// NONE OF THESE DISPLACES ANYTHING. [orderStatus] reports exactly what it always did for an
  /// order with parcels against it, because the server never writes `orders` for a shipment -- and
  /// where the two disagree, [ShipmentPosition.reconciliation] says so rather than either side
  /// being quietly corrected.
  ShipmentPosition shipments = ShipmentPosition.empty();

  /// `INV-008` — WHAT THE CUSTOMER HAS BEEN TOLD ABOUT THE SAME PARCELS.
  ///
  /// Seven more additive keys, every one prefixed `customer_shipment` *because* `ViewOrder` merges
  /// [shipments]' payload OVER this array and an unprefixed key would be silently replaced by the
  /// merchant's figure. They are a DIFFERENT ANSWER and not a second copy of [shipments]: the
  /// server counts the states that commit units for the merchant and only the DEPARTED ones for the
  /// shopper, so a packed box on a bench moves one figure and not the other.
  ///
  /// NEVER NULL, and never a gate on its own numbers: [ShopperShipmentView.visible] is keyed on the
  /// parcel list, because `customer_shipment_remaining` is the order's whole quantity on an order
  /// nobody has packed.
  ShopperShipmentView customerShipments = ShopperShipmentView.empty();

  /// `P02-K8` / parity gap `G8` — WHICH PATH CREATED THIS ORDER, on the DETAIL screen.
  ///
  /// The raw `orders.order_source` value, or null. The order LIST has carried it since `G8`'s
  /// first limb closed; the detail screen could not show it because `Order::order_detail()` — the
  /// shared builder behind this response, the storefront's order detail AND the merchant web
  /// order page — does not carry the column, and widening it would put a merchant-only fact on a
  /// shopper's own order.
  ///
  /// THIS READS AN ADDITIVE KEY THE SERVER DOES NOT SEND YET, set in the handler beside `notes`,
  /// `currency_code` and ORD-008's `fulfilment_*` keys, which are that handler's own precedent for
  /// enriching the admin payload locally. Until it does, this is null and the chip is not drawn —
  /// which is the same honest absence an order older than the column gets, and exactly what the
  /// screen does today.
  ///
  /// THE NAVIGATION WORKAROUND IS STILL REFUSED. `OrderDetailScreen` is reachable from four
  /// places and only the order list holds the value, so passing it through `Get.to` would show a
  /// source for an order opened one way and none for the same order opened another. Reading it
  /// from the response has none of that: every entry point gets the same answer.
  String? orderSource;

  OrderDetailData(
      {this.id,
      this.isGuest,
      this.currencySymbol,
      this.taxPrice,
      this.orderId,
      this.deliveryDate,
      this.deliveryId,
      this.deliveryBoyId,
      this.orderRewardPoint,
      this.returnPrice,
      this.returnStatusMessage,
      this.returnDate,
      this.orderStatusText,
      this.orderStatus,
      this.orderStatusMessage,
      this.product,
      this.isReview,
      this.billingInformations,
      this.deliveryInformations,
      this.paymnetType,
      this.paymnet,
      this.paymentStatus,
      this.notes,
      this.delivery,
      this.deliveredCharge,
      this.couponInfo,
      this.tax,
      this.subTotal,
      this.fulfilmentStage,
      this.fulfilmentStageLabel,
      this.fulfilmentPickedAt,
      this.fulfilmentPackedAt,
      this.codCollection,
      this.returnWindowState,
      this.returnWindowDays,
      this.returnWindowClosesOn,
      this.returnWindowDaysLeft,
      this.returnWindowOpen,
      this.finalPrice});

  OrderDetailData.fromJson(Map<String, dynamic> json) {
    myPaymnetType = json["paymnet_type"]?.toString() ?? '';
    AppLog.d('=======myPaymnetType========$myPaymnetType');
    id = json['id'];
    isGuest = json['is_guest'];
    orderId = json['order_id'];
    deliveryDate = json['delivery_date'];
    deliveryBoyId = json['deliveryboy_id']?.toString();
    orderRewardPoint = json['order_reward_point'] != null ? double.tryParse(json['order_reward_point'].toString()) : null;
    returnPrice = json['return_price'];
    returnStatusMessage = json['return_status_message'];
    returnDate = json['return_date'];
    orderStatusText = json['order_status_text'];
    currencySymbol = json['currency_symbol'];
    orderStatus = json['order_status'];
    orderStatusMessage = json['order_status_message'];
    // `product` arrives in TWO shapes and both are supported: a JSON array,
    // and -- for a POS order -- an object keyed by product id. Three defects
    // are fixed here, each reproducible:
    //
    //  1. the shape test was `json['product'].runtimeType != List<dynamic>`,
    //     which is TRUE when `product` is absent or null, so the keyed-object
    //     branch ran on null and `.values` threw
    //     `NoSuchMethodError: The getter 'values' was called on null`,
    //     taking the whole order-detail screen down. Reproduced by
    //     `test/network/response_shape_resilience_test.dart`, row
    //     "OrderDetailModel survives every container key as empty object".
    //  2. the keyed-object branch ADDED NOTHING on its own. `Iterable.map` is
    //     lazy and its result was discarded, so the only thing that ever
    //     populated `product` for a POS order was the identical `.map` inside
    //     the `AppLog.d('-product-===------> ...')` interpolation beneath it,
    //     iterated as a side effect of `Iterable.toString()`. Deleting a
    //     debug log line would have silently emptied every POS order's
    //     product list.
    //  3. neither branch checked the element type.
    //
    // `product` is assigned a list unconditionally, as the old keyed-object
    // branch did, because `order_detail_screen.dart:808` force-unwraps
    // `detail.product!`.
    product = <Product>[];

    final Iterable<dynamic> productEntries = json['product'] is Map
        ? jsonMap(json['product']).values
        : jsonList(json['product']);

    for (final v in productEntries) {
      if (v is Map<String, dynamic>) {
        product!.add(Product.fromJson(v));
      }
    }
    isReview = json['is_review'];
    billingInformations = json['billing_informations'] is Map ? BillingInformations.fromJson(jsonMap(json['billing_informations'])) : null;
    deliveryInformations = json['delivery_informations'] is Map ? BillingInformations.fromJson(jsonMap(json['delivery_informations'])) : null;
    paymnetType = json['paymnet_type'];
    paymnet = json['paymnet'];
    paymentStatus = json['payment_status'];
    delivery = json['delivery'];
    deliveryId = json['delivery_id']?.toString();
    deliveredCharge = json['delivered_charge'];
    couponInfo = json['coupon_info'] is Map ? CouponInfo.fromJson(jsonMap(json['coupon_info'])) : null;
    if (json['tax'] != null && json['tax'] is List) {
      tax = <Tax>[];
      json['tax'].forEach((v) {
        if (v is! Map<String, dynamic>) return;
        tax!.add(Tax.fromJson(v));
      });
    }
    taxPrice = json ['tax_price'] ?? "";
    subTotal = json['sub_total'];
    finalPrice = json['final_price'];
    // ORD-008. `?.toString()` rather than a cast: `fulfilment_picked_at` is a database timestamp
    // the server passes through verbatim, so it can arrive as a string from MySQL and -- on a
    // driver that hands back a DateTime, or from a re-decoded payload -- as something else. The
    // four reads are null-safe by construction, because an order with no stage recorded has
    // `fulfilment_stage: "not_started"` and two explicit nulls.
    // `P02-K8` / `G8`. The same `?.toString()` posture as the four below: the column is a short
    // string on the server, and a client that casts is a client that throws on a payload shape it
    // did not expect.
    orderSource = json['order_source']?.toString();
    fulfilmentStage = json['fulfilment_stage']?.toString();
    fulfilmentStageLabel = json['fulfilment_stage_label']?.toString();
    fulfilmentPickedAt = json['fulfilment_picked_at']?.toString();
    fulfilmentPackedAt = json['fulfilment_packed_at']?.toString();
    // `P04-FL-03`. Built unconditionally, so the field is never null and no caller has to
    // null-check a state object whose whole purpose is to answer "what does the server say".
    codCollection = CodCollectionState.fromOrderDetail(json);

    // `P04-RET-02`. THE SAME `?.toString()` POSTURE AS THE FOUR ABOVE, and the two numbers go
    // through `int.tryParse` on the stringified value rather than a cast: `window_days` and
    // `days_left` are computed server-side and arrive as JSON numbers today, but the one thing
    // this client must never do with them is throw inside `build` -- `days_left` is the figure the
    // open-window sentence prints. `null` for an unusable value, and `ReturnWindow.sentenceFor`
    // falls back to its dateless sentence for exactly that.
    //
    // `return_window_open` is read as a BOOLEAN AND AS A STRING, because PHP's `json_encode` sends
    // `true` while a payload that has been through a form or a string cast sends `"1"`. The screen
    // does not branch on it -- `ReturnWindow.stateOf(returnWindowState)` decides everything -- so
    // this is parsed for completeness and for the published contract, not for a decision.
    returnWindowState = json['return_window_state']?.toString();
    returnWindowDays = int.tryParse(json['return_window_days']?.toString() ?? '');
    returnWindowClosesOn = json['return_window_closes_on']?.toString();
    returnWindowDaysLeft = int.tryParse(json['return_window_days_left']?.toString() ?? '');
    final dynamic rawReturnWindowOpen = json['return_window_open'];
    if (rawReturnWindowOpen is bool) {
      returnWindowOpen = rawReturnWindowOpen;
    } else if (rawReturnWindowOpen == null) {
      returnWindowOpen = null;
    } else {
      returnWindowOpen =
          <String>['1', 'true'].contains(rawReturnWindowOpen.toString().toLowerCase());
    }
    // `INV-008`. The whole map is handed over, because the seven keys are one answer and
    // `ShipmentPosition` is where their absence is turned into an honest "unreadable" rather than
    // into seven separate defaults.
    shipments = ShipmentPosition.fromJson(json);
    // `INV-008`, the shopper's basis. The same whole map, for the same reason, and a separate class
    // because the two answers must not be able to be read as one.
    customerShipments = ShopperShipmentView.fromJson(json);
    if (json['notes'] != null && json['notes'] is List) {
      notes = <Note>[];
      json['notes'].forEach((v) {
        if (v is! Map<String, dynamic>) return;
        notes!.add(Note.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['id'] = this.id;
    data['is_guest'] = this.isGuest;
    data['delivery_id'] = this.deliveryId;
    data['deliveryboy_id'] = this.deliveryBoyId;
    data['order_id'] = this.orderId;
    data['currency_symbol'] = this.currencySymbol;
    data['delivery_date'] = this.deliveryDate;
    data['order_reward_point'] = this.orderRewardPoint;
    data['return_price'] = this.returnPrice;
    data['return_status_message'] = this.returnStatusMessage;
    data['return_date'] = this.returnDate;
    data['order_status_text'] = this.orderStatusText;
    data['order_status'] = this.orderStatus;
    data['order_status_message'] = this.orderStatusMessage;
    if (this.product != null) {
      data['product'] = this.product!.map((v) => v.toJson()).toList();
    }
    data['is_review'] = this.isReview;
    if (this.billingInformations != null) {
      data['billing_informations'] = this.billingInformations!.toJson();
    }
    if (this.deliveryInformations != null) {
      data['delivery_informations'] = this.deliveryInformations!.toJson();
    }
    data['paymnet_type'] = this.paymnetType;
    data['paymnet'] = this.paymnet;
    data['payment_status'] = this.paymentStatus;
    data['delivery'] = this.delivery;
    data['delivered_charge'] = this.deliveredCharge;
    if (this.couponInfo != null) {
      data['coupon_info'] = this.couponInfo!.toJson();
    }
    if (this.tax != null) {
      data['tax'] = this.tax!.map((v) => v.toJson()).toList();
    }
    data['sub_total'] = this.subTotal;
    data['tax_price'] = this.taxPrice;
    data['final_price'] = this.finalPrice;
    // WITHOUT `this.`, UNLIKE EVERY LINE ABOVE, AND THAT IS NOT AN INCONSISTENCY TO TIDY UP.
    // `unnecessary_this` fires on all 75 of them, and CI ratchets the informational-issue count at
    // a ceiling that may fall and never rise -- so writing these four in the surrounding style
    // would have pushed the build from 248 to 252 and failed it. Measured, both ways.
    data['order_source'] = orderSource;
    data['fulfilment_stage'] = fulfilmentStage;
    data['fulfilment_stage_label'] = fulfilmentStageLabel;
    data['fulfilment_picked_at'] = fulfilmentPickedAt;
    data['fulfilment_packed_at'] = fulfilmentPackedAt;
    // `P04-FL-03`. Spread rather than nested, so the round trip through `toJson` reproduces the
    // server's own flat payload -- which is what `response_shape_resilience_test.dart` compares.
    // Without `this.` for the reason the four lines above give.
    if (codCollection != null) {
      data.addAll(codCollection!.toJson());
    }
    data['return_window_state'] = returnWindowState;
    data['return_window_days'] = returnWindowDays;
    data['return_window_closes_on'] = returnWindowClosesOn;
    data['return_window_days_left'] = returnWindowDaysLeft;
    data['return_window_open'] = returnWindowOpen;
    if (this.notes != null) {
      data['notes'] = this.notes!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Product {
  String? productId;
  String? image;
  String? name;
  String? orignalPrice;
  String? totalOrignalPrice;
  String? perProductDiscountPrice;
  String? discountPrice;
  String? finalPrice;
  String? qty;
  String? variantId;
  String? variantName;
  bool? productReturn;

  /// `J62` / `PRD-005`. The stored bundle document, VERBATIM and unparsed.
  ///
  /// `dynamic` deliberately: the key is an ARRAY on an order line and a JSON STRING on a `carts`
  /// row, because `product_json` is encoded and decoded as a whole, and `OrderBundleLine` reads
  /// both. Parsing here would force one of the two shapes on the other.
  ///
  /// CONDITIONAL ON THE WIRE. `Order::order_detail()` sets it only when the line has one, so it is
  /// null on every order written before the feature and on every POS line.
  dynamic bundle;

  /// `PRD-003` / `PRD-004` / `PRICE-003`. What the shopper asked the store to MAKE, and what each
  /// choice cost — VERBATIM and unparsed.
  ///
  /// `dynamic` for the same reason as [bundle]: the key is a LIST on an order line and can survive
  /// a `product_json` round trip as a JSON STRING, and `OrderCustomisationLine` reads both.
  ///
  /// CONDITIONAL ON THE WIRE. `Order::order_detail()` carries it only when the line has one, so it
  /// is null on every order written before the feature and on every POS line. The per-entry
  /// `surcharge` is likewise absent on every line answered before `PRICE-003`, which is what makes
  /// a priced customisation an addition rather than a change to this payload.
  dynamic customisation;

  Product({this.productId, this.image, this.name, this.orignalPrice, this.totalOrignalPrice, this.perProductDiscountPrice, this.discountPrice, this.finalPrice, this.qty, this.variantId, this.variantName, this.productReturn});

  Product.fromJson(Map<String, dynamic> json) {
    AppLog.d('=======myPaymnetType========$myPaymnetType');
    productId = json['product_id'].toString();
    image = json['image'];
    name = json['name'];
    orignalPrice = json['orignal_price'].toString();
    totalOrignalPrice = json['total_orignal_price'];
    perProductDiscountPrice = json['per_product_discount_price'];
    discountPrice = json['discount_price'];
    finalPrice = json['final_price'];
    qty = myPaymnetType == "POS" ? json["quantity"].toString() : json['qty'].toString();
    variantId = json['variant_id'].toString();
    variantName = json['variant_name'];
    bundle = json[OrderBundleLine.key];
    customisation = json[OrderCustomisationLine.key];
    final returnValue = json['return'];

    if (returnValue == true || returnValue == 1 || returnValue == '1') {
      productReturn = true;
    } else {
      productReturn = false;
    }  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['product_id'] = this.productId;
    data['image'] = this.image;
    data['name'] = this.name;
    data['orignal_price'] = this.orignalPrice;
    data['total_orignal_price'] = this.totalOrignalPrice;
    data['per_product_discount_price'] = this.perProductDiscountPrice;
    data['discount_price'] = this.discountPrice;
    data['final_price'] = this.finalPrice;
    data['qty'] = this.qty;
    data['variant_id'] = this.variantId;
    data['variant_name'] = this.variantName;
    data['return'] = this.productReturn;
    // Written back only when there is one, so a round-trip of a pre-feature line adds no key —
    // the same rule the server applies when it preserves this key through `order_detail()`.
    if (bundle != null) data[OrderBundleLine.key] = bundle;
    // Same rule: written back only when there is one, so a round-trip of a pre-feature line adds
    // no key. An unconditional write would put `customisation: null` on every line of every order.
    if (customisation != null) {
      data[OrderCustomisationLine.key] = customisation;
    }
    return data;
  }
}

class BillingInformations {
  String? name;
  String? address;
  String? state;
  String? country;
  String? city;
  String? postCode;
  String? email;
  String? phone;

  BillingInformations({this.name, this.address, this.state, this.country, this.city, this.postCode, this.email, this.phone});

  BillingInformations.fromJson(Map<String, dynamic> json) {
    name = json['name'];
    address = json['address'];
    state = json['state'];
    country = json['country'];
    city = json['city'];
    postCode = json['post_code'];
    email = json['email'];
    phone = json['phone'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['name'] = this.name;
    data['address'] = this.address;
    data['state'] = this.state;
    data['country'] = this.country;
    data['city'] = this.city;
    data['post_code'] = this.postCode;
    data['email'] = this.email;
    data['phone'] = this.phone;
    return data;
  }
}

class CouponInfo {
  bool? status;
  String? message;
  String? code;
  String? discountString;
  String? price;
  String? discountString2;
  String? discountAmount;
  String? discount;

  CouponInfo({this.status, this.message, this.code, this.discountString, this.price, this.discountString2, this.discountAmount, this.discount});

  CouponInfo.fromJson(Map<String, dynamic> json) {
    status = json['status'];
    message = json['message'];
    code = json['code'];
    discountString = json['discount_string'];
    price = json['price'];
    discountString2 = json['discount_string2'];
    discountAmount = json['discount_amount'];
    discount = json['discount'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['status'] = this.status;
    data['message'] = this.message;
    data['code'] = this.code;
    data['discount_string'] = this.discountString;
    data['price'] = this.price;
    data['discount_string2'] = this.discountString2;
    data['discount_amount'] = this.discountAmount;
    data['discount'] = this.discount;
    return data;
  }
}

class Tax {
  String? taxString;
  String? amountstring;

  Tax({this.taxString, this.amountstring});

  Tax.fromJson(Map<String, dynamic> json) {
    taxString = json['tax_string'];
    amountstring = json['amountstring'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['tax_string'] = this.taxString;
    data['amountstring'] = this.amountstring;
    return data;
  }
}

// ... (الكود السابق يبقى كما هو)

class Note {
  int? id;
  int? orderId;
  int? customerId;
  String? note;
  String? noteType;
  String? status;
  String? createdAt;
  String? updatedAt;

  /// `P02-K8` / parity gap `G9` — WHO WROTE THIS NOTE, resolved by the server.
  ///
  /// The merchant web order page names the author of every note; this app named none. The fact is
  /// captured — `order_notes.created_by` is written by both human writers, the web form and this
  /// app's own `AddOrderNote` — but it reaches no response, so the app shows a wall of
  /// unattributed notes on an order several people may have touched.
  ///
  /// IT CANNOT BE COMPUTED HERE, which is why this is a key and not a lookup. The web resolves it
  /// through `OrderNote::authorNameFor(?User $viewer)`: a name only when `created_by` is set, the
  /// user still exists, AND the author is inside the viewer's tenant or the viewer is the platform
  /// operator. This app holds no user table and no tenant map, and the one guess available — the
  /// name of whoever is reading the screen — is the exact defect the web removed and now guards
  /// against.
  ///
  /// NULL IS AN ABSENCE AND MUST BE DRAWN AS ONE. Four kinds of note legitimately carry no author:
  /// notes older than the column, system notes, the generated "Order created" notes, and notes
  /// whose author the server declines to name. The card draws no line at all for those rather than
  /// inventing a word, which is what the web partial does behind `@if ($ssNoteAuthor !== null)`.
  String? authorName;

  Note({
    this.id,
    this.orderId,
    this.customerId,
    this.note,
    this.noteType,
    this.status,
    this.createdAt,
    this.updatedAt,
    this.authorName,
  });

  Note.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    orderId = json['order_id'];
    customerId = json['customer_id'];
    note = json['note'];
    noteType = json['note_type'];
    status = json['status'];
    createdAt = json['created_at'];
    updatedAt = json['updated_at'];
    // `G9`. Blank is an absence too: a server that sends `""` for a user whose name is empty must
    // not make the card draw "by " with nothing after it.
    final rawAuthor = json['author_name']?.toString().trim();
    authorName = (rawAuthor == null || rawAuthor.isEmpty) ? null : rawAuthor;
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = Map<String, dynamic>();
    data['id'] = this.id;
    data['order_id'] = this.orderId;
    data['customer_id'] = this.customerId;
    data['note'] = this.note;
    data['note_type'] = this.noteType;
    data['status'] = this.status;
    data['created_at'] = this.createdAt;
    data['updated_at'] = this.updatedAt;
    // WITHOUT `this.`, unlike the eight lines above it, for the reason `OrderDetailData`'s
    // own `toJson` records: `unnecessary_this` fires on every one of them and CI ratchets
    // the informational count at a ceiling that may fall and never rise, so writing this
    // line in the surrounding style pushes the build over it. Measured, both ways.
    data['author_name'] = authorName;
    return data;
  }
}

import 'package:intl/intl.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';
import '../../core/model/cod_collection.dart';
import '../../core/model/order_shipment.dart';
import '../../core/model/order_exchange.dart';
import '../../core/model/create_order_model.dart';
import '../../network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

class OrderRepository {

  Future<dynamic> assignOrderToDelivery({
    required Map<String, dynamic> data,
  }) async {
    String endPoint = '${API.assignOrderUrl}${API.storeIdUrl}${Prefs.getStoreID()}';

    var response = await NetworkHttps.postRequest(
      endPoint,
      data,
    );

    return response;
  }

  getOrderData(
      int page,
      {int? deliveredStatus,
        DateTime? fromDate,
        DateTime? toDate,
      })  async {
    String endPoint = "${API.orderListUrl}${API.storeIdUrl}${Prefs.getStoreID()}${API.andPageUrl}$page";
    if (deliveredStatus != null) {
      endPoint += "${API.andStatusUrl}$deliveredStatus";
    }
    if (fromDate != null) {
      endPoint += "${API.andFromDateUrl}${DateFormat('yyyy-MM-dd').format(fromDate)}";
    }

    if (toDate != null) {
      endPoint += "${API.andToDateUrl}${DateFormat('yyyy-MM-dd').format(toDate)}";
    }

    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("response==========>$response");
    return response;
  }

  getTopOrdersData()  async {
    String endPoint = "${API.topOrdersUrl}${API.storeIdUrl}${Prefs.getStoreID()}";
    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("response==========>$response");
    return response;
  }

  Future<Result<Map<String, dynamic>>> createOrder({
    required CreateOrderRequest request,
  }) async {
    final String endPoint =
        "${API.createOrderUrl}${API.storeIdUrl}${Prefs.getStoreID()}";

    final body = request.toJson();

    AppLog.d("createOrder body==========>$body");

    final response = await NetworkHttps.postRequest(
      endPoint,
      body,
    );

    AppLog.d("createOrder response==========>$response");

    return response;
  }

  deleteOrderData(orderId) async {
    String endPoint = API.deleteOrderUrl + API.storeIdUrl + Prefs.getStoreID() + API.orderIdUrl + orderId;
    var response = await NetworkHttps.deleteRequest(endPoint);
    AppLog.d("response==========>$response");
    return response;
  }

  updateOrderStatus({
    required String productOrderId,
    required int deliveredStatus,
    required String paymentStatus,
    String? note,
  }) async {
    String endPoint = API.updateOrderStatusUrl;

    var body = {
      'product_order_id': productOrderId,
      'delivered_status': deliveredStatus,
      'payment_status': paymentStatus,
      'note': note ?? '',
    };

    AppLog.d("updateOrderStatus body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("updateOrderStatus response==========>$response");
    return response;
  }

  /// ORD-008 -- move one order to a picked or packed fulfilment stage.
  ///
  /// NO `store_id` IN THE BODY, and that is the endpoint's own design rather than an omission here:
  /// the server derives the store from the ORDER row after `OrderPolicy::updateStatus` has
  /// authorised the caller, because a tenant predicate built from caller-supplied input only
  /// compares the caller's own two values. Sending one would be ignored at best and misleading at
  /// worst. `order_id` is the numeric `orders.id` the detail payload carries as `id` -- not the
  /// human `product_order_id` that `updateOrderStatus` above sends.
  updateFulfilmentStage({
    required int orderId,
    required String stage,
    String? warehouseId,
  }) async {
    String endPoint = API.updateFulfilmentStageUrl;

    var body = {
      'order_id': orderId,
      'stage': stage,
      // ABSENT, EMPTY AND A NUMBER ARE THREE DIFFERENT INSTRUCTIONS to the server
      // (`OrderFulfilment::warehouseFor`): absent keeps whatever warehouse is recorded, an empty
      // string clears it, a number names one. So a null is left OUT of the body rather than sent
      // as an empty value, which would silently erase an attribution the merchant made earlier.
      if (warehouseId != null) 'warehouse_id': warehouseId,
    };

    AppLog.d("updateFulfilmentStage body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("updateFulfilmentStage response==========>$response");
    return response;
  }

  /// `P04-FL-03` / `J57` -- record the verified cash collection for one COD order.
  ///
  /// THE BODY IS [CodCollectionRequest.toJson] AND NOTHING IS ADDED TO IT HERE. The shape is
  /// provisional -- repo A's `Api\CodCollectionRecordingController` is under review and
  /// `collector_id` / `collector_type` are what the reviewer is examining -- so it is spelled in
  /// exactly one place and a contract change is one edit in that file.
  ///
  /// **NO `store_id`, DELIBERATELY**, which is the same note `updateFulfilmentStage` below carries
  /// and the authorised `ORD-008` pattern: the server derives the store from the ORDER row after
  /// `OrderPolicy::recordCashCollection` has authorised the caller, because a tenant predicate
  /// built from caller-supplied input only compares the caller's own two values. Sending one would
  /// be ignored at best and misleading at worst. `orderId` is the numeric `orders.id` the detail
  /// payload carries as `id` -- not the human `product_order_id` that `updateOrderStatus` sends.
  ///
  /// THE REFUSALS ARRIVE AT HTTP 200 and the controller reads them with `apiRefused`: the endpoint
  /// answers `{status: 0}` for an unverifiable event and `{status: 'error'}` with HTTP **403** for
  /// a policy denial -- never 401, because this app force-clears its session on any 401 and a
  /// merchant pressing a button they are not allowed to press must not be signed out.
  recordCodCollection({required CodCollectionRequest request}) async {
    String endPoint = API.recordCodCollectionUrl;

    final body = request.toJson();

    AppLog.d("recordCodCollection body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("recordCodCollection response==========>$response");
    return response;
  }

  /// `INV-008` -- RECORD ONE PARCEL against an order: which lines, and how many units of each.
  ///
  /// THE BODY IS [ShipmentRecordRequest.toJson] AND NOTHING IS ADDED TO IT HERE, so the shape is
  /// spelled in exactly one place and a contract change is one edit in that file -- the position
  /// `recordCodCollection` above takes and for the same reason.
  ///
  /// **NO `store_id`**, the authorised `ORD-008` pattern: the server derives the store from the
  /// ORDER row after `OrderPolicy::updateStatus` has authorised the caller, because a tenant
  /// predicate built from caller-supplied input only compares the caller's own two values. Sending
  /// one would be ignored at best and misleading at worst. `orderId` is the numeric `orders.id` the
  /// detail payload carries as `id` -- not the human `product_order_id` that `updateOrderStatus`
  /// sends.
  ///
  /// THE REFUSALS ARRIVE AT HTTP 200 and the controller reads them with `apiRefused`: the endpoint
  /// answers `{status: 0}` with a sentence for each of thirteen outcomes -- an over-ship, a closed
  /// order, a line that is not on the order, a duplicate reference -- and `{status: 'error'}` with
  /// HTTP **403** for a policy denial, never 401, because this app force-clears its session on any
  /// 401 and a merchant pressing a button they are not allowed to press must not be signed out.
  recordOrderShipment({required ShipmentRecordRequest request}) async {
    String endPoint = API.recordOrderShipmentUrl;

    final body = request.toJson();

    AppLog.d("recordOrderShipment body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("recordOrderShipment response==========>$response");
    return response;
  }

  /// `INV-008` -- MOVE ONE PARCEL'S STATE: dispatch it, deliver it, or cancel it.
  ///
  /// BOTH IDS ARE SENT, and the second is not redundant: the server requires the parcel to belong to
  /// THIS order and not merely to this store, because within one store a merchant could otherwise
  /// move another order's parcel and the audit trail would name the wrong order.
  ///
  /// THE STATE IS SENT AS THE SERVER'S OWN LITERAL (`ShipmentStates`), unvalidated here beyond that:
  /// the server owns the transition vocabulary and words all four refusals, naming both states
  /// ("A shipment cannot go from Draft to Delivered."), and a second copy of that rule in this app
  /// is how a screen starts refusing a move the server allows.
  updateOrderShipmentState({
    required int orderId,
    required int shipmentId,
    required String state,
  }) async {
    String endPoint = API.updateOrderShipmentStateUrl;

    var body = {
      'order_id': orderId,
      'shipment_id': shipmentId,
      'state': state,
    };

    AppLog.d("updateOrderShipmentState body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("updateOrderShipmentState response==========>$response");
    return response;
  }

  /// `RET-003` — THE EXCHANGES ALREADY RECORDED against one delivered order, plus whether the
  /// feature is installed (`available`) and whether a record form should be offered (`may_write`).
  ///
  /// **NO `store_id`**, the exchange door's pattern: the server keys the list on the AUTHORISED
  /// order's own store, never the request's, after `OrderPolicy::updateStatus` has authorised the
  /// caller. `orderId` is the numeric `orders.id` the detail payload carries as `id`. [lang] is the
  /// DEVICE language so any refusal sentence returns in the merchant's -- the admin API does not run
  /// `SetLocate`. The query is built from `API.` fragments only, so no path text is invented here.
  getOrderExchanges({required int orderId, required String lang}) async {
    String endPoint =
        "${API.orderExchangesUrl}${API.langUrl}$lang${API.orderIdUrl}$orderId";

    AppLog.d("getOrderExchanges endPoint==========>$endPoint");

    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("getOrderExchanges response==========>$response");
    return response;
  }

  /// `RET-003` / `RET-004` — RECORD ONE EXCHANGE against a delivered order.
  ///
  /// THE BODY IS [ExchangeRecordRequest.toJson] AND NOTHING IS ADDED HERE, so the shape is spelled in
  /// exactly one place -- the position `recordOrderShipment` and `recordCodCollection` take. **NO
  /// `store_id`**: the server derives the store from the ORDER row after `OrderPolicy::updateStatus`
  /// authorises the caller, and the `OrderExchange` engine owns the refund entitlement, the quoted
  /// money and every refusal.
  ///
  /// THE REFUSALS ARRIVE AT HTTP 200 with `{status: 0}` and a `data.outcome` discriminator, read with
  /// `apiRefused`; never a 401, because this app force-clears its session on one.
  recordOrderExchange({required ExchangeRecordRequest request}) async {
    String endPoint = API.recordOrderExchangeUrl;

    final body = request.toJson();

    AppLog.d("recordOrderExchange body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("recordOrderExchange response==========>$response");
    return response;
  }

  /// `RET-002` — READ THE RETURN-INSPECTION WORKLIST for the merchant's store.
  ///
  /// **NO `store_id`**, the exchange door's pattern: the server resolves the store from the
  /// PRINCIPAL (`AdminApiStore::forPrincipal`), never from the request. [lang] is the DEVICE language
  /// so any refusal sentence returns in the merchant's — the admin API does not run `SetLocate`.
  /// [returnState] narrows to one state (1 requested, 2 approved) and is omitted for the whole
  /// worklist; [page]/[perPage] page it. The query is `API.orderReturnsUrl` plus inline `?`/`&`
  /// fragments, so no path text is invented here. READ ONLY.
  getOrderReturns({
    required String lang,
    int? returnState,
    int page = 1,
    int perPage = 25,
  }) async {
    String endPoint = "${API.orderReturnsUrl}${API.langUrl}$lang";
    if (returnState != null) {
      endPoint += "&return_state=$returnState";
    }
    endPoint += "&page=$page&per_page=$perPage";

    AppLog.d("getOrderReturns endPoint==========>$endPoint");

    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("getOrderReturns response==========>$response");
    return response;
  }

  /// `RET-002` — RECORD ONE returned line's inspection verdict.
  ///
  /// **NO `store_id`**, the exchange/return pattern: the server resolves the store from the order and
  /// `OrderPolicy::updateStatus` is the gate. The body carries only the order, the line and the
  /// verdict; [lang] rides the query so a refusal (or the success sentence) returns in the merchant's
  /// language. [variantId] is 0 for a simple product. The path is `API.orderReturnInspectionUrl`, so
  /// no path text is invented here.
  recordReturnInspection({
    required int orderId,
    required int productId,
    required String verdict,
    required String lang,
    int variantId = 0,
    int? units,
    String? notes,
  }) async {
    String endPoint = "${API.orderReturnInspectionUrl}${API.langUrl}$lang";

    final body = <String, dynamic>{
      'order_id': orderId,
      'product_id': productId,
      'variant_id': variantId,
      'verdict': verdict,
      if (units != null) 'units': units,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes,
    };

    AppLog.d("recordReturnInspection body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("recordReturnInspection response==========>$response");
    return response;
  }

  /// `ANA-002` — THE ORDER COUNT BY STATUS for the merchant's store.
  ///
  /// **NO `store_id`**, the return/exchange pattern: the server resolves the store from the PRINCIPAL
  /// (`AdminApiStore::forPrincipal`), never from the request. [lang] is the DEVICE language so any
  /// refusal sentence returns in the merchant's — the admin API does not run `SetLocate`. [period] is
  /// OPT-IN: null counts all time; an `AnalyticsPeriod` key (e.g. `last_30_days`) narrows the window.
  /// The path is `API.orderStatusReportUrl` plus inline `?`/`&` fragments, so no path text is invented
  /// here. READ ONLY.
  getOrderStatusReport({
    required String lang,
    String? period,
  }) async {
    String endPoint = "${API.orderStatusReportUrl}${API.langUrl}$lang";
    if (period != null && period.isNotEmpty) {
      endPoint += "&ss_period=$period";
    }

    AppLog.d("getOrderStatusReport endPoint==========>$endPoint");

    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("getOrderStatusReport response==========>$response");
    return response;
  }

  createNote({
    required int orderId,
    required String noteType,
    required String note,
  }) async {
    String endPoint = API.createOrderNoteUrl;

    var body = {
      'store_id': Prefs.getStoreID(),
      'order_id': orderId,
      'note_type': noteType,
      'note': note,
    };

    AppLog.d("createNote body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("createNote response==========>$response");
    return response;
  }

  deleteNote({
    required int orderId,
    required int noteId,
  }) async {
    String endPoint =
        "${API.deleteOrderNoteUrl}${API.storeIdUrl}${Prefs.getStoreID()}"
        "&order_id=$orderId&note_id=$noteId";

    AppLog.d("deleteNote endPoint==========>$endPoint");

    var response = await NetworkHttps.deleteRequest(endPoint);
    AppLog.d("deleteNote response==========>$response");
    return response;
  }

  // ORD-005: correct a note's wording. The server accepts only note_id and the
  // new text (note_type/order_id/store_id/created_by are ignored), is author-
  // only and needs both Create+Delete Order Note.
  updateNote({
    required int noteId,
    required String note,
  }) async {
    String endPoint = API.editOrderNoteUrl;

    var body = {
      'store_id': Prefs.getStoreID(),
      'note_id': noteId,
      'note': note,
    };

    AppLog.d("updateNote body==========>$body");

    var response = await NetworkHttps.postRequest(endPoint, body);
    AppLog.d("updateNote response==========>$response");
    return response;
  }
}

class OrderDetailRepository {
  getOrderDetailData(orderId) async {
    String endPoint = API.viewOrderUrl + API.storeIdUrl + Prefs.getStoreID() + API.orderIdUrl + orderId;
    var response = await NetworkHttps.getRequest(endPoint);
    AppLog.d("response==========>$response");
    return response;
  }
}
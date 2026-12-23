class API {
  static String baseUrl = "https://storesyria.com/api/admin";
  //static String baseUrl = "https://designer-railway-lyrically.ngrok-free.dev/api/admin";
  static String loginUrl = '/adminlogin';
  static String logoutUrl = '/adminlogout';
  static String dashboardUrl = '/dashboard';

  static String imageBaseUrl = '/base_url';
  static String storeIdUrl = '?store_id=';
  static String andStoreIdUrl = '&store_id=';
  static const String andStatusUrl = "&delivered_status=";
  static const String andFromDateUrl = "&from_date=";
  static const String andToDateUrl = "&to_date=";
  static String categoryListUrl = '/categorylist';
  static String createProductUrl = '/createproduct';
  static String productListUrl = '/productlist';
  static String deleteProductListUrl = '/deleteproduct';
  static String searchProductListUrl = '/searchproduct';
  static String viewProductUrl = '/viewproduct';

  static String productIdUrl = '&product_id=';

  // The product form's two taxonomy pickers (`N-C2`).
  //
  // Both are GET, both unpaginated BY DESIGN -- a brand set is a picker the form has to show in
  // full, and a second request to complete a dropdown is a worse contract than one call. They
  // follow the `categorylist`/`productlist`/`variantlist` spelling of the same route group rather
  // than a hyphenated one, which is the server's own note at the declaration.
  //
  // THEY ARE GATED ON `Manage Product Brand` / `Manage Product Label`, NOT on `Create Product`:
  // a staff member who may create a product can post `brand_id` and cannot list the brands to
  // choose from. That is narrower than the web form and is the server's recorded, fail-closed
  // decision -- so the picker has to degrade on a 403 rather than treat it as a fault.
  static String productBrandListUrl = '/productbrandlist';
  static String productLabelListUrl = '/productlabellist';

  // CREATING a brand or a label from the product form (`P02-K8`).
  //
  // The server declared nine brand/label routes inside the admin group and this app could reach
  // only the two list ones, so a merchant whose store had no brands met a picker with nothing in
  // it and had to leave for the web to fix that. These are the two that close it; rename, delete
  // and the popular/status toggles stay web-only on purpose -- this is the product form, not a
  // taxonomy manager.
  //
  // THE LABEL SPELLING IS THE SERVER'S AND IS NOT A TYPO HERE: the route really is
  // `addproductlable`. A corrected spelling would 404.
  //
  // GATED ON `Create Product Brand` / `Create Product Label`, WHICH ARE NOT THE LIST NAMES. A
  // merchant who can see the picker may still be refused here, so the dialog renders the server's
  // own sentence rather than a retry.
  //
  // THE BRAND DOOR IS MULTIPART: `logo` is `required` and is charged against the owner's plan
  // storage quota, so its refusal is a sentence the merchant can act on. The label door takes
  // only a name.
  static String addProductBrandUrl = '/addproductbrand';
  static String addProductLabelUrl = '/addproductlable';

  // RESERVED STOCK (`INV-002`) — the three doors the server published and no copy of this app
  // called. Its own route comment says so: *"no installed copy of the app calls it yet, so it
  // cannot regress one."* The merchant's browser has had the whole screen since `INV-002`
  // (`routes/web.php`'s `stock-hold` block + `StockHoldController`); a merchant holding only a
  // phone could see neither what was reserved nor free it.
  //
  // `store_id`, `lang`, `product_id` AND `limit` ARE ALL READ FROM THE **QUERY STRING**, INCLUDING
  // ON THE TWO POSTS. `StockHoldApiController::store()` reads `$request->query('store_id')`, so a
  // `store_id` in a POSTED BODY selects nothing here — the server's route comment states that in
  // those words — and the handler then falls back to the principal's `current_store` or refuses
  // with *"No store is selected."* Most of this app's writes put `store_id` in the body, so this
  // family deliberately does not: see `StockHoldRepository`.
  //
  // GATED ON `Manage Products` TO READ AND `Edit Products` TO WRITE, which are two different names:
  // a staff member may be able to see what is reserved and not to change it. The web screen prints
  // *"You can see what is reserved, but not change it."* for exactly that case and this app prints
  // the same sentence, so the two clients do not describe one permission differently.
  //
  // **NEVER A 401 ON ANY OF THE THREE.** Every refusal is `ApiResponser::error()`'s HTTP 200 with
  // `status: 0` — the server's comments name the reason as this app's own behaviour, since it
  // force-clears the session on a 401 and a driver's token touching a stock door would otherwise
  // log a merchant out of everything.
  static String stockHoldsUrl = '/stock-holds';

  // THE RELEASE PATH IS WRITTEN WITH THE SERVER'S OWN `{hold}` PLACEHOLDER, and that spelling is
  // load-bearing rather than decorative: `ContractChecker` matches a route parameter segment
  // against anything, so this constant resolves EXACTLY against the registered
  // `api/admin/stock-holds/{hold}/release` and a rename on the server breaks the contract gate.
  // A path assembled inline from a bare id would have been invisible to that gate — it is the only
  // parameterised endpoint constant this app has, so the convention is stated here rather than
  // assumed.
  //
  // POST AND NOT DELETE, which is the server's recorded choice: every sibling write in that group
  // is a POST, and a state-changing GET is refused outright by its own inventory test.
  static String stockHoldReleaseUrl = '/stock-holds/{hold}/release';

  // `INV-001` / `INV-002` — WHERE THE UNITS ARE. The web panel has shipped
  // `warehouses`, `warehouses/stock`, allocation and transfer since `INV-001`;
  // `api/admin` had NO warehouse door at all, so this app could show what was
  // reserved and what was being picked but not which warehouse holds what. These
  // are the two READ doors, mirroring the two web SCREENS one for one.
  //
  // GATED ON `Manage Products`, the same seeded name the web twin asks for and
  // the same one `stock-holds` reads with — no new permission is introduced, and
  // a name absent from `Utility::addNewData()` would be a row nobody holds, so
  // the feature would ship refused for everybody.
  //
  // **THE DIMENSION MAY NOT BE INSTALLED.** Its migration is
  // development-and-test only until an owner runs it, so both doors can answer
  // `status: 0` with the installation's own sentence on a perfectly healthy
  // server. That is a STATE and not a permission refusal, and the screen says so
  // rather than rendering an empty list — an empty list would tell a merchant
  // they have no warehouses.
  static String warehousesUrl = '/warehouses';

  // SEPARATE FROM THE LIST AND NOT A QUERY FLAG ON IT, because the two answer
  // different questions and cost different amounts: the list is one cheap row
  // set, the breakdown asks the service for one breakdown per product and is
  // paginated for that reason. The server declares no `GET warehouses/{id}`, so
  // `stock` cannot be read as an id.
  static String warehouseStockUrl = '/warehouses/stock';

  // `INV-001` / `INV-003` — THE TWO WRITE DOORS, AND THE COMMENT ABOVE SAID THE
  // APP WOULD ONLY EVER READ.
  //
  // It called these "the two READ doors" and the server's own route file said
  // the writes were *"not here by decision rather than by omission"*, on the
  // ground that a stock-move door's guarantees rest on a row lock that compiles
  // to nothing on SQLite. True, and it does not follow: the doors call the same
  // two mutators the web panel has called since `INV-001`, whose concurrency is
  // measured on MariaDB by two harnesses that already existed. Both were re-run
  // before these lines were written.
  //
  // `{product}` IS A PATH PLACEHOLDER, in the `stockHoldReleaseUrl` style, and
  // the URIs are the web twin's own — `POST warehouses/stock/{product}` SETS a
  // figure and `POST warehouses/transfer/{product}` MOVES a quantity — so one
  // operation has one name on both surfaces.
  //
  // THE SET AND THE MOVE ARE TWO DOORS AND NOT ONE WITH A MODE. A merchant
  // correcting a count knows the figure; a merchant loading a lorry knows how
  // many left and should not have to work out what each side's new figure is.
  // Expressing a move as two SETs is also two statements with no transaction
  // between them, so a failure in the middle leaves the units in neither place.
  //
  // **NEITHER CHANGES HOW MANY UNITS EXIST.** Both preserve the product's own
  // stock figure by construction.
  //
  // THE SENTENCE AFTER THAT READ *"a stocktake and an adjustment would not,
  // which is why those are not here and are not this app's to add"* UNTIL
  // 2026-12-15. It was true of the SCOPE and never of the engineering, and it is
  // superseded rather than refuted: the owner authorised stocktake and adjustment
  // on both surfaces that day, *"using the existing warehouse business rules,
  // permissions and audit history"*. The three URIs are declared below.
  static String warehouseAllocateUrl = '/warehouses/stock/{product}';

  static String warehouseTransferUrl = '/warehouses/transfer/{product}';

  // `INV-001` PLACE CRUD, 2026-12-18 — CREATE, RENAME AND REMOVE A WAREHOUSE
  // (the PLACE, not the stock in it). The app could list warehouses and move
  // stock between them, but not add a second warehouse or rename one — the
  // remaining write parity with the web `warehouses` resource.
  //
  // CREATE IS A `POST` TO `warehousesUrl` ITSELF, the same path the GET list
  // reads, so there is no separate "add" constant: one path, two verbs, which is
  // the web resource's own shape. RENAME is a `POST` and REMOVE a `DELETE` to
  // this `{warehouse}` path — `{warehouse}` is a path placeholder in the
  // `warehouseAllocateUrl` style. RENAME is a POST and NOT a PUT because the
  // whole `api/admin` write surface uses POST (allocate/transfer/stocktake), so
  // a client needs no method override and one verb covers every admin write.
  //
  // THESE MANAGE THE PLACES AND TOUCH NO STOCK: a success answers the warehouse
  // LIST envelope (the same shape `warehousesUrl` returns), so the screen
  // repaints its list from the write and never refetches.
  static String warehousePlaceUrl = '/warehouses/{warehouse}';

  // `INV-003` — THE STOCKTAKE AND THE ADJUSTMENT, 2026-12-15. «حركات مخزنية وجرد
  // وتحويلات وتسويات» names four things; the movements are recorded on every
  // order path and the transfer went up with the warehouse doors above, and these
  // are the other two. The web panel has had the screen since 2026-12-06 while
  // `api/admin` declared no stocktake route at all, so a merchant who counted a
  // shelf could record it only from a desktop browser.
  //
  // **THESE DO CHANGE HOW MANY UNITS EXIST**, which is exactly what the two above
  // do not, and is why they needed the owner's word rather than a lane's. They
  // introduce no rule: the server calls `ProductStockService`'s own primitives,
  // asks the web screen's own gate, and writes the same `stock_corrections`
  // history the browser writes.
  //
  // THE WEB TWIN'S URIs, ONE FOR ONE (`routes/web.php`'s `stocktake` block), so a
  // merchant and a support engineer read one operation with one name on both
  // surfaces. `count` and `adjust` are separate URIs and not one door with a
  // mode, because a log line should say which operation was performed.
  //
  // THE READ AND THE WRITES ASK DIFFERENT PERMISSION NAMES — `Manage Products`
  // to look, `Edit Products` to move — which no URL can express, so the read
  // answers `may_write` and the screen hides a form it would be refused.
  static String stocktakeUrl = '/stocktake';

  static String stocktakeCountUrl = '/stocktake/count';

  static String stocktakeAdjustUrl = '/stocktake/adjust';

  static String orderListUrl = '/orderlist';
  static String couponListUrl = '/couponlist';
  static String shippingListUrl = '/shippinglist';
  static String taxListUrl = '/taxlist';
  static String viewOrderUrl = '/vieworder';
  static String deleteOrderUrl = '/deleteorder';

  static String orderIdUrl = '&order_id=';

  static String addCategoryUrl = '/addcategory';
  static String updateCategoryUrl = '/updatecategory';
  static String deleteCategoryUrl = '/deletecategory';
  static String mainCategoryUrl = '&maincategory_id=';
  static String categoryIdUrl = '&category_id=';
  static String generateCodeUrl = '/generatecode';
  static String addCouponUrl = '/addcoupon';
  static String updateCouponUrl = '/updatecoupon';
  static String deleteCouponUrl = '/deletecoupon';

  static String couponIdUrl = '&coupon_id=';

  static String addShippingUrl = '/addshipping';
  static String updateShippingUrl = '/updateshipping';
  static String deleteShippingUrl = '/deleteshipping';

  static String shippingIdUrl = '&shipping_id=';

  static String addTaxUrl = '/addtax';
  static String updateTaxUrl = '/updatetax';
  static String deleteTaxUrl = '/deletetax';
  static String taxIdUrl = '&tax_id=';
  static String searchDataUrl = '/searchdata';
  static String addProductUrl = '/addproduct';

  static String pageUrl = '?page=';
  static String andPageUrl = '&page=';

  // static String createReviewUrl = '/createreview';
  static String addReviewUrl = '/addreview';
  static String updateReviewUrl = '/updatereview';
  static String reviewListUrl = '/reviewlist';
  // REVIEW MODERATION -- publish or hide ONE review.
  //
  // It was declared here, commented out, with a commented-out repository method and a
  // commented-out controller method behind it: the whole limb was drafted and never finished, so
  // a merchant could see a review's `visible` / `hidden` pill in this app and had no way to move
  // it. The storefront shows only `status == 1`, so an abusive review stayed up and a pending one
  // stayed down until somebody opened a desktop browser.
  //
  // A TOGGLE, NOT A SETTER. `DashboardController::ReviewStatus` reads the stored row and writes
  // the other value; there is no field to send. So the client sends the id and re-reads the list,
  // rather than deciding the new state itself -- two taps racing would otherwise leave the pill
  // disagreeing with the row.
  //
  // GATED ON `Edit Testimonial`, which is the WEB review editor's own permission name, and the
  // refusal is a 403 with the server's sentence. The list beside it is gated on
  // `Manage Testimonial`, so a staff member can hold the read and not the write -- which is why
  // the refusal must read as a refusal and not as a fault.
  static String reviewStatusUrl = '/reviewstatus';
  static String deleteReviewUrl = '/deletereview/';

  static String staticsDataUrl = '/staticsdata';
  static String editProfileUrl = '/editprofile';
  static String updatePasswordUrl = '/updatepassword';
  static String emailSettingUrl = '/emailsetting';
  static String getEmailSettingUrl = '/getemailsetting';
  static String getLoyaltySettingUrl = '/getloyalitysetting';
  static String loyaltySettingUrl = '/loyalitysetting';
  static String testMailUrl = '/testmail';
  static String changeStoreUrl = '/changestore';
  static String viewUsedCouponUrl = '/view-used-coupon';
  static String updateProductUrl = '/updateproduct';
  static String deleteStoreUrl = '/deletestore';
  static String fcmTokenUrl = '/store/fcm-token';
  static String notificationUrl = '/notification';

  // P02-K12 -- WRITING THE MERCHANT'S NOTIFICATION READ STATE BACK.
  //
  // `store_notifications.is_read` is already on the wire (the list handler
  // paginates whole models) and `NotificationData.isRead` already parses it,
  // but this app had no way to WRITE it: every tap was a device-local lie that
  // the next refresh undid. See `core/model/notification_read_state.dart`.
  //
  // SINGULAR `notification`, MATCHING THIS APP'S OWN LIST PATH, AND THE PLURAL
  // IS NOT AVAILABLE. `api/admin/notifications/mark-as-read` and
  // `notifications/mark-all-as-read` already exist inside the same admin route
  // group, bound to `DeliveryBoyNotificationController` -- a different
  // principal's notifications on a different table. Declaring either of those
  // paths again would REPLACE the courier's route rather than add one, which
  // CLAUDE.md records as a live hazard ("later route declarations replace
  // earlier ones for the same method+URI, silently dropping the earlier
  // middleware"). So the merchant's writers take the singular prefix the
  // merchant's own reader already uses.
  //
  // DECLARED HERE AND NOT AS LITERALS IN THE REPOSITORY, which is the lesson
  // the order endpoints below record: a path written inline is outside repo A's
  // generated manifest, so a server-side rename passes CI and 404s on every
  // installed phone.
  static String notificationMarkReadUrl = '/notification/mark-as-read';
  static String notificationMarkAllReadUrl = '/notification/mark-all-as-read';

  // new
  static String customersUrl = '/customerlist';
  static String addCustomerUrl = '/AddCustomer';
  static String deleteCustomerUrl = '/destroyCustomer';
  static String customerIdUrl = '?customer_id=';
  static String customerOrdersUrl = '/customer/orders';

  static String topOrdersUrl = '/Top_orders';
  static String languagesUrl = '/getAvailableLanguages';
  static String currenciesUrl = '/getCurrenciesApi';
  static String createOrderUrl = '/createOrderViaApi';
  static String changeLanguageUrl = '/updateStoreLanguage';
  static String changeCurrencyUrl = '/updateCurrencyApi';
  static String getStoreInfoUrl = '/getStoreInfo';
  static String getStoreCurrencyLangUrl = '/getCurrentLanguageAndCurrency';
  static String getCurrencyRatesUrl = '/get-currency-rates';
  static String toggleCurrencyStatusUrl = '/toggle-currency-status';
  static String updateCurrencyRateUrl = '/update-currency-rate';

  //wallet
  static String walletUrl = '/wallet/transactions';
  static String addBalanceUrl = '/wallet/add-balance';
  static String deductBalanceUrl = '/wallet/deduct-balance';

  //plans
  static String myPlanUrl = '/indexAllPlan';

  //payments
  static String paymentTypesUrl = '/getActivePaymentMethods';
  static String searchProductUrl = '/searchProductsByName';
  static String updateStoreInfoUrl = '/updateStoreOwnerInfo';
  static String getStatesUrl = '/getStatesByCountry';
  // `TAX-RATES` REGION PICKER, 2026-12-18 — the geo cascade the rate form reads so a merchant can
  // SET a tax rate's jurisdiction in-app (country -> state -> city), not just keep the one the web
  // set. `/countries` lists the platform's countries, `getStatesByCountry?country_id=` a country's
  // states, `getCitiesByState?country_id=` every city of a country (each carrying its own state_id,
  // so the client filters to the chosen state — the door filters by country, not state, despite its
  // name). READS only; the chosen ids ride the existing AddTaxMethod/UpdateTaxMethod writes, which
  // enforce the AUD-4 cascade (a state needs a country, a city a state) server-side.
  static String getCountriesUrl = '/countries';
  static String getCitiesUrl = '/getCitiesByState';
  static String countryQueryUrl = '?country_id=';
  static String updateCustomerUrl = '/update-customer';
  static String searchCustomerUrl = '/searchCustomerByName';

  // Delivery Boys
  static String deliveryBoysUrl = '/deliveryboysIndex';
  static String addDeliveryBoyUrl = '/deliveryboyStore';
  static String updateDeliveryBoyUrl = '/deliveryboysUpdate';
  static String updatePassDeliveryBoyUrl = '/deliveryboysReset-password';
  static String deleteDeliveryBoyUrl = '/deliveryboysDestroy';
  static String assignOrderUrl = '/assignOrders';
  static String deliveryBoyIdUrl = '/';

  // Order status and order notes.
  //
  // These three were written as literals inside order_repository.dart
  // (lines 87, 108 and 128) instead of here, which took them OUT of the
  // cross-repo API contract: they are absent from repo A's generated manifest
  // (tests/Support/ApiContract/manifests/flutter-endpoints.json, 81
  // uncommented endpoints, none of them these), so the server side had no
  // record that the shipped app calls them and nothing would fail if a route
  // rename dropped them. Same bytes on the wire as the literals they replace.
  static String updateOrderStatusUrl = '/orders/update-status';
  static String createOrderNoteUrl = '/orders/notes/create';
  static String deleteOrderNoteUrl = '/orders/notes/delete';
  // ORD-005: correct a note's wording (text only). Author-only, both
  // Create+Delete Order Note; the server rewrites only the notes column.
  static String editOrderNoteUrl = '/orders/notes/update';

  // ORD-008 -- the picked/packed fulfilment stage write.
  //
  // A SEPARATE ENDPOINT FROM `updateOrderStatusUrl`, and not a new field on it,
  // because the two write different things: that one writes
  // `orders.delivered_status` and stamps dates, restocks a cancellation and
  // reverses a wallet entitlement, while this one writes a separate table and
  // never touches `orders` at all. That is the whole reason a staged order
  // still reports the status every installed copy of this app understands --
  // `getOrderLabel`'s `default:` renders 'status_unrecognised' for anything
  // outside 0..8, which is why the stages are NOT two new values of that
  // column and why `statusIds` in payment_status_bottom_sheet.dart is
  // deliberately left at [0..6].
  //
  // DECLARED HERE AND NOT AS A LITERAL IN THE REPOSITORY -- the lesson the
  // three order endpoints above record: a path written inline is outside repo
  // A's generated manifest, so a server-side rename passes CI and 404s on
  // every installed phone.
  static String updateFulfilmentStageUrl = '/orders/fulfilment-stage';

  // `P04-FL-03` / `J57` -- RECORD THE CASH COLLECTION FOR A COD ORDER.
  //
  // THE ENDPOINT THAT UNLOCKS A REFUSAL THIS APP ALREADY SHOWS. Repo A's
  // `P04-COD-01` promoted the `cod_collection_events` migration, which flipped
  // `CodSettlementRule::mechanismIsAvailable()` to true -- and that predicate
  // gates `Api\DashboardController::updateStatus()`, i.e.
  // `updateOrderStatusUrl` above, the only endpoint this app has ever written a
  // payment status through. So a merchant marking a COD order Paid is now
  // refused with "Record the cash collection before marking this order paid.",
  // and until this slice there was nowhere in the app to record one.
  //
  // A SEPARATE ENDPOINT, like `updateFulfilmentStageUrl` and for the same
  // reason the note above gives: this one writes `cod_collection_events` and
  // never touches `orders`, while `updateOrderStatusUrl` writes
  // `orders.delivered_status`, stamps dates, restocks a cancellation and
  // reverses a wallet entitlement. Putting a collection payload on the shipped
  // endpoint would put two axes behind one request shape every installed copy
  // of this app already sends.
  //
  // IT TAKES NO STORE ID, and that is the endpoint's design: the server derives
  // the store from the ORDER row after `OrderPolicy::recordCashCollection` has
  // authorised the caller. See `CodCollectionRequest` for the whole body.
  static String recordCodCollectionUrl = '/orders/cod-collection';

  // `INV-008` -- RECORDED SHIPMENTS: CREATE A PARCEL, AND MOVE ITS STATE.
  //
  // OWNER RULING, 2026-12-05: *"Approve implementing proper recorded
  // shipments with an independent shipment data model ... Support order-line
  // quantities and partial fulfilment ... Complete the intended
  // merchant-facing workflow and Flutter parity where required by the
  // original plan."*
  //
  // WHY THE APP NEEDS THEM AT ALL, which is the `J57` argument one more time:
  // the recording surface shipped first as a `routes/web.php` door inside the
  // `auth` group, i.e. SESSION ONLY. A merchant standing in their own
  // warehouse with a phone -- which is where parcels are actually packed --
  // would have been told to record the parcel in an app with nowhere to
  // record it.
  //
  // TWO ENDPOINTS AND NOT ONE WITH A MODE FLAG. Recording a parcel is bounded
  // by what the order has LEFT to ship (after cancelled, returned and
  // exchanged units are withdrawn); moving a parcel is bounded by what state
  // the parcel is IN. Different writes, different refusal sets.
  //
  // NEITHER TOUCHES `orders`. The order-level shipping position is DERIVED on
  // every read from the rows themselves and is stored in no column, which is
  // what makes the two unable to disagree -- and it is why a partially shipped
  // order still reports a `delivered_status` every installed copy of this app
  // understands. `getOrderLabel`'s `default:` renders 'status_unrecognised'
  // for anything outside 0..8, so these are NOT new values of that column,
  // exactly as `updateFulfilmentStageUrl` above is not.
  //
  // DECLARED HERE AND NOT AS LITERALS IN THE REPOSITORY -- the lesson the
  // three order endpoints above record: a path written inline is outside repo
  // A's generated manifest, so a server-side rename passes CI and 404s on
  // every installed phone.
  //
  // NEITHER TAKES A STORE ID: the server derives the store from the ORDER row
  // after `OrderPolicy::updateStatus` has authorised the caller, because a
  // tenant predicate built from caller-supplied input only compares the
  // caller's own two values.
  static String recordOrderShipmentUrl = '/orders/shipment';
  static String updateOrderShipmentStateUrl = '/orders/shipment-state';

  // SUPPORT-002 -- contextual help and platform announcements.
  //
  // Both are GETs under /api/admin, carrying `custom.auth` and `AdminApiLog`
  // like every other route in that group. Neither takes a store id: an
  // announcement is the PLATFORM talking to every tenant and the help corpus is
  // repository files, so there is nothing per-store to send -- which is also why
  // neither endpoint can leak another merchant's anything.
  //
  // The server previously had NO help or announcement endpoint at all (repo A's
  // SUPPORT-002 traceability row records zero matches in routes/api.php for
  // ticket|help|announce|faq), so a merchant who only uses this app was told
  // nothing when the platform announced maintenance. The web panel has carried
  // that banner since CTRL-003.
  //
  // DECLARED HERE AND NOT AS LITERALS IN THE REPOSITORY, which is the lesson the
  // three order endpoints above record: a path written inline is outside repo A's
  // generated manifest, so a server-side rename passes CI and 404s on every
  // installed phone.
  static String announcementsUrl = '/announcements';
  static String helpTopicsUrl = '/help-topics';

  // Query fragments for the two above. Appended, in the same style as the
  // storeIdUrl / pageUrl fragments.
  static String langUrl = '?lang=';
  static String andSurfaceUrl = '&surface=';

  // MEMBERSHIP TIERS (`MKT-005` / `GAP-191`) -- two doors added for this client, because the
  // merchant's browser could publish a tier to a storefront and the phone could not even READ
  // which tier a segment carried.
  //
  // `customer-segments/{id}/tier` was declared in `routes/web.php` INSIDE THE PANEL GROUP and had
  // no `api/admin` door at all, so a tier -- the one segment field a SHOPPER ever sees -- was a
  // question a merchant could answer from a laptop and not from the phone in their hand.
  //
  // THE LIST DOOR IS NOT A CONVENIENCE: NOTHING IN THIS APP CARRIED A SEGMENT ID. Measured before
  // either was built -- the string `segment` occurred in three files of `lib/` and in none of them
  // as an identifier. A tier endpoint with no list is a screen a merchant cannot open, which is
  // why both were declared together.
  //
  // `{segment}` IS A PATH PLACEHOLDER, in the `stockHoldReleaseUrl` style. The server reads it as
  // a METHOD ARGUMENT precisely because `Request::__get` reads `all()` BEFORE route parameters, so
  // a query key of the same name would otherwise win and the handler would authorise one row while
  // answering for another. This client therefore puts the id in the PATH and nowhere else.
  //
  // BOTH ARE GATED ON `Manage Customer` -- the same name `/customer` requires, because a segment
  // lists the same people with the same e-mail addresses -- resolved OPERATOR FIRST, then the
  // tenant owner, then the permission. The list and the detail share one handler class, so they
  // cannot come to disagree about who may look.
  //
  // THE WRITE DOOR NOW EXISTS, AND THE OBJECTION THAT HELD IT BACK IS THE REASON IT IS SAFE.
  //
  // This block read "READ ONLY, BOTH OF THEM" and recorded that the web's POST was "deliberately not
  // mirrored", because that handler reads all four columns unconditionally -- right THERE, where the
  // form is rendered with the current values in it -- so a phone omitting a key would reproduce the
  // very defect `updateTier()` exists to correct: a merchant re-saving one field and silently taking
  // a storefront label down.
  //
  // `CustomerSegmentTierApiController::update()` is therefore NOT a copy of the web handler. It is a
  // PARTIAL update keyed on KEY EXISTENCE (`has()`, not `filled()` -- `""` is how a benefit is
  // CLEARED and `0` is a real rank), so a key this client does not send is not written. The
  // published-with-no-name invariant is checked on the MERGED state rather than on the request,
  // which makes that door stricter than the web's: under a partial update the flag and the name can
  // arrive in separate requests, and `required_if` would pass a payload that stored a row
  // `ProgrammeTier` refuses to show.
  //
  // THE POST SHARES THIS PATH WITH THE GET -- same URI, different verb, so there is one spelling of
  // the path in this file and the two cannot drift apart. `store_id` goes in the QUERY on the write
  // as well as the read, because `AdminApiStore::forPrincipal()` reads `query('store_id')` and a
  // body value would select nothing.
  //
  // **NEVER A 401 ON EITHER PATH.** Every refusal is `ApiResponser::error()`'s HTTP 200 with
  // `status: 0`, because this app force-clears its session on a 401 and a driver's token touching
  // a segment endpoint would otherwise log a merchant out of everything.
  static String customerSegmentsUrl = '/customer-segments';
  static String customerSegmentTierUrl = '/customer-segments/{segment}/tier';

  // `MKT-004` -- THE SEGMENT LIFECYCLE'S CREATE AND DELETE, so a merchant can make a membership
  // segment and remove one from the phone rather than two-thirds of the way through on a laptop.
  //
  // CREATE REUSES `customerSegmentsUrl` ABOVE: `POST /customer-segments` is the web UPSERT, the same
  // URI the list GET already spells, so there is one spelling of that path in this file and the verb
  // tells the two apart -- the warehouse create door took the same shape against `warehousesUrl`.
  //
  // DELETE NEEDS ITS OWN PATH, AND IT CARRIES THE SERVER'S `{segment}` PLACEHOLDER VERBATIM for the
  // reason `customerSegmentTierUrl` and `stockHoldReleaseUrl` do: `ContractChecker::resolve()` matches
  // a route-parameter segment against anything, so the constant resolves EXACTLY against the
  // registered `customer-segments/{id}` URI and a rename on the server reddens `check-contract.php`.
  // The id is substituted with `.replaceFirst` in `membership_tier_repository.dart`; a path assembled
  // from a bare id would be invisible to that gate. `store_id`/`lang` ride the QUERY on both, because
  // `AdminApiStore::forPrincipal()` reads `query('store_id')` and the body is never consulted for it.
  static String customerSegmentUrl = '/customer-segments/{segment}';

  // `MKT-004` -- STATIC-SEGMENT MEMBER MANAGEMENT, so a merchant can curate who is in a list segment
  // from the phone. `customerSegmentMembersUrl` is the LIST (GET) and the ADD (POST) -- one URI, two
  // verbs, the server keying them apart -- and `customerSegmentMemberUrl` is the REMOVE selector
  // (DELETE). Both carry the server's `{segment}`/`{customer}` placeholders VERBATIM so
  // `ContractChecker::resolve()` matches the registered URIs and a rename reddens the cross-repo
  // check; the ids are substituted with `.replaceFirst` in `segment_member_repository.dart`. The
  // customer id on an ADD rides the POST BODY (`customer_id`), resolved server-side inside the store;
  // `store_id`/`lang` ride the query on all three.
  static String customerSegmentMembersUrl = '/customer-segments/{segment}/members';
  static String customerSegmentMemberUrl = '/customer-segments/{segment}/members/{customer}';

  // THE WAREHOUSE WAVE (`ORD-008`) -- the only order document that is not per order.
  //
  // FOUR SIBLING ORDER DOCUMENTS SHIP ON THE WEB -- the invoice, the shipping label, the per-order
  // packing list and this wave -- AND THIS APP HAD ONLY THE INVOICE. `order.pick_list` is a web GET
  // returning a Blade keyed on `?orders[]=`, so a merchant standing in their own warehouse holding
  // a phone had no way to see which SKUs a batch of orders needs. This door returns the DATA that
  // view renders, from the same `PickList::forOrders()` builder, so the two surfaces cannot
  // disagree about what is in a wave.
  //
  // THE ORDER IDS GO IN THE QUERY STRING AS `orders[]=`, REPEATED, and the server reads
  // `$request->query('orders')` rather than `input()` -- so a BODY key cannot name the wave. It is
  // a GET because it reads: nothing is picked, reserved or deducted by asking for the list.
  //
  // IT CARRIES `refused`, AND THAT FIGURE IS THE REASON A COUNT IS NOT ENOUGH. An id belonging to
  // another tenant, a deleted order, or anything past the server's ceiling is DROPPED rather than
  // refusing the whole wave, and the count of dropped ids travels with the answer -- a picker who
  // asked for eight orders and is handed six must be told, or they will walk the shop floor twice.
  //
  // GATED ON `Show Order`, operator first, and the store is derived from the PRINCIPAL. Never a
  // 401, for the reason the segment doors above record.
  static String orderPickListUrl = '/orders/pick-list';

  // The repeated query fragment the wave is keyed on. Appended per id, in the same style as the
  // storeIdUrl / pageUrl fragments above, so `endpoint_call_site_census_test` can trace the whole
  // path back to `API.` fields and no path text is invented in a repository.
  static String andOrdersUrl = '&orders[]=';

  // THE TWO MERCHANT SURFACES THIS APP COULD NOT SEE (`GAP-1045`, rulings `J46` and `J47`).
  //
  // The gap row names three surfaces that shipped on the web with repo A's `admin` group
  // untouched. ONE of the three -- the audience-targeted maintenance announcements of `J45` -- was
  // already closed by `announcementsUrl` above, which is why there are two constants here and not
  // three. These are the other two:
  //
  //   merchant-release-notes   `J46`'s merchant-readable release notes. What the PRODUCT now does,
  //                            platform-wide, dated by release. Not the same thing as an
  //                            announcement, which says what is HAPPENING to the platform -- two
  //                            publication rules, so two surfaces, exactly as the web panel keeps
  //                            them apart.
  //   my-features              `J47`'s accurate feature explanation. What THIS account has, in
  //                            terms of this account, with no bucket, percentage, group or
  //                            internal key anywhere in the payload.
  //
  // THE PATHS ARE LONG ON PURPOSE AND THEY ARE THE SERVER'S OWN SPELLINGS. Repo A records why:
  // `merchant-release-notes` rather than `release-notes` (the operator's `platform/release-notes`
  // is the other surface of `J46`) and `my-features` rather than `features` (a vendored module
  // declares `Route::resource('features', ...)`). A later declaration of the same method+URI
  // replaces the earlier one on that side and silently drops its middleware, so the long names are
  // a control rather than a style. Keeping them means ONE grep finds both halves of each surface
  // across both repositories.
  //
  // BOTH TAKE `langUrl` AND NOTHING ELSE. There is no store id to send: a release note has no
  // audience at all, and the feature answer is resolved from the authenticated principal's own
  // store on the server -- a store id this app could pass would be another tenant's availability,
  // which is both a tenant breach and the targeting disclosure `J47` forbids. The language IS sent
  // for the reason `announcementsUrl` records: it is a DEVICE choice the server cannot know.
  //
  // NEVER A 401 ON EITHER PATH. Every refusal is repo A's HTTP 200 with `status: 0`, because this
  // app force-clears its session on a 401 -- so a driver's token touching a release-notes endpoint
  // would otherwise log a merchant out of everything.
  static String merchantReleaseNotesUrl = '/merchant-release-notes';
  static String myFeaturesUrl = '/my-features';

  // ORDER EXCHANGES (`RET-003` / `RET-004`, `GAP` -- zero admin-API, zero Flutter parity).
  //
  // The web panel has recorded exchanges against a delivered order since `RET-003`
  // (`OrderController::order_exchange`), and the admin API had NO door and this app NO screen -- the
  // one surface a merchant uses to serve a return across a counter. These two were added on BOTH
  // sides in the same change: repo A declares `GET api/admin/order-exchanges` and
  // `POST api/admin/order-exchange` inside the single `Route::prefix('admin')->as('admin.')->group(...)`
  // with `custom.auth` + `AdminApiLog`, and its generated manifest was regenerated from this file in
  // the same pass.
  //
  // NEITHER TAKES A `store_id`. An exchange is ABOUT one order; the server resolves the store from
  // the ORDER row after `OrderPolicy::updateStatus` authorises the caller (operator first, then
  // `Manage Order`, then `sameStore`), exactly as the shipment and COD doors do. A caller-supplied
  // store id would only compare the caller's own two values. The READ carries `?order_id=` in the
  // query; the WRITE sends `order_id` in the body with the returned line, the quoted replacement
  // price and the rest -- every value forwarded to the same `OrderExchange` engine the web form
  // drives, which owns the refund entitlement, the money and every refusal.
  //
  // THE REPLACEMENT-VARIANT PICKER IS PARKED (`O3`). The write accepts `replacement_product_id` /
  // `replacement_variant_id` for transport parity with the web form, but this app surfaces no
  // variant-picker screen, exactly as the web panel surfaces none -- exposing or fencing that limb
  // is the owner's money-path decision.
  //
  // NEVER A 401 ON EITHER PATH. Every refusal is repo A's HTTP 200 with `status: 0` and a
  // `data.outcome` discriminator, because this app force-clears its session on a 401 and a shopper's
  // or driver's token touching an exchange endpoint would otherwise log a merchant out of everything.
  static String orderExchangesUrl = '/order-exchanges';
  static String recordOrderExchangeUrl = '/order-exchange';

  // `RET-002` -- the return-inspection worklist for the merchant's store, the admin-API read door
  // onto repo A's `ReturnInspectionQueue::forStore()`. READ ONLY; the store is resolved from the
  // principal server-side, never sent, so no store id travels. The query carries only `?lang=`, an
  // optional `&return_state=` (1 requested, 2 approved) and `&page=`/`&per_page=`, all inline. No
  // per-line money is returned -- `RefundIntegrityService` owns money on the server. NEVER A 401:
  // every refusal is HTTP 200 with `status: 0` and a `data.outcome`, because this app force-clears
  // its session on a 401 and a shopper's or driver's token touching this endpoint would otherwise
  // log a merchant out of everything.
  static String orderReturnsUrl = '/order-returns';

  // `RET-002` -- record ONE returned line's inspection verdict, the admin-API write twin of the web
  // panel's `order.return.inspection`. The order is the anchor and `OrderPolicy::updateStatus` is the
  // gate server-side (operator-first, then `Manage Order`, then same-store ownership). The body
  // carries `order_id`, `product_id`, an optional `variant_id`, the `verdict` (one of
  // `ReturnVerdict`), and optional `units`/`notes`; `lang` rides the query so the reply sentence
  // returns in the merchant's language. The ONLY write is the verdict -- no stock or refund semantics
  // are invented here, `ReturnInspection::record()` owns it. NEVER A 401: every refusal is HTTP 200
  // with `status: 0` and a `data.outcome`, the same discriminator the read door uses.
  static String orderReturnInspectionUrl = '/order-return-inspection';

  // `ANA-002` -- the order count by `delivered_status` for the merchant's store, the admin-API read
  // door onto repo A's `OrderStatusAnalytics::countsFor()` -- the SAME reader the web order-status
  // report renders, so the panel and the phone cannot disagree about the count. READ ONLY; the store
  // is resolved from the principal server-side, never sent. The period is OPT-IN: with no `ss_period`
  // the server counts all time; a value (`last_30_days`, `this_month`, ...) narrows it. The reply
  // carries a `counts` list of `{status, count}` (the raw integer statuses 0..8 always present, plus
  // a `-1` "other" bucket when non-zero), a `total`, and a `period` echo. NO money travels -- a status
  // is an operational fact, not a figure. NEVER A 401: every refusal is HTTP 200 with `status: 0` and
  // a `data.outcome`.
  static String orderStatusReportUrl = '/order-status-report';

  // `MKT-007` — THE RECOVERY QUEUE. A read-only list of the store's held recovery candidates
  // (abandoned baskets and unfinished payments worth recovering), each with the reason it is held.
  // The store is resolved server-side from the signed-in principal, so no store id is sent; `limit`
  // and `offset` page the read. The reply carries a `candidates` list, a `total`, the page window,
  // a `kinds` vocabulary, and a `sending` block whose `enabled` is false -- automatic promotional
  // sending is off by owner decision, and there is NO send control on this door. NO money travels:
  // the table has no amount column. NEVER A 401: every refusal is HTTP 200 with `status: 0` and a
  // `data.outcome`.
  static String recoveryQueueUrl = '/recovery-queue';

  // SAAS-001 -- the account's own subscription invoices, read-only, mirroring the web billing
  // screen. `subscription-invoices` lists them newest-issued-first; `subscription-invoice?number=`
  // returns one in full (issuer identity, tax note, merchant snapshot). The account is resolved
  // server-side from the signed-in principal, so no owner id is sent; the number rides the query
  // string. A GET writes NOTHING -- it does not backfill a missing invoice the way the web page
  // does. Money is MEANT to travel (an invoice is a statement) and is quoted as a two-place string.
  // NEVER A 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String subscriptionInvoicesUrl = '/subscription-invoices';

  static String subscriptionInvoiceUrl = '/subscription-invoice';

  // PRICE-006 -- explain how a product's price is calculated, read-only, mirroring the web panel's
  // price-explanation preview. `product-price-explanation?id=` returns the list price, every discount
  // and tax band by name and rate, and the figure the engine will actually charge, each component
  // reconciled to that charge SERVER-SIDE (`PriceExplanation::forProduct()`, the same engine the web
  // twin and the checkout use). `variant_id` and `qty` are optional inputs to the price; the store is
  // resolved server-side from the signed-in principal, so no store id is sent. Money IS present -- it
  // is what the breakdown explains -- and a `reconciled:false` payload is shown as incomplete, never
  // hidden. A GET writes NOTHING. NEVER A 401: every refusal is HTTP 200 with `status: 0` and a
  // `data.outcome`.
  static String priceExplanationUrl = '/product-price-explanation';

  // `INV-006(b)` — the backorder-policy read door. Lists the store's products that already permit a
  // backorder (`notify_customer`/`allow`) with each one's promised-restock date, the store default
  // choice and the choice vocabulary, so the phone shows the policy the web panel shows. The store is
  // resolved server-side from the signed-in principal, so no store id is sent. NO MONEY travels on it
  // (a status and a date, not a figure). A GET writes NOTHING -- not a `stock_order_status`, not a
  // settings row. NEVER A 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String backorderPolicyUrl = '/backorder-policy';

  // `INV-006(c)` — the two backorder-policy WRITE doors, twins of the web `Edit Products`-gated
  // handlers. `POST backorder-policy/default` sets the store default (applies to products created
  // from here on, touches no existing row); `POST backorder-policy/products/{product}/promise`
  // promises or clears one product's restock date, the product id in the ROUTE so a body key can
  // never redirect it. Store resolved server-side from the principal, so no store id is sent; each
  // answers the read envelope with `outcome: saved`. NEVER a 401.
  static String backorderPolicyDefaultUrl = '/backorder-policy/default';
  static String backorderPolicyPromiseUrl = '/backorder-policy/products/{product}/promise';

  // `AB-04` (Phase 07 App Builder / منشئ تطبيقات المتجر) — the merchant's App Studio workspace doors.
  // `GET app-studio` reads the store's one project and its working draft (or a not-created state);
  // `POST app-studio/project` idempotently creates that one project; `POST app-studio/draft` saves the
  // working configuration with an optimistic-lock `row_version`. The store is resolved SERVER-SIDE from
  // the signed-in principal, so no store id is ever sent; a non-merchant token is refused HTTP 200
  // `status:0` (never 401). The payload is secret-free (state, the opaque store_key, versions) and NO
  // app source and NO export/download travels on these doors -- that surface is owner-gated and absent.
  static String appStudioUrl = '/app-studio';
  static String appStudioProjectUrl = '/app-studio/project';
  static String appStudioDraftUrl = '/app-studio/draft';
  // AB-04 v3 — the store's App Studio assets: GET lists them, POST (multipart) uploads one (an app
  // image or a Firebase client file). The server refuses server-credential material before storing and
  // returns only a non-secret summary; the store is resolved from the principal, so no store id is sent.
  static String appStudioAssetsUrl = '/app-studio/assets';
  // AB-04 v4 — a SIMULATED validation preview of the saved draft: GET runs a platform-side check (no
  // generator, persists nothing) and answers {simulated:true, ok, issues}. A pass does NOT promise the
  // authoritative build will accept the config; no source and no export/download travels here.
  static String appStudioValidateUrl = '/app-studio/validate';
  // AB-04 v5 — the capability MENU: the optional features the active template version declares
  // (operator-defined, bilingual labels), merged with the merchant's saved choices. READ ONLY — the
  // merchant's choices are saved through the draft-save door (form.capabilities). No source, no export.
  static String appStudioCapabilitiesUrl = '/app-studio/capabilities';
  // AB-04 v6 — POST asks for a build of the saved draft (queued; a second press returns the same one);
  // GET lists the store's own builds and their state. Neither carries source, an archive path or a link.
  static String appStudioGenerateUrl = '/app-studio/generate';
  static String appStudioExportsUrl = '/app-studio/exports';

  // `PRICE-002(b)` — the store's configured price lists, READ-ONLY. `GET api/admin/price-lists`
  // (`PriceListApiController::index`), the admin twin of the web `PriceListController::index`, onto
  // the same `PriceListDirectory::forStore()` reader: per-product base prices, each with its customer
  // segment, market, priority and active flag, so the phone shows the price lists the web panel shows.
  // The store is resolved server-side from the signed-in principal, so no store id is sent — and NO
  // `market_id` and NO segment id either, so the caller cannot steer which rows or market a basket is
  // priced in. A `unit_price` travels (a merchant must see their price) but this door writes nothing
  // and re-prices nothing. NEVER A 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String priceListsUrl = '/price-lists';

  // `PRICE-002` WRITE — the row selector for re-price (POST) and remove (DELETE). The CREATE reuses
  // `priceListsUrl` (`POST api/admin/price-lists`, `PriceListApiController::store`); this is the one
  // traceable path for `POST api/admin/price-lists/{priceList}` (`::update`, re-price / re-target) and
  // `DELETE api/admin/price-lists/{priceList}` (`::destroy`), the `{priceList}` id substituted inline
  // with `.replaceFirst`. RENAME is POST not PUT per the admin-API convention every sibling write
  // follows. The store is resolved server-side from the principal, so no store id is sent — the whole
  // price-list surface, read and write, is store-id-free. The writer reuses the web screen's own
  // `PriceListDirectory::create/update/delete`; `unit_price` is rounded to 2 dp server-side and a
  // present-but-empty `market_id` clears the market (absent leaves it). NEVER a 401.
  static String priceListRowUrl = '/price-lists/{priceList}';
  static String storeMarketsUrl = '/store-markets';
  static String inventoryUrl = '/inventory';

  // `INV-003` — ONE PRODUCT'S STOCK-MOVEMENT HISTORY. The time-ordered record of what orders took
  // and gave back interleaved with what a person or an import set; the product id rides the query
  // (`?product=`), the store comes from the principal so no `store_id` is sent, and NO money travels
  // (a movement is a direction and a count, a correction a pair of counts). NEVER a 401: every
  // refusal is HTTP 200 with `status: 0` and a `data.outcome` (`not_found` / `foreign_product` /
  // `no_store` / `not_authorised`).
  static String inventoryHistoryUrl = '/inventory-history';

  static String shippingZonesUrl = '/shipping-zones';

  // `MKT-005(a)` — the FIRST-PARTY loyalty programme (NOT the vendored reward-club settings at
  // `loyaltySettingUrl`). A read-only summary of the merchant's own rules and what the programme has
  // done; the store comes from the principal so no `store_id` is sent, and the only money (the point
  // value and the outstanding balance's value) travels as a STRING. NEVER a 401: every refusal is
  // HTTP 200 with `status: 0` and a `data.outcome`.
  static String loyaltyProgrammeUrl = '/loyalty-programme';

  // `MKT-005(a)` — the FIRST-PARTY referral programme, the sibling of `loyaltyProgrammeUrl`. A
  // read-only summary of the merchant's referral rule (the commission percentage and payout
  // threshold, set in the vendored `affiliate_settings` and only REPORTED here) and what the
  // programme has done (referrers, referred, rewards, granted, reversals). The store comes from the
  // principal so no `store_id` is sent; the two money figures (payout threshold, total granted)
  // travel as STRINGS and the percentage as a number. SUMMARY ONLY — no reward ledger row. NEVER a
  // 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String referralProgrammeUrl = '/referral-programme';

  // `MKT-camp` — the FIRST-PARTY marketing campaigns list, the third marketing read surface after
  // loyalty and referral. A read-only list of the store's campaigns (name, subject, status + the
  // counts each send decided); the store comes from the principal so no `store_id` is sent, only the
  // selecting `store_id` and `lang` on the query. READ ONLY — sending is consent-gated and stays on
  // the web, so NO message body travels and this app LISTS but never sends. NEVER a 401.
  static String marketingCampaignsUrl = '/marketing-campaigns';

  // `ORD-009` — the "needs follow-up" centre: every order waiting on the merchant grouped by the
  // REASON each one is (a return awaiting a decision, an unconfirmed order, a partially-paid order, a
  // payment that contradicts the status, a status no workflow can read, one confirmed but not yet
  // picked). READ-ONLY, and the store comes from the principal so no `store_id` is sent. NO money
  // travels — a reason is a fact about the order's status columns. The reason headings and next steps
  // are composed server-side (keyed on `lang`). NEVER a 401: every refusal is HTTP 200 with
  // `status: 0` and a `data.outcome`.
  static String orderFollowUpUrl = '/order-follow-up';

  // `RET-02` — the return window, READ ONLY. The web Refund-tab control (Owner Decision 10) WRITES
  // the figure; this door only reads it, so the app can show a merchant their configured window and
  // the reasons it can never bound (defective, incorrect or misdescribed goods). READ-ONLY, and the
  // store comes from the principal so no `store_id` is sent. NO money travels — a window is a number
  // of days and a policy. NEVER a 401: every refusal is HTTP 200 with `status: 0` and a
  // `data.outcome`.
  static String returnPolicyUrl = '/return-policy';

  // `CHAN-001` — the sales-channel list, READ ONLY. The web panel
  // (`MerchantChannelController::index`) renders channels, their sync state and the import ledger;
  // every write stays there behind `OperatorCatalogueWrite`. READ-ONLY, store from the principal so
  // no `store_id` is sent. NO money travels — a channel is a code, switches, an authority and a sync
  // tally. NEVER a 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String salesChannelsUrl = '/sales-channels';

  // `ANA-SUMMARY` — the merchant analytics headline, READ ONLY. The web `/analytics` screen
  // (`MerchantAnalyticsController::index`) renders the figures; this door is the READ twin onto the
  // SAME reader (`MerchantAnalyticsFigures::forStore`) and surfaces ONLY the five operational KPIs
  // (orders, visits, conversion, customers, retention), each with its caveat machine keys. READ-ONLY,
  // store from the principal so no `store_id` is sent; an optional `ss_period` chooses the window. NO
  // money travels — the payments/profit tiles stay on the web dashboard pending the owner's deferred
  // financial review. NEVER a 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`.
  static String merchantAnalyticsUrl = '/merchant-analytics';

  // `ANA-003` — CUSTOM REPORT DEFINITIONS, the admin-API twin of the web `analytics/reports` journey
  // (`MerchantAnalyticsController::customReports`/`storeCustomReport`/`destroyCustomReport`). GET lists
  // this store's saved definitions plus the closed vocabulary (dimensions, measures, order states);
  // POST saves or replaces one (name + one grouping + one-to-five measures + optional order-state
  // filter); DELETE removes one by name in the BODY. METADATA ONLY — a definition is choices and a
  // name, no figure is computed, so NO money and NO PII travel. Store from the principal so no
  // `store_id` is sent. NEVER a 401: every refusal is HTTP 200 with `status: 0` and a `data.outcome`
  // (and, for a bad save, a `data.field` naming which input to fix: name, dimension or measures).
  static String analyticsCustomReportsUrl = '/analytics-custom-reports';

  // `ANA-003` (run) — RUN a saved definition and return its result table. GET with `report=<name>`
  // and an optional `ss_period`. THE ONE door of this family that carries money — a report result
  // with its figures removed explains nothing — so it carries it as a SERVER-COMPOSED STRING, never
  // a float; counts travel as integers. Reuses the web screen's own computation. Store from the
  // principal (none sent); labels/caveats/notes come back in the requested `lang`. NEVER a 401:
  // every refusal is HTTP 200 with `status: 0` and a `data.outcome` (report_not_found / no_store /
  // not_authorised).
  static String analyticsCustomReportRunUrl = '/analytics-custom-report-run';

  // `STAFF-001` — the merchant's own TEAM, the READ twin of the web `users` roster. Lists this
  // store's colleagues with their role names and status. READ ONLY — inviting/editing/enabling a
  // login stay on the web. NO contact PII travels: name, role names, type and two status flags,
  // never email or phone. Store from the principal (none sent). NEVER a 401: every refusal is HTTP
  // 200 with `status: 0` and a `data.outcome` (not_authorised / no_store). The server gate mirrors
  // the web (`Manage User`) with a tenant-owner pass that excludes the platform operator.
  static String storeStaffUrl = '/store-staff';

  // `ROLE-001` — the tenant's ROLES and the permission names each grants, the companion to
  // store-staff (who is on the team vs what each role may do). READ ONLY — creating/editing a role
  // stays on the web. NO PII: role and permission names only. Store from the principal (none sent).
  // The `super admin` role is never returned. NEVER a 401: refusals are HTTP 200 with `status: 0`.
  static String storeRolesUrl = '/store-roles';

  // `TAX-RATES` — the store's tax classes and their RATES, READ ONLY. The web panel shows these over
  // two screens (`TaxController::index` lists the classes, `::show` one class's methods); this door
  // returns both in one payload, onto the SAME store-scoped `taxes`/`tax_methods` tables. NO money
  // travels — a tax rate is a percentage, a policy parameter, not a currency amount. The READ sends
  // no `store_id` (resolved from the principal); the WRITES below send one, the admin-API write
  // convention `DashboardController::AddTaxMethod` validates by ownership. NEVER a 401: every refusal
  // is HTTP 200 with `status: 0` and a `data.outcome`.
  static String taxRatesUrl = '/tax-rates';

  // TAX-RATES(b) — the tax-METHOD (rate) WRITE doors, the admin-API twin of the web TaxMethodController.
  // POSTs carry a body (store_id, tax_id / tax_method_id, name, tax_rate, priority, enable_shipping,
  // and the jurisdiction ids round-tripped from the read); DELETE carries them in the query string.
  static String addTaxMethodUrl = '/addtaxmethod';
  static String updateTaxMethodUrl = '/updatetaxmethod';
  static String deleteTaxMethodUrl = '/deletetaxmethod';
  static String taxMethodIdUrl = '&tax_method_id=';
}

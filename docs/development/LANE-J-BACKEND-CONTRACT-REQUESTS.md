# Lane J — every backend addition the shipped admin app now needs, with its exact shape

**Date** 2026-12-06 · **Repo** `StoreSyria_app98`, branch `claude/p-j-flutter`
· **Rows closed client-side by the two commits this document accompanies** `P02-K12`, `P02-K8` (G8's
detail limb, G9)
· **Backend read at** `/home/user/syriastore98`, read-only, at the tree of this date. Other lanes are
changing it concurrently, so every premise below is quoted from source rather than remembered.

**Item 6 is a REPORT BACK rather than a request**: a row routed to this lane turned out to be
already closed by an owner decision whose commit is an ancestor of this branch, and the narrowed
version it was re-routed with would destroy a merchant's live payment credentials. Nothing was built
and nothing is requested there now.

**Item 7 was folded in from the API-contract lane**, which wrote three rows to be carried across
verbatim because it may read this repository and not write it. One of them closed in this app's
favour and left a new obligation on the SERVER; one carries a warning that would otherwise have
become a real client defect built on a correct server; one is a status-code change in the safe
direction, verified here rather than taken on trust.

**Items 4 and 5 were added later the same day** and are a different kind of entry: item 4 is a
contract request for which **no client code was written** — the surface is web-only and the
instruction was to write the shape down rather than guess one — and item 5 is a **stated decision not
to build** a surface, with its reason. Item 4 also reports three disagreements in an endpoint that
already ships, which are the server's to fix.

Nothing in this document was added to the Laravel repository by this lane. Every item is **additive**
— a new route, or a new key on an existing response — so a shipped client that does not know it
ignores it, and this app degrades to its previous behaviour when the item is absent rather than
showing an error or an invented value.

**Two rules bind every item here, and they are the owner's standing decisions rather than this
lane's preferences:**

1. **A permission refusal must be `403`, never `401`.** This app forces a logout on any `401`, so a
   `401` on a path it calls signs the merchant out mid-task. `ApiResponser::error()` answers HTTP
   **200** with `{status: 0}`, which this client reads as a refusal through `apiRefused()` — that is
   also acceptable. `401` is not.
2. **A figure the server will not or cannot compute must be absent, not `0`.** Every reader below
   answers null for an absent key and keeps its previous value. A `0` sent to mean "unknown" clears
   a merchant's badge.

---

## 1 · `P02-K12` — notification read state. TWO NEW ROUTES.

### What is already true on the server

- `store_notifications.is_read` **exists** (`2026_08_03_123739_create_store_notifications_table`,
  `boolean` defaulting to false, indexed with `store_id`) and is cast on `StoreNotification`.
- `Api\DashboardController::noti()` paginates whole `StoreNotification` models, so `is_read` is
  **already on this app's wire** and `NotificationData` already parses it.
- The web panel already reads AND writes it: `MerchantNotificationController::markRead` and
  `::markAllRead`, routed at `merchant-notifications/{id}/read` and `merchant-notifications/read-all`.

### What is missing, and the defect it caused

There is **no API route** by which this app can write the column. `NotificationController.markAsRead`
and `markAllAsRead` mutated an in-memory list and a `Prefs` set of "tapped" ids and made no request,
so every reading the merchant did was destroyed by the next refresh, a second device never saw it,
and the web panel's bell never moved. The inbox also called mark-all automatically on open, one line
above a comment forbidding exactly that. All of that is fixed client-side in `91084da`; the write
needs somewhere to go.

### Requested

```
POST  api/admin/notification/mark-as-read
      body     {"store_id": "<id>", "notification_id": <int>}
      success  {"status": 1, "data": {"message": "...", "unread_count": <int>}}
      refusal  HTTP 200 {"status": 0, "data": {"message": "..."}}   (or HTTP 403)
      absent row / unreadable type: 404

POST  api/admin/notification/mark-all-as-read
      body     {"store_id": "<id>"}
      success  {"status": 1, "data": {"message": "...", "unread_count": 0}}
```

**THE PATHS ARE SINGULAR, AND THAT IS LOAD-BEARING.** `api/admin/notifications/mark-as-read`
(plural) is already bound to `DeliveryBoyNotificationController::markAsRead`, and
`notifications/mark-all-as-read` to its `markAllAsRead` **as a `GET`**. `CLAUDE.md` records that a
later declaration of the same method+URI *replaces* the earlier one and silently drops its
middleware, so re-declaring either plural path would take the courier app's route away. The
merchant's inbox read route is already the singular `api/admin/notification`
(`DashboardController::noti`), so the singular prefix is both free and consistent.

**PLEASE DO NOT REIMPLEMENT THE LOGIC.** `MerchantNotificationController::markRead` /
`::markAllRead` already settle four things that are easy to get wrong, and three of them are
recorded in their own comments as findings from a previous review:

- the write is scoped by **the same predicate as the read** (`scope()`), so a notification of a type
  the caller may not read cannot be marked either;
- the mark-all write is **confined to one store even for the platform operator** — without that
  limb one POST by a `super admin` flipped `is_read` on every tenant's rows, and there is no
  mark-unread anywhere to undo it;
- it uses `$user->current_store` directly rather than `getCurrentStore()`, because the helper answers
  the literal `1` for an operator with an empty `current_store`;
- `filter_var($id, FILTER_VALIDATE_INT)` rather than `is_numeric`, because MySQL coerces `'5abc'` to
  row 5.

`store_id` in the body is a **selector, not a credential**. The server must scope by the
authenticated caller's ownership of that store; `CLAUDE.md` records four defects from predicates
built out of caller-supplied input.

### One key on an existing response

```
GET   api/admin/notification
      additive top-level  "unread_count": <int>
```

`noti()` already computes `$count` — the TOTAL rows the caller may read — and returns it as `count`.
The app was subtracting a device-local `last_notification_count` from that total to guess at an
unread figure, which is a different quantity from the web bell's and can never agree with a second
device. `unread_count` is the real figure and sits beside `count` at the top level.

### A tolerance worth knowing about

The reader also accepts the web's own bare spelling, `{"unread": N}`, at the top level and under
`data`, because `MerchantNotificationController::marked()` returns exactly that and a thin wrapper
forwarding it is the likeliest implementation. `unread_count` is the requested key and is read
first. Absence of `unread` blanks nothing, so it is **not** published in
`test/contract/client-endpoints.json`'s required set — the tolerance is in the reader, the
requirement is one key.

---

## 2 · `P02-K8` G8 detail limb + G9 — THREE ADDITIVE KEYS, NO NEW ROUTES.

G8's **list** limb has been closed and asserted since `645ace5`/`4189b2cb2` and survives only
because `DashboardController::OrderList` paginates whole `Order` models with no `select()`. Three
surfaces remained, and `3649975` builds the client half of all three.

```
GET   api/admin/vieworder
      additive  "order_source": <string|null>
      additive  "notes": [ { ..., "author_name": <string|null> } ]

GET   api/admin/customer/orders
      additive  "order_source": <string|null>   on each order row

GET   api/admin/Top_orders
      additive  "order_source": <string|null>   on each row of data.top_orders
```

**`order_source` belongs in the HANDLER, not in `Order::order_detail()`.** That method also serves a
shopper's own order detail and the merchant web order screen, so widening it would put the key on a
storefront response. `DashboardController::ViewOrder()` already enriches its payload in the handler
with `notes`, `currency_code`, `currency_symbol` and ORD-008's `fulfilment_*` keys; that is the
established precedent and `order_source`'s own exclusion is deliberate for this reason.

**ONE server-side decision lights TWO surfaces**, because `customer/orders` builds its rows from
`Order::order_detail($order->id)` plus its own enrichment — so the same handler-level addition,
applied in both handlers, closes the detail limb and the customer history together.

**`Top_orders` needs TWO lines, not one, and this correction matters.** Its query carries an explicit
`select('id', 'product_order_id', 'customer_id', 'order_date', 'final_price', 'payment_status',
'delivered_status')` **and** maps each row into an explicit literal array. Adding the column to the
`select()` alone changes nothing on the wire; the mapped array needs `'order_source' =>
$order->order_source` as well. The app's top-orders card has read and drawn this since G8's list
limb, so the chip appears there the moment both lines land.

**`author_name` must be resolved on the server and cannot be computed here.** `OrderNote` already
has the resolver — `authorNameFor(?User $viewer)`, an **instance** method, so the call is
`$note->authorNameFor(auth()->user())` and not static. It returns a name only when `created_by` is
set, the user still exists, and the author is inside the viewer's tenant or the viewer is the
operator; it answers null for the three documented absences. The `notes` rows on `/vieworder`
currently carry `id, order_id, customer_id, note, note_type, status, created_at, updated_at` — the
fact never leaves the server. This app holds no user table and no tenant map, so the only
client-side attribution available is the name of whoever is *reading* the screen, which is the exact
defect the web removed and now guards against
(`OrderDetailTest::test_a_note_is_not_attributed_to_the_person_reading_the_page`).

An **empty string is an absence too** — the client treats `""` as null, so neither side can render
`by` with nothing after it.

### What the client does until these land

Nothing renders. No chip, no author line, no spacing, no placeholder word — the same rendering an
order older than either column gets. The server defines no `SOURCE_UNKNOWN` and names no author it
cannot resolve, so an invented word would present an absence as a record. Asserted in both
directions by `test/screens/order_detail_source_and_note_author_test.dart`, which drives the real
screen against a response carrying neither key and checks six spellings of the chip are absent while
the notes still render.

**The `Get.to` workaround is refused on the merchant's experience, not on difficulty.**
`OrderDetailScreen` is reachable from four places and only the order list holds the value, so
passing it through navigation would show a source for an order opened one way and none for the same
order opened another, with nothing on screen to explain the difference. Reading it from the response
gives every entry point the same answer.

---

## 3 · The silent-blanking hazard this exposed, and the half that is fixed here

The shipped source chip survives only because `OrderList` has no `select()`. Its sibling
`Top_orders`, in the same controller, is the same kind of list and **does** have one, omitting exactly
this column — so the refactor that would blank the chip has already been written once, next door, by
somebody with no reason to know a client reads the field. If it happened, **every test in both
repositories would stay green**: this app's tests stub the response and would keep sending the key,
and the server's tests do not know the app reads it. Only a merchant's screen would change.

The client half of that is fixed and is a standing instrument rather than a note:
`test/contract/client-endpoints.json` publishes a `response_keys_read` block — every response key
whose absence would blank a shipped tile — and `test/contract/response_keys_read_test.dart` parses a
fixture through each **real model**, so the published list cannot become one more derived record
that nothing checks. Deleting any reader turns it red.

**The server half is not fixed and cannot be fixed from this repository.** A test on the Laravel side
that asserts each key in that published block is still present in its response would close it. That
is a suggestion, not a request, and it is the only item here that is not purely additive work.

---

## 4 · `SAAS-001` / `SAAS-002` — the merchant's own subscription and invoices. **WEB-ONLY TODAY.**

**This section is a contract request and nothing was built in the app for it.** The coordinator's
instruction was *"check what of it is on the admin API before building; if it is web-only, treat it
as a contract request and write it up in your document rather than guessing a shape"*. It is
web-only. Measured below.

### What exists, and where

`SubscriptionController` (`app/Http/Controllers/`) and its four routes are declared in
**`routes/web.php` only**: `subscription.index`, `subscription.invoice` (`{number}`, constrained
`[A-Za-z0-9\-]+`), `subscription.cancel` and `subscription.resume`. `routes/api.php` declares no
subscription, billing or invoice route at all — grepped for `subscription`, `invoice` and `plan`;
the only match inside the `admin` group is `indexAllPlan`.

The figures are already computed by four authorities that an API handler can reuse verbatim:

| fact | authority |
|---|---|
| lifecycle state | `SubscriptionLifecycle::stateFor()` → one of `not_a_merchant`, `no_plan`, `no_expiry`, `trialling`, `active`, `in_grace`, `past_grace`, `expired_grace_undefined`, `expiry_unreadable` |
| grace length | `SubscriptionLifecycle::graceDays()` (nullable — unconfigured is a real state) |
| quota rows | `PlanEntitlements::rows()` → `quota`, `label`, `limit`, `used`, `unlimited`, `exhausted`, `unit`, over the four quotas `stores`, `products`, `staff`, `storage` |
| invoices | `SubscriptionInvoices::forMerchant($ownerId)` and `::find($number, $ownerId)`, numbered `SS-<year>-<000001>`, one immutable snapshot row per settled `plan_orders` row |
| cancellation | `SubscriptionCancellations::current()`, `::historyFor()`, `::effectiveAt()` |
| paid period on an invoice | `PaidPeriod::anchorFrom()` / `::endsAt()`, stored on the row as `period_start` / `period_end` |

### What the app can see today, and the three places it disagrees with the web screen

`GET api/admin/indexAllPlan` (`DashboardController::indexAllPlan`, read by
`lib/core/model/my_plan_model.dart`) is the whole of it. It already answers the current plan, a
`limits` block, a `features` block, `plan_status` and `user_subscription`. **It also computes its own
expiry arithmetic and its own usage counts**, and `SubscriptionController`'s own docblock names that
as the hazard it was written to avoid — `GAP-353`, *"six surfaces each doing their own expiry
arithmetic and disagreeing — three of them cutting a merchant off on the day they paid for"*.
`indexAllPlan` is a seventh. Three measured disagreements, all merchant-facing:

1. **A merchant inside the grace period reads `expired` in the app.** `indexAllPlan` has no grace
   concept: past the expiry date it sets `status: 'expired'`, `is_expired: true`,
   `days_remaining: 0`. `SubscriptionLifecycle::stateFor()` answers `in_grace` for the same account
   and `restrictsNewSelling()` is still false — the product still treats them as paying. So the app
   tells a merchant their subscription has ended while the store is still selling.
2. **`days_remaining` is off by one on the expiry date itself.** `indexAllPlan` reports `0`;
   `SubscriptionController::daysRemaining()` reports `1` and says why — the inclusive reading is
   `GAP-353`'s own fix, *"`diff(...)->format('%r%a') <= 0` was true ON the expiry date, so a
   merchant was cut off on a day they had paid for"*.
3. **The products figure is not the figure the door enforces.** `indexAllPlan` counts
   `Product::where('created_by', $user->id)` — the whole tenant's catalogue across every store —
   while `PlanEntitlements::used('products')` counts **per store** and its own comment says the
   difference out loud: *"An unresolved store would count the whole tenant's catalogue, which is a
   different figure from the one the door enforces."* The staff count differs too (`indexAllPlan`
   excludes only `super admin`; the authority excludes `admin` as well), and the `storage` quota is
   not reported as a quota at all — only as the feature string `"500 MB"`.

**Those three are defects in an endpoint that already ships, independently of any new screen**, and
the app cannot fix them: the arithmetic is the server's. Flagging them is the point of this section.

### Requested — one read route, and one more for a single invoice

```
GET  api/admin/subscription                      ?store_id=<int>
GET  api/admin/subscription/invoice/{number}     ?store_id=<int>
```

Both behind `custom.auth` and `AdminApiLog`, like every sibling. Authorization **exactly as the web
controller already does it**, which is operator-first on the existing seeded permission:
`instanceof User` first (`GAP-307`: `'type'` is in `Customer::$fillable`), then
`isOperator($actor) || $actor->isAbleTo('Manage Plan')`, then the subject resolved through
`User::creatorId()` so a staff member sees their merchant's subscription. **Do not invent a
permission name** — a name no row exists for is a permanent refusal for every merchant.

Response for the index, every key additive and every figure from the table above:

```json
{"status":1,"message":"...","data":{
  "store_id": 7,
  "subscription_state": "in_grace",
  "subscription_state_label": "In grace period",
  "plan": {"id":3,"name":"Growth","price":29.0,"currency":"$","duration":"month"},
  "expiry_date": "2026-12-31",
  "days_remaining": 1,
  "grace_days": 14,
  "quota_rows": [
    {"quota":"products","label":"Products in this store","limit":500.0,"used":87.0,
     "unlimited":false,"exhausted":false,"unit":null}
  ],
  "cancellation": {"cancelled_at":"2026-12-01 09:12:00","effective_at":"2026-12-31","reason":"..."},
  "invoices": [
    {"number":"SS-2026-000014","plan_name":"Growth","currency_code":"USD",
     "gross_amount":29.0,"discount_amount":0.0,"net_amount":29.0,
     "period_start":"2026-12-01","period_end":"2026-12-31",
     "payment_type":"Stripe","payment_status":"succeeded","issued_at":"2026-12-01 09:00:00"}
  ]
}}
```

Five things that are not negotiable from the client's side, each for a reason already measured
somewhere in one of the two repositories:

1. **`subscription_state` is the stable machine value and `subscription_state_label` is the display
   string in the merchant's own language.** `ShipmentPayload`'s header states the rule and the
   reason: *"This API never runs `SetLocate`, so a bare `__()` would answer in the application
   default language rather than theirs"* — so a label must go through
   `trans($phrase, [], OrderStatusContract::localeForRequest())`. The same applies to `label` on
   each quota row: `PlanEntitlements::label()` calls `__()`, which on this API is the wrong
   language. Either send the raw `quota` key and let the client translate it (preferred — the app
   already has the four strings), or pass the locale in.
2. **`grace_days` may be `null` and must then be absent or null, never `0`.** Unconfigured grace
   and zero-day grace are different facts and `SubscriptionLifecycle` keeps them apart
   (`expired_grace_undefined` is its own state).
3. **`days_remaining` must be `SubscriptionController::daysRemaining()`'s inclusive figure**, not a
   second spelling. If this endpoint ships with `indexAllPlan`'s arithmetic there will be two
   answers on two screens of the same app.
4. **A permission refusal is `403`, or HTTP 200 `{status: 0}`. Never `401`.** The rule at the top of
   this document; the app force-logs-out on `401`.
5. **The invoice number is not a tenant predicate.** `SubscriptionInvoices::find()` already takes
   the owner id and predicates on it — keep that signature rather than looking up by number alone.
   The web controller's docblock records why.

The invoice route should answer the stored snapshot row as-is (it is immutable by design) plus
`SubscriptionInvoices::noteFor($invoice)` for the tax sentence, whose null-versus-stored distinction
is a deliberate bilingual decision: null renders translated per reader, a configured text is a legal
statement stored verbatim.

### What the app does until this lands

Nothing new, and no screen was half-built. The existing plan screen keeps reading `indexAllPlan`.
When these keys arrive the app can show the lifecycle state, the paid-up-to date and the invoice
list; a client that does not know them ignores them, which is the degradation rule this document
opens with.

> **SUPERSEDED IN PART, 2026-12-06 — see §10.** The sentence above was true when it was written and
> is still true of everything that needs a new route. But it was too broad: part of `SAAS-001` was
> ALREADY ON THIS WIRE and simply unread. `indexAllPlan` has published `user_subscription`
> — `is_trial_plan`, `trial_expire_date`, `has_requested_plan` — since the endpoint existed, and
> the app parsed all three into fields no widget displayed. That half is now built and needs
> nothing from the server. The invoice list, the lifecycle state and the corrected arithmetic
> above are untouched and still blocked on the two routes this section requests.

---

## 5 · `ORD-008`'s wave pick list — **A STATED DECISION NOT TO BUILD IT, WITH THE REASON.**

The coordinator asked for this one only *"if and only if already on the admin API"*, and to
*"judge whether it belongs in the app at all — if your answer is no, say so with the reason and skip
it"*. **It is not on the admin API, and my answer is no.** Both halves measured.

**Not on the API.** `ORD-008`'s wave limb is `OrderPickListController`, `App\Support\Orders\PickList`
and `App\Support\Orders\BarcodeImage`, with its single route `order.pick_list` declared in
`routes/web.php`. `routes/api.php` contains no pick-list, picklist or batch-picking path.

**And it should not be a screen here, for three reasons in the coordinator's own priority order.**

1. **It is a printable document, not a view.** The handler renders `order/pick-list.blade.php` with a
   **barcode image per SKU**. The product purpose is one sheet at a packing bench, scanned with a
   handheld. A phone cannot print, and rendering barcodes on a phone so the same phone can scan them
   is not a workflow. The three per-order documents beside it (label, invoice, packing slip) are the
   same shape and are equally absent from the app, which is consistent rather than an oversight.
2. **The phone's real fulfilment job is already covered and I shipped the residue today.** What a
   merchant does on a device at the bench is *record what left*: `INV-008`, the shipments tile, and
   now the per-line standing on the order detail. That is the mobile-shaped half of the same
   requirement.
3. **Re-implementing it client-side would duplicate a renderer and the authorization that guards
   it.** The door is four ordered checks — operator-first, `Show Order`, the store from the
   principal and never the request, and a refusal for an operator who has chosen no merchant
   (`getCurrentStore()` answers the literal `1`). A second implementation of that in a Dart screen
   driving a new endpoint is where a disclosure gets introduced; its own docblock records that the
   ordering locked the operator out of four handlers when it was the other way round.

**If the owner ever wants a wave on a phone, the cheap shape is a link and not a screen:** an admin
endpoint returning a short-lived URL to the **server-rendered** document, opened in the system
viewer or sent to a network printer. One renderer, one authorization door, no barcode drawing in
Dart, and the merchant gets the same sheet their desktop prints. That is a suggestion for whoever
picks the row up, not a request.

---

## 6 · `P06-07` — the Flutter gateway editors. **ALREADY CLOSED BY AN OWNER DECISION, AND THE BACKEND MAKES THE NARROWED VERSION DESTRUCTIVE.**

This row was routed to this lane with a narrowed scope: a merchant may enable and disable a gateway
and set its non-secret configuration from the app, credentials stay web-panel only, and the app says
plainly where a secret lives rather than hiding the field. The routing message said it was written
*"from another lane's description and not from the files"*, asked two questions to be checked before
building, and said: *"if enabling a gateway is inseparable from entering its key in that code —
report that rather than forcing it."* **This is that report. Nothing was built.** Four findings, in
the order they decide the question.

### (a) The six files do not exist, and were removed under an owner decision three days ago

`bank_transfer_controller.dart`, `cod_controller.dart`, `stripe_controller.dart`,
`bank_transfer_screen.dart`, `cod_screen.dart` and `stripe_screen.dart` were deleted on 2026-12-02
in commit `f2a604b`, which is an **ancestor of this lane's branch** (`git merge-base --is-ancestor`
confirms it). That commit quotes the decision it executes:

> Owner decision `J50`/`I11`, on `P06-07`: *"Payment gateway credential configuration remains
> web-only. Do not revive sensitive Flutter gateway editors under the current authentication model.
> Remove demonstrably dead commented files only after verifying zero live references. Preserve all
> approved non-credential Flutter functionality."*

It records the same 815 lines the row quotes, measured file by file at **815 live statements: 0**,
with the reference search over every tracked file in the repository. So the row is not unbuilt for
want of work — it is **closed**, and the premise it was re-routed on is stale by three days.

### (b) A replacement safeguard exists, and building the narrowed version turns it red

The same commit replaced the file-name guard with `test/security/flutter_gateway_credential_surface_test.dart`,
aimed at the **capability** rather than at three filenames. Its four guards are: the two
payment-settings directories hold exactly the one read-only screen and its controller, so a revived
editor **under any filename** fails; both are LIVE rather than themselves commented out, which is
the half a deletion of the feature would otherwise satisfy; `getRequest` is the only permitted verb
on that path, so a write — or a verb nobody has thought of — fails; and the `API` class declares no
live gateway-credential endpoint.

An enable/disable editor needs a write verb on that path, a second screen in that directory and a
live endpoint declaration. **Three of the four guards would have to be weakened**, and this lane's
standing constraints forbid weakening any existing test or safeguard. A routing message is also not
owner approval and cannot overturn a recorded owner decision. So the engineering answer stops here
regardless of what follows — but what follows is the reason the decision is *right*, not merely
binding.

### (c) Question 1, answered NO for Stripe, and destructively rather than by refusal

`DashboardController::StripePayment` is a **whole-payload overwrite**. Read from source (this is a
source reading, not an executed probe — the handler writes financial configuration and this lane
does not write that repository):

```php
$post['publishable_key'] = !empty($request->publishable_key) ? $request->publishable_key : '';
$post['stripe_secret']   = !empty($request->stripe_secret)   ? $request->stripe_secret   : '';

if ($request->is_stripe_enabled == 'off') {
    $post['stripe_unfo'] = '';
    $post['publishable_key'] = '';
    $post['stripe_secret'] = '';
}
```

every key of `$post` then going to `settings` through one
`insert ... ON DUPLICATE KEY UPDATE value = VALUES(value)`.

So a request that carries `is_stripe_enabled` and **not** the credential does not get refused — it
**writes the empty string over the merchant's live Stripe keys**, and card payments on their
storefront stop. The `off` branch blanks them deliberately, so even the *disable* half is
credential-destroying: a merchant who toggled Stripe off from their phone would have to re-enter
both keys in the web panel to turn it back on, and nothing in either surface would tell them why.

**That is the sentence the routing message asked for.** Enabling Stripe is not inseparable from
*entering* the key, but it is inseparable from **overwriting** it, which is worse: the field could be
hidden exactly as the ruling wants and the harm would still happen, silently, on a screen that
showed no secret at all.

### (d) Question 2, answered: COD is NOT in the same class, and bank transfer is a third class

| gateway | credential | what the handler writes |
|---|---|---|
| COD | **none** | `is_cod_enabled`, `cod_info`, `cod_image` |
| bank transfer | **no API credential** | `is_bank_transfer_enabled`, `bank_transfer` (the account details **shown to shoppers at checkout** — published information, not a secret), `bank_transfer_image` |
| Stripe | `publishable_key` + `stripe_secret` | both, blanked when not sent — see (c) |

So all three are not alike, and treating them alike would have been wrong in both directions. **But
there is a shared hazard that applies to the credential-free two as well, and it is the reason COD is
not simply deliverable either:** all three handlers `require` `CURRENCY` and `CURRENCY_NAME` and
write them to `settings` on every save. Those are **store-wide currency settings**, not gateway
configuration. A COD toggle sent from the app therefore rewrites the store's currency with whatever
the app happened to be holding — a financial configuration change with nothing to do with cash on
delivery, and exactly the class of change the escalation rules reserve.

### Requested, if and only if the owner reopens the decision

**Not requested now.** Recorded so that a future slice does not have to re-derive it, and so that
the client-side workaround is not what gets built instead:

```
POST api/admin/gateway-enabled      {store_id, gateway: cod|bank_transfer|stripe, enabled: on|off}
```

One field, no credential, no currency, and — the point — **a partial write that leaves every key it
does not name exactly as it was**. It would need: operator-first authorization on the existing
`refuseUnlessMayAdministerStoreSettings()` predicate the three handlers already use; the store
resolved from the principal through `resolveOwnedStore()` and never from the posted `store_id` alone;
a refusal that is `403` or HTTP 200 `{status: 0}` and never `401`; and **no blanking branch of any
kind**, which is the whole difference from the three handlers above.

Until such an endpoint exists, the honest client behaviour is the one the app has today: the
payment-settings screen **reads** which methods are active (`getActivePaymentMethods`) and offers no
write. If the decision is reopened, the app should also carry the sentence the ruling asked for —
telling a merchant in their own language that keys are entered in the web panel — but adding that
sentence to a screen that still cannot write anything would describe a field that is not there, so
it belongs in the same slice as the endpoint and not before it.

---

### (e) `D-31` executed, 2026-12-06 — six lines deleted, three left and named

The ruling: *"delete the nine commented-out gateway lines in the live Flutter files … If any of the
nine turns out NOT to be gateway-editor residue, leave that one and say which."*

**Three of the nine are not gateway residue and are still there.** The nine were nine COMMENTED
DECLARATIONS in `base_api.dart`, which is how this lane counted them in the report the ruling
answers; read again before deleting, they are three different things:

| line | what it is | disposition |
|---|---|---|
| `getCodPaymentUrl`, `codPaymentUrl`, `getBankPaymentUrl`, `bankPaymentUrl`, `getStripePaymentUrl`, `stripePaymentUrl` | the six endpoints the removed COD, bank-transfer and Stripe editors used | **deleted** |
| `createReviewUrl`, `reviewStatusUrl` | review endpoints, sitting among four LIVE review constants. Nothing to do with a gateway or a credential | **left** |
| `//static String baseUrl = "https://…ngrok-free.dev/api/admin"` | a commented alternative DEV HOST for the base URL, not an endpoint at all — the extractor records it as `base_path`, not as one of the eight commented endpoints | **left** |

Deleted with them, because the ruling is about the residue rather than about one file: the three
commented-out getters in `payment_setting_repository.dart` (`getCodPaymentData`,
`getBankPaymentData`, `getStripePaymentData`, 19 lines) that CALLED four of the six. Leaving them
would have left commented code naming constants that no longer exist.

**The capability guard is untouched and still passes.** `flutter_gateway_credential_surface_test`
asserts the two payment-settings directories as exact sets, the repository as read-only, and the six
endpoint names as absent from the LIVE source — and it answered about live source before this change
too (`codeOnly()` strips comments), so the deletion did not weaken it by one assertion. Two prose
passages in it said the commented getters were *"still in this file"*; both now say the ruling
removed them. The note in `images.dart` that explained why four vendor image URLs went says so too.

`docs/evidence/api-contract-manifests-2026-12-06/` carries the regenerated repo A manifests: the six
leave `flutter-endpoints.json` as `commented: true` entries, which is why the field count there moves
94 → 95 while seven live endpoints arrive.

## 7 · Folded in from the API-contract lane — three rows this lane did not write, and one warning

Carried across from `docs/development/phase-2/LANE-N-CLIENT-SIDE-FINDINGS-FOR-LANE-J.md` on the
Laravel side (branch `claude/p-n-apicontract`), which that lane wrote to be folded in verbatim
because it may read this repository and not write it. **Information, not instructions**, and the
server half of each is already implemented and tested there. Each row below records what this lane
verified on the app side rather than restating the server's claim.

### 7.1 · `N-C1` — the 404 ↔ `deviceOnly` row is closed, and the two halves are now coupled through the BODY

That lane went to write this entry against its own server docblock and found the docblock was the
stale half: the client fix was already here. The app latches
`NotificationReadSupport.deviceOnly` only when `FailureReason.notFound` arrives **and** the response
carried no API envelope — `NotificationReadState.supportAfterFailure(..., required carriedApiEnvelope)`,
fed by `Failure.carriedApiEnvelope` and `apiEnvelopePresent()`. A stale notification id costs one
row, not a session.

**THE OBLIGATION THIS CREATED ON THE SERVER IS THE PART WORTH CARRYING, AND IT IS NOT ON THE CLIENT
SIDE TO ENFORCE.** The discriminator is now the body. `MerchantNotificationController::apiMarkRead()`
answers through `ApiResponser::error(…, 404)`, which emits `{status: 0, …}`; an `abort(404)` or a
`noContent(404)` in its place would be **the same status code**, would satisfy every status-code
assertion, and would silently turn server-backed read state off for a whole session in the shipped
app. That lane pinned it by **reason** across all three of that door's 404 paths, with a positive
control and a killed `abort(404)` mutant
(`tests/Contract/NotificationRefusalCarriesTheApiEnvelopeContractTest`).

Worth stating plainly because it cuts against the usual direction of these rows: **a client fix made
a server behaviour load-bearing that was previously incidental.** Nothing to build here.

### 7.2 · `N-C2` — brand and label. **BUILT CLIENT-SIDE 2026-12-06; the rule that must not be guessed at is below, and was not.**

Two new list routes and two optional keys on each of the two product writers:

```
GET  api/admin/productbrandlist?store_id=<id>   -> [{id,name,slug,logo,status,is_popular}, …]
GET  api/admin/productlabellist?store_id=<id>   -> [{id,name,slug,status}, …]
POST api/admin/addproduct     + optional brand_id, label_id
POST api/admin/updateproduct  + optional brand_id, label_id
```

An empty catalogue answers `{"status": 1, "data": []}` and is **not** a refusal; a refusal is `403`.
A disabled brand is listed **with** its `status` rather than hidden, so a picker can show it as
unavailable instead of silently losing a product's current brand. `product_labels` has no `logo` and
no `is_popular` column, so the label row is three keys and not five — checked against the table by
that lane rather than inferred from the brand row.

**The absent / empty / owned / foreign table, which is the difference between an edit and a data
loss:** a key **absent** keeps the stored value (so an older build cannot blank a brand), **present
and empty** clears it, **present and owned** stores it, **present and foreign or unparseable**
refuses the whole save and writes nothing.

> **THE WARNING, AND IT WOULD HAVE BECOME A REAL CLIENT DEFECT BUILT ON A CORRECT SERVER: DO NOT
> FILTER THE BRAND LIST BY `store_id` CLIENT-SIDE.** `AddProductBrand` stamps
> `store_id = users.current_store`, which need not equal the `store_id` in the request, so the server
> vouches a posted id against **every store of the tenant**. **A brand stamped with the merchant's
> OTHER store is valid.** A client-side filter keyed on one `store_id` would hide brands the merchant
> owns, and the symptom — a brand that works when posted but never appears in the picker — would read
> as a server bug and be unreproducible against the API.

Also recorded so a future slice does not try to be clever: "another tenant's" and "does not exist"
deliberately share one message, so that the door is not an existence oracle over every tenant's brand
ids. **The client cannot distinguish them and must not try.**

**BUILT, 2026-12-06.** The picker is in the product form, in both languages and both directions,
and the table above is what it was built from. What follows is what building it MEASURED, including
two things the contract summary did not say and one live client defect the work uncovered.

**1 · The two doors are gated on `Manage Product Brand` / `Manage Product Label`, NOT on
`Create Product`, so a merchant's staff member can be refused the list and still be allowed to save
the product.** Read from `ProductBrandList()`'s own docblock, which records the decision and its
cost in terms: naming `Create Product` as an any-of would have been *wider* than either web door,
because this one serves whole rows. The client half of that decision is that a refusal **replaces
the control with the server's own sentence** and the form still saves — which is only safe because
an untouched field posts no key at all. A dropdown with nothing in it would have invited a staff
member to retry a permission for ever.

**2 · `viewproduct` has been sending `brand_id` and `label_id` all along.** `ViewProduct()`
serialises the whole `products` row (`$Products->toArray()`, no `$hidden`), and
`ProductData.fromJson` has parsed both into fields nothing displayed. So the edit form needed no
server change to show a product's current brand — only a reader. Both keys are now declared in
`client-endpoints.json`, because dropping them from that payload would silently make every edit
form show *no brand* for a product that has one.

**3 · The three states are a CONTROL problem before they are a payload problem.** `absent` /
`present-empty` / `present-id` have to be three things the merchant can *see*, or the payload rule
is unreachable:

| what the merchant sees | what is posted | what the server does |
|---|---|---|
| the hint, nothing selected | **no key** | keeps the stored value |
| the **No brand** row selected | `brand_id=` (empty) | clears the column |
| a named row selected | `brand_id=<id>` | stores it, or refuses the whole save |

The hint is a real state and not a fallback: it is what an untouched product whose stored brand is
**not in the list** looks like — a deleted brand, or a refused list. Rendering *No brand* there
would be a claim about the product that this app cannot make, and it would also hand
`DropdownButtonFormField` a value matching no item, which is an assertion failure rather than a
blank field.

**4 · The stored id is DISPLAY-ONLY and is never echoed back.** Seeding the selection with the
product's own `brand_id` looks equivalent and is not: the server vouches a posted id against the
tenant's store set, and the web twin assigns `$request->brand_id` with no ownership filter at all —
so a row that already carries a foreign brand id would be refused on **every** save, making the
product uneditable in this app on a field the merchant never touched.

**5 · `logo`, `is_popular` and `slug` are deliberately UNREAD.** The picker shows a name and
whether the row is still active. Publishing a key this app does not render would pin the server to
a column for nobody's benefit, so `response_keys_read` declares `id`, `name`, `status` and no more.
A disabled row is **listed and marked**, never hidden — hidden, a product that still carries it
would read as unbranded.

**6 · The list is NOT filtered client-side by `store_id`**, as this section warned. Nothing in the
client half compares a row's store to anything; the repository sends `store_id` only because the
door resolves its tenant from it and vouches it against the caller.

> **AND THE WORK FOUND A LIVE CLIENT DEFECT ON THE SAME HANDLER, WHICH IS NOT A BRAND PROBLEM AT
> ALL.** `AddProductController.addProductData` set `success = true` in its `onSuccess` closure with
> **no `apiRefused()` check**, and toasted, closed the form and re-fetched the list outside the
> fold. `ApiResponser::error()` is HTTP **200** with `{status: 0}`, so *every* refusal on
> `addproduct` / `updateproduct` — the plan's product limit, a validator message, and now
> `Brand not found.` / `Label not found.` — was shown to the merchant as a **product successfully
> saved**. It is fixed in the same change.
>
> **The ratchet could not see it, and the reason is worth more than the fix.**
> `success_toast_requires_status_check_test` flags an `onSuccess` closure containing
> `AppSnackBarType.success` without a status check. Here the toast is **outside** the closure,
> behind a flag — the same claim in a spelling the census did not recognise. Measured across `lib/`:
> **sixteen** closures use the flag shape and **fifteen** check the body; this was the one that did
> not. The census now reads both spellings, so widening it reddened exactly one file, and the gap
> cannot reopen.

### 7.3 · `N-C3` — two paths moved 401 → 403, and the direction is the safe one. **VERIFIED: nothing here depends on the 401.**

`GET api/admin/customer/orders` and `GET api/admin/Top_orders` now answer **403** where they
answered 401 to a fully authenticated **non-merchant** principal — a `Customer` or `DeliveryBoy`
token, for which `auth()->user()` on the default `web` guard is null. **This removes a 401 and
introduces none**, which is the direction that matters for this app.

Verified in this repository rather than taken on trust:

- the **only** consumer of a 401 is `NetworkHttps.onUnauthorized`, the global forced logout. No
  screen, controller or repository treats a 401 from an admin path as "re-authenticate", and
  **nothing depends on one firing** — grepped for `FailureReason.unauthorized` and for `401` across
  `lib/`, and every other hit is a docblock recording why a 401 must not be introduced.
- `FailureReason.unauthorized` already covers 401 and 403 identically, and `failureMessage()`
  returns the **server's own sentence** for that reason — so the two handlers' existing
  `onFailure` toasts improve: `getTopOrderData()` showed `failed_to_load_orders` for what was a
  refusal, and now shows what the server actually said.
- no merchant token reaches that limb at all, so the shipped app's own behaviour on those two paths
  is unchanged; what changes is that a non-merchant token stops signing the holder out.

**Not closed and not a client row:** seventeen sibling handlers in the same controller still answer
401 on the identical limb. Each is a status code a shipped client already sees, so each is the
owner's. From this side the preference is on the record: **every one of them moving to 403 is a
strict improvement for this app**, because a 401 on any admin path is a forced logout.

### 7.4 · The notification shapes, verified against the client half rather than assumed

The shapes were sent to this lane from an unmerged branch, with an invitation to say if anything
disagrees. Checked key by key against what this app already sends and reads; **nothing disagrees**:

| shape | the client half |
|---|---|
| `POST notification/mark-as-read` `{store_id:"<id>", notification_id:<int>}` | `NotificationReadState.markOneBody()` — `store_id` a **string**, `notification_id` an **int**, observed on the wire in `notification_read_state_sync_test.dart` |
| `POST notification/mark-all-as-read` `{store_id:"<id>"}` | `NotificationReadState.markAllBody()` |
| success `{"status":1,…,"data":{"message":…,"unread_count":<int>}}` | `apiRefused()` reads `status`; `unreadCountIn()` reads `data.unread_count` |
| 404 `{status:0}` with **no** `unread_count` | the badge keeps its previous value (absence is not a zero), and since this lane's latch fix the session is not degraded |
| `GET notification` top-level `unread_count`, **not** `count` | `unreadCountIn()` never reads `count`; the server's own fixture (`unread_count` 2 beside `count` 3) is now asserted verbatim in `response_keys_read_test.dart` |
| `vieworder` `author_name`, empty arrives as `null` never `""` | the reader trims and maps empty to null anyway — a tolerance that is now belt-and-braces rather than load-bearing |

One caution taken as given and already satisfied: **the posted `store_id` is inert on both new
routes**, and no client behaviour branches on it. `markOneBody`'s docblock already calls it a
selector and not a credential.


---

## 8 · `INV-002` stock holds and `INV-008` shopper shipments — **ONE HALF WAS ALREADY ON THE WIRE AND IS NOW BUILT; THE OTHER HAS NO DOOR AT ALL.**

The assignment named both as *"the gap"*, on the premise that *"the merchant can see reserved stock
and record parcels on the web; the admin app cannot."* **Measured on the Laravel integration head
`10e9d4885` and on this repository before writing anything, the premise is right about one and wrong
about two, and the three cases need three different answers.** Taking them in the order the
measurement settles them:

### 8.1 · `INV-008`'s MERCHANT half — already complete in this app, and no request follows

`api/admin/orders/shipment` and `api/admin/orders/shipment-state` are declared in `routes/api.php`
and this app has **called both since `INV-008` landed**: `OrderRepository.recordOrderShipment()` and
`.updateOrderShipmentState()`, driven from `order_shipment_bottom_sheet.dart` and the parcel rows of
`order_detail_screen.dart`, with `ShipmentPosition` reading the seven `shipment*` keys on
`vieworder`. The admin app records parcels today. Nothing was rebuilt and nothing is asked for.

### 8.2 · `INV-008`'s SHOPPER half — **on the wire, read by nothing, and now built**

`App\Support\Orders\ShopperShipments::payloadFor()` adds seven `customer_shipment*` keys to
`Order::order_detail()`, which `Api\DashboardController::ViewOrder()` serves — so they have been
arriving on the admin app's own order payload all along. **Measured: `customer_shipment` occurred
ZERO times in this repository.** No key was missing and nothing had to be fetched; the answer was on
the device and no surface showed it.

It matters because **the two counts are different answers to different questions, by design.** The
server's own header states the split: the merchant's figures count the states that COMMIT units
(`draft` + `dispatched` + `delivered`) and the shopper is told only what has DEPARTED. So a merchant
who has packed one of three units reads *partially shipped* on their card while their customer's
page says nothing has shipped — and both are correct. Before this slice the merchant taking that
phone call could only contradict their own storefront.

Built: `ShopperShipmentView` / `ShopperParcel` / `ShopperShipmentLine`, a *What your customer sees*
section under the merchant tile on the order detail, and `ShipmentPosition.draftParcels` so the
screen can say WHY the two differ instead of leaving a merchant to guess. **Reads only** — every
move stays on the merchant tile, because two control sets over the same parcels would be two paths
to one write.

Two server behaviours were taken as rules rather than re-derived, and both are pinned by a test:

- **`customer_shipment_remaining` is NOT zero on an order nobody has packed.** `payloadFor()` says
  so in its own words, and the figure is the order's whole quantity. The section therefore gates on
  the parcel list being non-empty; a gate on the remainder would draw it on every order ever placed.
  `the section is absent on an order whose customer has nothing to see` holds the remainder at 3.
- **Which parcels a shopper may see is the server's rule**, drafts excluded and a parcel cancelled
  *after* it departed kept. Nothing is filtered client-side; a second copy of that rule is the drift
  this project records eleven instances of.

**One thing the server should not change without telling this lane:** the `customer_` prefix. The
prefix is load-bearing because `ViewOrder` merges the merchant payload OVER the order array, so a
rename that dropped it would not fail — it would silently serve the **committed-basis** figure on
the shopper's row, with no error anywhere. That is a wrong number rather than a blank tile. It is
declared in `client-endpoints.json` and asserted in `response_keys_read_test.dart`.

### 8.3 · `INV-002` stock holds — **REQUESTED. There is no admin API door, so this cannot be built client-side.**

`App\Services\StockHolds` and `App\Support\Commerce\InventoryQuantities::forProduct()` compute nine
figures per line — `recorded`, `available`, `held`, `over_committed`, `reserved`, `on_hand`,
`undetermined_orders`, `tracked`, `exists`. **Measured: their only callers are
`InventoryController` and `StockHoldController`, both reached from `routes/web.php`.** The admin API
publishes `product_stock` and nothing else: `held`, `available` and `over_committed` occur zero times
in `Api\DashboardController`.

So the merchant's phone can show the raw stock column and cannot show what is promised. On a store
with holds that is not merely less information — **it is a different number from the one the web
shows**, and the merchant will believe the smaller of the two is wrong.

**Requested: one read, no writes.** A door that answers `InventoryQuantities::forProduct()` for the
caller's own store, for one product or for a page of them. The shape this lane would read, with the
server's own key names kept so nothing has to be renamed on either side:

```
GET api/admin/stockfigures?store_id=<id>&product_id=<id>[&variant_id=<id>]
{ "status":1, "data": { "recorded":10, "available":5, "held":5, "over_committed":0,
                        "reserved":2, "on_hand":12, "undetermined_orders":0,
                        "tracked":true, "exists":true } }
```

Four properties this lane depends on, each for a stated reason:

1. **`available` must stay the one subtraction.** `InventoryQuantities::availableUnits()` is the
   only place `recorded − held` is computed and `StockHoldLedgerTest` asserts by census that there
   is no second one. This client will not compute it either — it will render what arrives.
2. **`over_committed` must come with it.** `available` clamps at zero, which is honest and SILENT:
   "0 free" looks identical to "nothing is promised". `over_committed` is the sentence that tells
   the two apart, and it is the number a merchant needs when a stocktake has gone below the
   promises.
3. **`tracked` and `exists` must be present.** Without them an absent figure and a figure of zero
   are indistinguishable, which is the `unread_count` hazard on a different path: a reader that
   treats absence as zero tells a merchant they have nothing left.
4. **The store must be derived from the authenticated principal, not from `store_id`.** The
   parameter above is a selector for a merchant who holds several stores, exactly as every other
   route in this app uses it; a tenant predicate built from caller-supplied input only compares the
   caller's own two values. This lane will send it and will not rely on it.

**Until it lands this app shows nothing about holds**, which is the correct behaviour for a figure
it cannot obtain: a stock number captioned as availability, computed here from a column that does
not account for promises, would be a confident wrong answer on a selling decision.

### 8.4 · `D-30` — `plan_status.state_label`, declared before it is sent

Not an `INV` row, recorded here because it is a contract dependency and this is the register.
`Api\DashboardController::indexAllPlan()` writes `active`, `expired`, `expiring_soon` and
`unlimited` into `plan_status.status`, and `my_plan_screen.dart` printed that value **raw** — so
`expiring_soon` has been reaching merchants already and the SaaS lane's lifecycle rename was about
to add `in_grace`.

Fixed client-side, and **not** by printing `state_label` instead, which is the obvious move and the
wrong one: the admin API resolves its labels through `OrderStatusContract::localeForRequest()`,
which reads **`users.language`** — the account's stored language, not the language the phone is set
to. A merchant who switches this app to Arabic would then read an English sentence. `PlanLifecycle`
therefore translates the twelve states this app knows (the four above plus
`SubscriptionLifecycle`'s eight) in the phone's own language, and falls back to the server's
`state_label` only for a state it has never heard of — which is what that key is read for, and why
it is declared in `client-endpoints.json` before the server sends it.

`restricts_new_selling`, `selling_message` and `limits.storage` are **not** read yet. They are not
on the wire, this lane has not measured them, and a reader written against an unpublished shape is
the thing this register exists to avoid. Say when they land and the plan screen can show the
merchant why their selling is restricted.

---

## 9 · Follow-ups from the 2026-12-06 review — two constants traced, one census added, one observation left open

### 9.1 · OPEN OBSERVATION, not a defect in any one section: an RTL timestamp's intra-field order

In Arabic a stored `2026-12-05 09:10:00` renders as `09:10:00 2026-12-05`. It is bidi reordering of
a field that mixes a date and a time, and it is a property of **`_codRow` in
`order_detail_screen.dart`** — the shared label/value row — not of the customer-view section.
Every surface built on that helper behaves the same way: the merchant shipment tile's
`shipment_dispatched_at`, `shipment_delivered_at` and `shipment_cancelled_at`, the cash-collection
tile's `cod_collected_at`, and now the customer view's own three stamps.

**Deliberately not fixed here.** Repairing it inside one section would make two tiles on the same
screen disagree about how a timestamp reads, which is worse than one consistent oddity. It is a
localisation ruling across every caller of that helper — whether to force LTR isolation on a
timestamp field, and whether digits stay Western — and the owner's call rather than this lane's.
Left open with the helper named so whoever takes it knows the blast radius is every surface that
prints a stamp. Integrator agreed, 2026-12-06.

### 9.2 · `recordCodCollectionUrl` — CALLED, and here is the chain

Not the `customer_shipment` shape. Traced to a widget a merchant can reach:

```
cod_collection_bottom_sheet.dart  showCodCollectionSheet()
  -> OrderController.recordCodCollection()
    -> OrderRepository.recordCodCollection()
      -> API.recordCodCollectionUrl  ('/orders/cod-collection')
```

and `showCodCollectionSheet` is opened from `payment_status_bottom_sheet.dart`, which three screens
present: the order list, the order detail and the customer detail. Nothing built, nothing asked for.

### 9.3 · `productBrandListUrl` / `productLabelListUrl` — CALLED, by this lane's own `N-C2`

```
add_new_product_screen.dart  initState -> getProductTaxonomy()
  -> AddProductController._loadTaxonomy()
    -> ProductRepository.getProductBrandList() / .getProductLabelList()
      -> API.productBrandListUrl / API.productLabelListUrl
```

### 9.4 · The question generalised into a ratchet, because asking it by hand does not scale

All seven constants added since the manifest was last generated have a caller — checked one at a
time, which is exactly the method that will miss the eighth. So the question is now asked by a
census, in `endpoint_call_site_census_test.dart` beside its opposite: that file already proves **no
call site invents a path**, and the new group proves **no declared path lacks a caller**.

Measured across `base_api.dart`: **94 declarations whose value begins with `/`, every one
referenced outside that file.** One declaration is not: `mainCategoryUrl`, which is a query
FRAGMENT (`&maincategory_id=`) rather than a path — named in the test's `declaredWithoutACaller`
map with its reason and asserted in BOTH directions, so an exception that quietly acquires a caller
fails too rather than overstating what is unused.

The census reconciles with the repo A manifest once one detail is known, recorded here because it
looks like a disagreement and is not: the manifest lists **93** live endpoints to this census's 94,
and the extra is `deliveryBoyIdUrl = '/'` — a bare separator appended before a record id, which the
extractor does not classify as an endpoint. 93 live + 2 commented = the 95 in
`flutter-endpoints.json`.

**Why it belongs in the suite rather than in a report.** A constant that arrives ahead of its caller
publishes a dependency to repo A's manifest for a feature that does not exist — the server then
holds a route open for a client that never calls it — and no test in either repository says so.
That is the `customer_shipment` failure one layer down, and §8.2 is what it cost to find that one
by eye.

### 9.5 · The manifest re-asked against the INTEGRATED server tree — nothing moved

Asked whether five lanes merging into the Laravel integration branch had moved the API surface
under the admin app, since a contract change the app did not ask for is a compatibility question
and not a rebase chore.

**Re-generated against integrated head `f2fbae242` and the output is BYTE-IDENTICAL to the copies
committed here**, which were produced against `10e9d4885`. Zero endpoints removed, zero paths
changed, zero fragments changed, zero server routes removed. Every movement is additive and in the
direction this app asked for: the seven live constants, and eight server routes — those seven plus
`/api/admin/cod-collection-confirm`, which this app does not call and correctly has no constant
for.

`tests/Unit/ApiContract` is **16 tests / 394 assertions green** against repo A's manifests as they
stand, and **2 failures** against the regenerated pair — both by design, because
`FlutterEndpointManifestTest` pins the manifest whole so that a regeneration cannot land silently.
The two pins and the measured values they move to are in
`docs/evidence/api-contract-manifests-2026-12-06/README.md`; they are **repo A source**, so they are
handed over rather than edited here.

Method, stated because it is the part that could have gone wrong: the generator and the tests ran
against a `git archive` mirror in the scratchpad, PHPUnit with `--no-configuration` and
`--do-not-cache-result` and repo A's autoloader by absolute path. **No file under the Laravel
checkout was created or modified**, which also means the run could not have disturbed a suite
running there.

---

## 10 · `SAAS-001`'s trial half — **BUILT FROM A PAYLOAD THAT WAS ALREADY THERE**, plus one new server-side defect and two contract-hygiene findings (2026-12-06)

### 10.1 What was built, and why it needed no server change

The subscription section on the plan screen. Two rows, both from keys `indexAllPlan` already sends:

| row | source | shown when |
|---|---|---|
| trial end date | `user_subscription.trial_expire_date` | `is_trial_plan` |
| plan change requested · awaiting approval | `user_subscription.has_requested_plan` | `has_requested_plan` |

**The measurement that makes this a defect rather than an enhancement:** before the section
existed, `userSubscription`, `isTrialPlan`, `trialExpireDate` and `hasRequestedPlan` occurred
**ZERO** times in `lib/` outside `my_plan_model.dart`, and `trial` occurred only in the two
translation maps, as a single `plan_state_trialling` string nothing could reach. So the server had
been publishing the facts, the model had been parsing them, and **no merchant could ever see
them**: one inside a trial could not find out when it ends, and one whose plan-change request was
sitting unapproved read a screen that looked like a settled subscription.

Three rules the section obeys, each of which was a decision rather than an implementation detail:

1. **It is ABSENT when there is nothing to say.** The gate is `is_trial_plan || has_requested_plan`
   — two booleans the SERVER computes — and never a date the client interprets. An empty card under
   a heading reads as a payload that failed to arrive. Driven in all four combinations, with the
   plan name asserted first so that an absent section is a decision about a payload that arrived.
2. **Nothing is derived from `trial_expire_date`.** `User::dateFormat()` renders it through the
   site's own `site_date_format` setting, so its format is a deployment's choice and the app cannot
   parse it; `users.trial_plan` is also not cleared when a trial elapses, so the app cannot tell an
   expired trial from a live one. The date is printed and no countdown, colour or verdict is
   computed from it — the same ruling as the stock-holds tile in §8.3 that was deliberately not
   built.
3. **A trial with no end date recorded says so.** `users.trial_expire_date` is nullable; an empty
   value beside a label reads as a broken screen rather than as a date the server never recorded.

`plan.trial_days` is deliberately **not** shown: it is a property of the plan on offer rather than
of this subscription, it tells a merchant already inside a trial nothing they can act on, and in
Arabic a day count needs all six CLDR forms — a seventh plural family for a number nobody acts on.
The one day-count string this app already has (`return_window_days_left`) carries a single Arabic
form for every count and belongs to another workstream, so it is neither copied nor rewritten here.

### 10.2 A NEW SERVER-SIDE DEFECT, found on a rendered Arabic capture: `duration_text` is English for every merchant

This is `D-30` again, one row above the new section, and it is **worse than `state_label`**:

- `state_label` is at least resolved through `OrderStatusContract::localeForRequest()`, i.e. the
  account's stored `users.language`.
- `duration_text` is `Plan::getDurationsArr()[$currentPlan->duration]`, which is a bare `__('Per
  Year')`. **This API never runs `SetLocate`**, so that resolves against `config('app.locale')` and
  is **English for everybody, whatever their account language says**.

MEASURED on a rendered Arabic capture of the plan screen: the duration row read `Yearly` inside an
otherwise fully Arabic card.

**The app no longer depends on it.** `PlanDuration.labelFor()` translates `plans.duration`'s own
keys — `Unlimited`, `Month`, `Year`, matched case-insensitively because the column is free text —
in the phone's language, and falls back to the server's `duration_text` only for a duration this
app has never heard of. That is the same shape as `PlanLifecycle`, for the same reason.

**No server change is requested for the app's sake.** It is recorded here because the web merchant
panel and any other client read the same value, and because a handler that renders a user-facing
sentence with a bare `__()` on this API is a pattern worth finding elsewhere.

### 10.3 CONTRACT HYGIENE — the plan fixture had drifted from the server in five places, and nothing could fail

Re-measured against `Api\DashboardController::indexAllPlan()` while building the above. The suite's
`currentPlanResponse()` fixture:

| the fixture had | the server sends |
|---|---|
| `is_current_plan`, `is_trial_plan` inside `plan_status` | inside `user_subscription` |
| a `plan_status` string and a `plan_id` inside `user_subscription` | neither exists |
| `is_expired` / `days_remaining` on `current_user_plan` | `trial_plan` / `requested_plan` |
| `has_requested_plan` hanging off `data` | inside `user_subscription` |
| no `plan_status.status` and no `store_id` | both sent |
| `duration: 'year'`, `duration_text: 'Yearly'` | `duration: 'Year'`, `duration_text: 'Per Year'` |

**None of it failed anything**, which is the whole finding: every field in `my_plan_model.dart` is
read as `json['x'] ?? default`, so a key in the wrong object parses to `false`, `0` or `''` and the
screen renders a confident answer. `UserSubscription` was being parsed from a map that held none of
its keys. A subscription section built against that fixture would have been built against a payload
the server never sends, and the suite would have been green throughout. The fixture now carries the
measured shape and a premise test asserts each of the four placements.

### 10.4 One more hardening, with its reason stated as a measurement

`plan_status.days_remaining` is now read through the same tolerant reader the quota figures use.
`Api\DashboardController::indexAllPlan()` fills it from `Carbon::diffInDays(..., false)`, which
returns an **`int` on Carbon 2.73** — the version in this repository's `composer.lock`, measured —
and a **`double` on Carbon 3**. `json['days_remaining'] ?? 0` assigned to an `int` field throws on
`14.0`, and the throw happens while PARSING, so a server-side dependency bump would take the whole
plan screen to its error state rather than show a wrong number. Both shapes and a numeric string
are pinned.

### 10.5 Open observation, folded into §9.1 rather than fixed: Latin text inside an RTL value

§9.1 recorded the RTL timestamp ordering on `_codRow`. The same bidi reordering is visible on the
plan screen's feature card, where the server string `5 GB` renders as `GB 5` in Arabic. It is the
same cause and wants the same single fix — isolating server-supplied values in their own
`Directionality` — across `detailRow`, `_codRow` and the feature card together, rather than one
sentence at a time. Recorded with both instances named; not fixed here, because the blast radius is
every screen that uses those shared rows.

### 10.6 What is still blocked, and on what

The invoice half of `SAAS-001` is unchanged and remains blocked on §4's two requested routes.
`routes/api.php` declares **no** subscription, billing or invoice route — re-measured today — and
`SubscriptionInvoices::forMerchant()` has no API caller, so there is nothing for the app to read.
The app's own `invoice.dart` is a CUSTOMER ORDER invoice built locally from `OrderDetailData` and
has nothing to do with subscription billing; it must not be repurposed, and no placeholder billing
screen was built. One warning for whoever builds that route: `plan_orders` carries `card_number`,
`card_exp_month` and `card_exp_year`, and **none of the three may appear in the payload**.

---

## 11 · `INV-008`'s partial-shipment contract, re-measured against repo B — **ALREADY BUILT, WITH ONE REAL GAP AND ONE PREMISE TO CORRECT** (2026-12-06)

A hand-over arrived from the lane that built the server side, listing the read keys, the two write
routes and their authorization, and saying *"repo B needs UI only"*. Re-measured here before
building anything. **Almost all of it already exists in this app**, so the useful part of this
section is the two things that did not.

### 11.1 What was already here

| handed over | in repo B |
|---|---|
| the order-level keys and `shipment_lines[]` | `ShipmentPosition` / `ShipmentLine` (`lib/core/model/order_shipment.dart`) |
| the per-parcel keys and `lines[]` | `OrderShipment` / `ShipmentShippedLine` |
| `POST orders/shipment` | `API.recordOrderShipmentUrl` → `OrderRepository` → `showOrderShipmentSheet` |
| `POST orders/shipment-state` | `API.updateOrderShipmentStateUrl` → `OrderRepository` → the parcel's state controls |
| the merchant tile | `_buildShipmentsTile` on the order detail screen |
| the shopper's view of the same order | `ShopperShipmentView`, built in this lane's previous slice |

Every declared constant already has a caller — the census added in §9.4 asserts that in both
directions, and it did not move.

### 11.2 THE PREMISE TO CORRECT: *"every label is pre-localised server-side, so render the string and do not map the enum in the app"*

**Following that sentence would be a regression in this app, and the reason is measured.**
`ShipmentPayload`'s labels go through `OrderStatusContract::localeForRequest()`, which is:

```php
$user = auth()->user();
if ($user instanceof User) { $language = trim((string) ($user->language ?? '')); ... }
return app()->getLocale();
```

— **`users.language`, the account's STORED language**, falling back to the application locale.
That is not the locale the phone is running in, and a merchant changes it on the web, not in this
app. So an Arabic-speaking merchant whose account language is English would read English labels
inside an Arabic screen, which is exactly the defect `D-30` closed on the plan screen's status row
and §10.2 closed on its duration row.

The rule this app follows, unchanged: **the key is translated here; the server's `*_label` is the
FALLBACK for a value this app has never been taught.** `ShipmentStates`, `ShipmentFulfilment`,
`CodCollectionState`, `PlanLifecycle` and `PlanDuration` are all written that way.

The hand-over's own framing supports this once the measurement is in: it cited this lane's
`PlanLifecycle` decision as the reason to render the server string, and that decision says the
opposite — translate the key, keep the string as the fallback.

### 11.3 THE REAL GAP, which that framing was half right about

The FALLBACK was missing, and it was missing on both halves of the payload:

- `shipment_fulfilment_label` was **declared** in `client-endpoints.json` and read **nowhere** in
  `lib/`.
- the merchant parcel never read `state_label` **at all**.

`ShipmentStates.stateOf()` normalises an unrecognised state to `''`, so a state the server adds
tomorrow printed the generic **"Not recognised"** on the merchant's parcel row while the payload
carried a true sentence for it. The server's vocabulary can grow without this app's — `ShipmentStates`
is a transcription of `shipment_states` at a moment in time.

Both now fall back, and **only** as a fallback. One subtlety worth recording because it was nearly
got wrong: `ShipmentPosition.fromJson` normalises an unknown fulfilment INTO `unreadable`, so the
fallback cannot key on the normalised value — "the record could not be read" and "the server reads
it fine, this client does not know the word" are different facts and a merchant must not be told
the first when the second is true. A `fulfilmentIsNamed` flag keeps them apart; the normalisation
itself is untouched, so `readable` still answers false and every path keyed on it still fails
closed. (`canShipMore` is `remaining > 0` alone — measured while writing this, after a first draft
of the comment claimed otherwise.)

Pinned in both directions, including the regression the hand-over's wording would have caused: a
mutant that PREFERS the server label over a state the app knows is red.

### 11.4 Not changed, and why

- **No contract movement.** `shipment_fulfilment_label` was already declared; the per-parcel
  `state_label` is nested inside the already-declared `shipments[]`. The count stays at 54.
- **The reconciliation sentence still prints the server's own words**, deliberately and as before:
  its vocabulary is a product decision in flight, so a client copy would be the version that goes
  stale. That is the one documented exception to §11.2's rule and it is unchanged.
- **No refusal test was added for the two write routes.** They authorize inside the handler and
  `ApiResponser::error()` answers HTTP 200 with `{status: 0}`, so several different refusals on one
  path are indistinguishable by status — a client-side test asserting a status would assert
  nothing. The app already surfaces the server's refusal sentence verbatim, which is the only thing
  it can honestly key on.

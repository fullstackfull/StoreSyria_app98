# Lane J — every backend addition the shipped admin app now needs, with its exact shape

**Date** 2026-12-06 · **Repo** `StoreSyria_app98`, branch `claude/p-j-flutter`
· **Rows closed client-side by the two commits this document accompanies** `P02-K12`, `P02-K8` (G8's
detail limb, G9)
· **Backend read at** `/home/user/syriastore98`, read-only, at the tree of this date. Other lanes are
changing it concurrently, so every premise below is quoted from source rather than remembered.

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

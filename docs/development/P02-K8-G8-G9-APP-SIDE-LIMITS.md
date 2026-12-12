# `P02-K8` — G8 and G9: what is closed, and the exact one key each of the two remaining limbs needs

**Date** 2026-12-01 · **Repo** `StoreSyria_app98`, branch `wkf/fl1`
· **Register rows** `P02-K8` / `GAP-064` ("Two measured parity gaps remain open: G8 … G9 …")
· **Source of the gap definitions** `docs/development/phase-2/PHASE-02-WEB-FLUTTER-PARITY.md §5`
in the Laravel repository, read at `/home/user/wt/stage` (read-only)

Three limbs, not two. **One is closed, and the other two are each blocked on exactly one additive
key in an admin API response — a public API contract addition, which is the owner's to authorise.**
No contract was changed here and nothing was guessed at.

| limb | state |
|---|---|
| **G8 · order LIST** | **CLOSED.** The card names the creating path, and the call site is now asserted — see below. |
| **G8 · order DETAIL** | **BLOCKED** on one key: `order_source` on the `/vieworder` response. |
| **G9 · note author** | **BLOCKED** on one key: a resolved author NAME on each row of that response's `notes`. |

---

## 1. G8's list limb is closed, and as of today the CALL SITE is what proves it

`645ace5` added `OrderSource`, the `order_source` reader on `OrderData`, the chip, and 25 tests.
Every one of those tests calls `allOrdersListItemWidget` **directly** with `orderSource:` handed to
it, so the suite proved the card draws what it is given and could not see the one failure that
matters: a card painting perfectly for a parameter no screen ever passes.

`test/screens/order_list_source_chip_test.dart` (added 2026-12-01) drives `OrderScreen` itself —
real controller, real `fromJson`, real list builder, real card, four combinations — with a page of
**three** rows: `pos`, `manual`, and one carrying **no `order_source` key at all**. Measured:
deleting the one line `orderSource: order.orderSource` from `order_screen.dart` turns all five of
those tests red and leaves `test/ui/order_source_chip_test.dart` at **9 passed, 0 failed**. That is
the gap the new file closes.

**Two surfaces in this app still show no source, and NEITHER is a client-side omission:**

- **the dashboard's top-orders strip** — `DashboardController::Top_orders` builds its rows from an
  explicit `select('id', 'product_order_id', 'customer_id', 'order_date', 'final_price',
  'payment_status', 'delivered_status')`, so the column never leaves the server;
- **a customer's order history** (`customers_details.dart`) — built from `CustomerOrdersModel`, a
  different response with a different key list. That call site passes nothing, which behaves
  exactly as null does: no chip.

## 2. G8's detail limb — one key, and why the app cannot supply it itself

`/vieworder` (`DashboardController::viewOrder`) returns `Order::order_detail()`'s explicit key list,
plus four enrichments added *in the handler*: `notes`, `currency_code`, `currency_symbol`, and
ORD-008's three `fulfilment_*` keys. **`order_source` is not among them**, deliberately:
`order_detail()` also serves the storefront endpoint and the merchant web order screen, so widening
it would put the key on a shopper's own order detail too. The handler-level enrichment above is the
established precedent for adding a merchant-only fact, and it is a one-line addition — but it is an
addition to a response the shipped app parses, so it is the owner's.

**THE APP-SIDE WORKAROUND WAS CONSIDERED AND REJECTED ON THE MERCHANT'S EXPERIENCE, not on
difficulty.** `OrderDetailScreen` is reachable from **four** places — the order list (which holds
`order_source`), the dashboard's top-orders strip, a customer's order history, and the notification
screen (none of which do). Passing the value through `Get.to` from the list would make the same
order show a source when opened one way and no source when opened another, with nothing on screen
to explain the difference. An honest absence is a rule this surface already follows; an
*inconsistent* presence is not the same thing, and it would be a worse reading than the gap.

## 3. G9 — the author of a note, and why it CANNOT be done client-side at all

The web resolves the author server-side: `OrderNote::authorNameFor(?User $viewer)` returns a name
only when `created_by` is set, the user still exists, **and** the author is inside the viewer's
tenant (or the viewer is the platform operator). `order/partials/note-author.blade.php` prints
`by {name}` behind `@if ($ssNoteAuthor !== null)` and renders nothing for the three documented
absences.

The `notes` rows on `/vieworder` carry exactly `id, order_id, customer_id, note, note_type, status,
created_at, updated_at`. `Note.fromJson` in `lib/core/model/order_detail_model.dart` reads those
eight and no more, so nothing is being dropped on the floor here — unlike G8's list limb, **the
fact never leaves the server.**

**And the client could not compute it even with `created_by`.** The resolution is a tenant-scoped
`User` lookup with a cross-tenant refusal; this app holds no user table and no tenant map. A
client-side attribution would have to be a guess, and the one guess available — the name of
whoever is *reading* the screen — is the exact defect the web removed and now guards against
(`OrderDetailTest::test_a_note_is_not_attributed_to_the_person_reading_the_page`).

**What the app side needs once the key exists** is small and is not pre-built here, because the key
has no agreed name: one field on `Note.fromJson`, and one `Text` in `_NoteCard` beside
`dateFormatted(date: note.createdAt ?? '')` — the same slot and the same style the web uses, where
the author and the timestamp share one class because they are the same kind of metadata. Plus the
honest-absence rule, which the app already applies elsewhere: no author recorded means no line, no
spacing and no invented word.

---

## 4. Escalated — two decisions, each one additive key

1. **`order_source` on the `/vieworder` response**, set in the handler beside `notes` and the
   `fulfilment_*` keys rather than inside `Order::order_detail()`. Closes G8's detail limb. The app
   half is then a `fromJson` line and one reuse of the existing `orderSourceChip`.
2. **A resolved author name on each `notes` row** of the same response — resolved through
   `OrderNote::authorNameFor(auth()->user())`, so the tenant refusal and the three absence cases
   stay on the server where they are already correct, and the app receives a name or nothing.
   Closes G9.

Both are backward compatible by construction: a shipped client that does not know a key ignores it.
Neither was made here. Until they are, the register's "Next action" for `P02-K8` should read that
G8's **list** limb is closed and asserted, and that the remaining two limbs are **blocked on an
owner decision**, not open engineering.

---

# APPENDIX — 2026-12-01: G8 RE-MEASURED at Laravel dev `4189b2cb2`. It is FOUR surfaces, not two.

Re-measured rather than inherited, because this document's own §1 was written against an earlier
commit and because two standing records about this gap have already gone stale this week. The
Laravel checkout was read, not edited.

## The G8 list half is CLOSED and shipped — four checks, all from source

| | |
|---|---|
| the model reads it | `OrderData.fromJson` — `orderSource = json['order_source']?.toString()` |
| the screen passes it | `order_screen.dart` — `orderSource: order.orderSource` at its one card call site |
| the card draws it | `top_orders.dart` — `if (OrderSource.labelFor(orderSource) != null)` → `orderSourceChip` |
| tests assert it | `order_list_source_chip_test` (the real list, 4 combinations), `order_source_chip_test`, `order_source_test`, `order_source_chip_contrast_test` |

Rendered evidence exists too: `docs/evidence/route-1-slice-surfaces/orders-screen-source-chip.*.png`,
three rows and two chips, with the sourceless row drawing nothing.

**And the server premise it rests on still holds**: `DashboardController::OrderList` is
`Order::where('store_id', …)->paginate(10)` — whole models, no `select()` — so the raw column is on
the wire. `order_source_label` is still deliberately out of `Order::$appends`.

## The other three surfaces, and the blocker is ONE key for two of them

| surface | endpoint | does the client RECEIVE `order_source`? | why |
|---|---|---|---|
| orders list | `orderlist` | **YES** | whole `Order` models, no `select()` |
| order detail | `vieworder` | **NO** | `Order::order_detail()` carries zero `order_source`, and the handler's enrichment sets nine keys — `message`, `notes`, `product`, `currency_code`, `currency_symbol` and ORD-008's four `fulfilment_*` — none of them this one |
| customer order history | `customer/orders` | **NO** | its rows are **also** built from `Order::order_detail($order->id)` plus explicit enrichment, so it is blocked on the *same* key |
| dashboard top-orders | `toporder` | **NO** | an explicit `select('id', 'product_order_id', 'customer_id', 'order_date', 'final_price', 'payment_status', 'delivered_status')` that omits the column |

**So one additive key on `Order::order_detail()`'s consumers closes TWO of the three**, not one as
this document previously implied, and the fourth needs a column added to one `select()`. All of it
is a public API contract change and remains the owner's. Nothing was added.

## The thing this measurement actually exposed, and it IS actionable here

The shipped chip survives **only** because `OrderList` has no `select()`. Its sibling `Top_orders`,
in the same controller, is the same kind of list and **does** have one — omitting exactly this
column. So the refactor that would silently blank the chip has already been written once, next
door, by somebody with no reason to know the app reads the field.

If it happened, **every test in both repositories would stay green**: this app's tests stub the
response, so they would keep sending the key, and the server's tests do not know the app reads it.
What would change is a merchant's screen, in production, with nothing failing.

That half **is** fixable from this repository, and is:
`test/contract/client-endpoints.json` now publishes a `response_keys_read` block — the seven
response keys whose absence would blank a shipped tile (`order_source`, the four `fulfilment_*`,
and `ledger` on both customer endpoints) — and `test/contract/response_keys_read_test.dart` parses
a fixture through each real model, so the published list cannot become one more derived record that
nothing checks. Deleting the `order_source` reader turns it red; so does deleting the ledger reader.

---

# APPENDIX — 2026-12-06: §4's "escalated, not made here" IS NOW STALE. The client half is built.

This document's §2, §3 and §4 described both remaining limbs as blocked on an owner decision and
said the app side was *"not pre-built here, because the key has no agreed name"*. That was the
position on 2026-12-01. It is no longer the state of this repository, and leaving it uncorrected
would send a reader to a document that says engineering is blocked when the engineering is done —
the stale-record hazard `CLAUDE.md` records as worse than a wrong one, because the claim it carries
is still *true* about the server and sends the reader to the wrong place to verify it.

**Decided and built on 2026-12-06 (`3649975`), under Lane J's autonomous decision authority.** The
key names are the obvious ones and the ones the server already uses for the same facts:
`order_source` (the raw column's own name, already on the wire for the order LIST) and `author_name`
on each `notes` row. Choosing them here rather than waiting cost nothing reversible: a rename is one
line in `OrderDetailData.fromJson`, one in `Note.fromJson` and one in `CustomerOrder.fromJson`, each
with a test.

What exists now, and what still does not:

| | |
|---|---|
| the models read the keys | `OrderDetailData.orderSource`, `Note.authorName`, `CustomerOrder.orderSource` |
| the detail screen draws the chip | `_buildOrderHeader` → the existing `orderSourceChip`, behind `OrderSource.labelFor(...) != null` |
| the note card draws the author | `_NoteCard` — a `Wrap` beside the timestamp, so a long Arabic name wraps instead of being clipped, and follows the ambient `Directionality` |
| the customer history passes it | `customers_details.dart` `_orderItem` → `allOrdersListItemWidget(orderSource: ...)` |
| the top-orders strip | already read and drew it; still receives nothing |
| **the server sends none of the three** | unchanged — see `LANE-J-BACKEND-CONTRACT-REQUESTS.md` §2 for the exact shapes |

**And §4's `Top_orders` item was wrong by one line.** It said the dashboard strip needs the column
added to the handler's `select()`. Re-read on 2026-12-06: `Top_orders` has the `select()` **and**
maps every row into an explicit literal array, so the `select()` alone changes nothing on the wire.
It needs `'order_source' => $order->order_source` in the map as well.

**§3's `OrderNote::authorNameFor` was also written as a static call.** It is an instance method, so
the call is `$note->authorNameFor(auth()->user())`. The reasoning in §3 is unaffected; the spelling
would not have compiled.

The honest-absence rule §3 asked for is implemented and has teeth in both directions: with neither
key sent, the real screen draws no chip in any of six spellings and no author line, while the notes
still render (`test/screens/order_detail_source_and_note_author_test.dart`). An empty-string author
is treated as an absence too, so no card can print `by` with nothing after it.

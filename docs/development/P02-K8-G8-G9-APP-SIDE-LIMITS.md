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

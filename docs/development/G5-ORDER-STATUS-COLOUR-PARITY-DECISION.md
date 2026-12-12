# `G5` — the order-status colour divergence: decided, with no repaint, and why

**Date** 2026-12-06 · **Repo** `StoreSyria_app98`, branch `claude/p-j-flutter`
· **Row** `PHASE-02-WEB-FLUTTER-PARITY.md §5 G5`, open since 2026-10-28 and carried as
*"a design decision across two products, not a drive-by in a contrast fix. Recorded with the
measurement so the next person decides it rather than discovers it."*
· **Decided by** Lane J, under the autonomous decision authority this phase carries, and recorded
here rather than escalated because it is a UI judgement and not a business rule, a price, a payment,
a permission or a public API shape.

**Decision: the app keeps its nine hues, the web keeps its five tones, and the divergence is
ACCEPTED rather than open. The parity carrier for order status is the TEXT, which both surfaces
already have. No pixel changes on either side.**

---

## 1 · Re-measured first, because both surfaces moved after the row was written

The row's measurement is from 2026-10-28. `GAP-269` repainted the app's light badge borders after
that, and the web's tone table has its own later docblock. Re-read from source on 2026-12-06:

| status | app hue (`order_status_badge.dart`) | web tone (`App\Support\OrderStatusTone`) | |
|---|---|---|---|
| 0 Pending | orange `#A63F00` on `#FFF3E0` | `warning` | agree |
| 1 Delivered | green `#2E7D32` on `#E8F5E9` | `success` | agree |
| 2 Cancelled | red `#C62828` on `#FFEBEE` | `danger` | agree |
| 3 Return | **purple** `#7B1FA2` | `danger` | **differ** |
| 4 Confirmed | blue `#1565C0` on `#E3F2FD` | `info` | agree |
| 5 Picked Up | **cyan** `#006064` | `info` | **differ** |
| 6 Shipped | **amber** `#8F5200` on `#FFF8E1` | `info` | **differ** |
| 7 Partially Paid | **indigo** `#283593` | `neutral` | **differ** |
| 8 Pre Order | **brown** `#4E342E` | `neutral` | **differ** |

So the row's "four of the nine" count is right at five, and the row is otherwise accurate: both
sides are internally consistent, both are above AA on their own surface in both themes, and both
name the status in words.

**The text half is measured, not assumed.** `OrderStatusBadge.getOrderLabel` returns a translated
label for every one of the nine, and a tenth code returns `status_unrecognised`.tr rather than a raw
key. So colour is a REDUNDANT cue on the app, which is what WCAG 1.4.1 requires and what makes this
a recognition question rather than an accessibility one.

## 2 · The case for collapsing the app to five tones, and why it was refused

It would be a reduction in what a merchant can tell apart. Nine hues distinguish `Return` from
`Cancelled` and `Shipped` from `Confirmed` at a glance; five tones paint each of those pairs the
same. If parity is the goal, the surface that lost information is the **web**, so the direction of
travel would be to widen the web's tone set — which is a change to `public/css/store-syria-ds.css`
and to every surface that uses tones, in a repository this lane may read and not write, and which
other lanes are concurrently changing. Repainting the shipped app to match a surface that may itself
move is the wrong order of operations.

**The one argument that nearly carried, and the reason it did not.** The web's table makes a real
claim in its own docblock: `neutral` for `Partially Paid` and `Pre Order` is *"not a fallback dressed
up as a value"* — those two are a PAYMENT state and an ORDER TYPE sharing `orders.delivered_status`
with the seven fulfilment stages, so *"giving them a fulfilment hue would be a claim about delivery
that the column does not support."* That reasoning transfers to the app exactly, and the app does
give both a distinct hue. Moving those two — and only those two — to the app's existing neutral
config would have closed two of the five differences on a principle rather than on taste.

It was refused on the merchant's interest, which outranks parity in this phase's tie-break.
`Partially Paid` is the financially significant row in an order list: it is the one a merchant needs
to find. Greying it out to avoid implying a delivery stage trades a visibility a merchant uses for a
semantic tidiness a merchant does not see. The app's label already says `Partially Paid`, so no
delivery claim survives the text.

## 3 · What is NOT claimed here

This is a judgement about colour meaning, not an acceptance. **Human acceptance of either palette is
outstanding** and nobody on this lane can give it. If the owner's design direction is one tone set
across both products, that is a legitimate instruction and it reverses this decision cheaply: the
app's nine configs sit in one `switch` in `order_status_badge.dart`, with light and dark halves, and
`order_status_label_test.dart` already holds the contrast properties the new values would have to
meet.

## 4 · Consequences for the register

`G5` should move from **OPEN** to **ACCEPTED DIVERGENCE — recorded, no engineering owed**, citing
this document. It is not a defect, not a partial implementation, and not a deferral waiting on
engineering; it is a decided difference with the reasoning written down and the measurement
refreshed. `GAP-269`'s separate question — whether a status chip is content or a control, which
governs whether SC 1.4.11 applies to its border — is a different question about the same component
and is unaffected by this decision.

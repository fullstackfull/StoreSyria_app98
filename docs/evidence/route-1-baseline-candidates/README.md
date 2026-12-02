# Route 1 — the complete golden review package: **80 CANDIDATES, NOT APPROVED BASELINES**

**Owner decision `J51`:** *"Prepare corrected Flutter golden baselines for actual human review.
Correct the clipped retry control first. Do not fabricate acceptance or release unreviewed
baselines."*

This directory is the first half of that: **all 80 images, all current, one package.** The second
half is yours and has not been done — **nobody has looked at these.**

---

## What you are being asked to do, and what happens when you do it

| | |
|---|---|
| **What this is** | 20 golden surfaces x 4 combinations (English LTR / العربية RTL, light / dark) = **80 PNGs**, plus 5 contact sheets. |
| **What it asserts today** | **Nothing.** `.gitignore` carries `test/golden/goldens/*.png`, that directory holds a README and no image, and every golden case takes the `goldenReady == false` branch and **skips with a printed reason**. `flutter test` reports **80 skips**, and they are these. |
| **What approving does** | A reviewed image copied into `test/golden/goldens/` with `git add -f` starts comparing pixels on **every push, for ever**. Twenty surfaces become twenty live visual-regression assertions. |
| **What it costs afterwards** | Every intentional design change to an approved surface costs a re-review of its four images. |
| **Who may do it** | Not the agent that wrote the tests, and not the agent that captured these. A baseline generated and committed by the same author records whatever the code did — defects included — and then defends it for ever. The first capture in this repository came back with the customer card's icons drawn as **empty squares**, because `flutter test` does not load MaterialIcons unless something asks it to. That was found by *looking*, not by the capture exiting 0. |

**Do not approve an image you have not opened.**

---

## READ THIS BEFORE YOU START — two surfaces need a decision, not just a look

### 1. `empty-error-stale-column` — this is the one `J51` told us to correct, and it was corrected

The error state's **retry control** — the round button a merchant presses to get out of a failed
screen — **was not in the picture**, and the cause was a test constant, not the product.

* `ErrorState` is a `CustomScrollView` with `SliverFillRemaining(hasScrollBody: false)`, so a box
  shorter than its content neither clips nor throws: it **scrolls**, and the bottom of the column
  goes below the fold. Nothing in the suite could see it — `takeException()` stays null,
  `find.byType` finds the button, and `tester.tap` presses it.
* The component is **252pt** tall, measured. The gallery specimen gave it **210**, so the control
  hung **42.0pt** below the fold: **6pt of a 48pt button was in the frame.**
* Two copies of one figure had drifted — the golden file had corrected itself to 300, the gallery
  capture had not. **Both now read one constant** (`kErrorStateSpecimenBox` in
  `test/support/golden_harness.dart`) and a census refuses a third copy.
* At 300 the control renders at y **228..276** inside a 0..300 viewport — **24pt of clearance** —
  identically in all four combinations.

**Then capturing it exposed a second defect on the same control, and that one WAS in the product.**
The light image carries **1350 pixels of `#335DA8`** with a white glyph on it. The dark image
carried **zero** pixels of that colour, because `AppColor.themeNavyBlueColor` is a process-global
that the dark theme reassigns: the same two lines of source paint `#2AC3E5` in dark, where a white
glyph measures **2.09:1** — under the **3:1** WCAG 1.4.11 asks of a graphic that conveys meaning,
on the only way out of an error screen. It is the same 2.09:1 `GAP-084` already records for
`CommonButton`. Fixed with `AppButton.labelFor()`, this repository's existing rule, which picks
whichever of white and the app's near-black ink reads better: **8.65:1** in dark. **No fill and no
brand colour moved**, and light is byte-identical — verified, 78 of the 80 images unchanged by that
fix and the 2 that changed are the dark error states.

**What to look for in these four images:** the round retry button is fully visible, with page
showing below it before the amber stale notice begins; its glyph is legible on its own fill in
**dark** as well as light; and the three specimens read as one family.

### 2. `orders-screen` — a defect found while preparing this package and **deliberately not fixed**

**The section heading is flush against the viewport edge, with the first glyph clipped.** Measured
on these very images, all four combinations:

| image | heading accent text | every other element on the screen |
|---|---|---|
| `orders-screen.light-ltr` | starts at **x = 0** | tabs and search box start at x = 20 |
| `orders-screen.dark-ltr` | starts at **x = 0** | x = 20 |
| `orders-screen.light-rtl` | ends at **x = 358** of 359 | x = 339 |
| `orders-screen.dark-rtl` | ends at **x = 358** of 359 | x = 339 |

Open `CONTACT-SHEET-waves-4-5-screens.png` or the four files and look at *"All Orders"* /
*"جميع الطلبات"*: the left stroke of the **A** is cut off by the edge of the surface.
`sectionHeaderWithFilterWidget` carries no horizontal padding of its own and the orders screen's
call site wraps it in `EdgeInsets.only(bottom: 15.h)` only.

**It was left alone on purpose.** It is not the retry control, it is not named by any of the three
rulings this change implements, and a gutter value on a shipped merchant screen is a layout change
that belongs in its own slice with its own before/after captures. `J51`'s own text offers exactly
this handling — *"the specimen constant wants correcting to 300 before any baseline is approved, or
that one image wants excluding from the set you review"*.

**So: do not approve the four `orders-screen` images.** Review the other 76, and let these four come
back with the fix.

---

## The 20 surfaces

Five contact sheets, each showing its surfaces' four combinations side by side with the combination
named under every tile. The individual originals are beside them at full size, 360x800.

| contact sheet | surfaces | images |
|---|---|---|
| `CONTACT-SHEET-wave-1-cards.png` | `customer-card`, `delivery-boy-card` | 8 |
| `CONTACT-SHEET-wave-2-badges.png` | `order-status-badge-column`, `payment-status-badge-column`, `transaction-card` | 12 |
| `CONTACT-SHEET-wave-3a-states-and-controls.png` | `empty-error-stale-column`, `blocking-loader`, `text-field-column`, `button-column`, `app-bar-column`, `search-filter-menu-column` | 24 |
| `CONTACT-SHEET-wave-3b-card-families.png` | `status-pill-pair`, `product-card-grid`, `coupon-card-column`, `setting-card-grid`, `home-stat-tiles-column` | 20 |
| `CONTACT-SHEET-waves-4-5-screens.png` | `customers-screen`, `products-screen`, `orders-screen`, `coupons-screen` | 16 |

A `-column`, `-grid` or `-pair` surface is **one image holding every state that takes a different
code path**, not one widget: the order status badge alone carries nineteen hardcoded colour pairs,
which would be forty separate files as individual chips.

### What to look for, per surface

Six questions apply to every image, and they are the ones an assertion cannot answer:

1. **The Arabic reads as one right-to-left layout**, not an English layout with Arabic words in it —
   icons, chevrons and counts on the leading edge, the whole composition mirrored.
2. **Every label is in the right language.** No raw `snake_case` key, no English left on an Arabic
   screen. Four of this project's measured defects were exactly this and all four were found by
   looking.
3. **Nothing is clipped, ellipsised or flush against an edge.** See `orders-screen` above for what
   this looks like when it goes wrong.
4. **Every glyph is a real glyph**, not an empty box. An empty box means a font did not load.
5. **Both themes are legible** — not merely different. Several of this app's shipped contrast
   defects were fine in one theme and unreadable in the other, which is the usual shape.
6. **No placeholder.** No `--`, no blank row, no invented sample that the product never emits.

And per surface, the thing that is specific to it:

| surface | what is worth your eye |
|---|---|
| `customer-card` | the e-mail and phone read correctly **inside** the Arabic paragraph; the 1px light-mode border is visible (card fill and page are both white, 1.08:1 without it); the card ends and page shows below it. |
| `delivery-boy-card` | the commission figure and the enabled/disabled pill; the same content-height check. |
| `order-status-badge-column` | nineteen colour pairs in one column — read each label against its own fill, in both themes. |
| `payment-status-badge-column` | the same, for payment. Paid / Unpaid must not be the same shape at a glance. |
| `transaction-card` | credit and debit are two rows, one per direction; the type and the status are **Arabic** on the Arabic card (they printed Latin until recently). The Arabic type wording changed in this same change — see `J12` below. |
| **`empty-error-stale-column`** | **the retry control — see §1 above.** |
| `blocking-loader` | a single centred spinner. It rendered **nothing at all** until recently, at four live call sites. |
| `text-field-column` | the focus ring is visible in dark (it measured 1.09:1 once); hint text is readable, not a ghost. |
| `button-column` | the label on each fill, idle **and** loading. The loading spinner fades with the fill, which is a known finding. |
| `app-bar-column` | the back chevron points the right way in Arabic; the title does not collide with the actions. |
| `search-filter-menu-column` | the search row, the filter tabs and the row menu. The filter strip is cut at the right edge — it scrolls horizontally, so a partly visible tab is correct and is not the `orders-screen` defect. The row menu's dots must open on the leading side in RTL. (`GAP-084` reports *"`SearchRowWidget` with no hint renders a completely empty box"*; **that is the GALLERY specimen, not this surface** — this one passes a hint and renders *Search* / بحث. Re-measured on this capture.) |
| `status-pill-pair` | active and inactive must differ. A pill that looks the same either way is the defect. |
| `product-card-grid` | four product branches in the real grid geometry; the stock pill's wording and colour (this changed on this branch); the image placeholder. |
| `coupon-card-column` | the Active and Inactive branches. **Two of `GAP-084`'s residual findings against this surface are STALE and were re-measured on this capture** — say so when you close that row. (a) *"no boundary at all in light mode, 1.00:1, white on white, because its border is two commented-out lines"*: the card now carries a 1px `#CFD9E3` edge, measured at **1.43:1** on the white page — a hairline, but not absent. (b) *"a hand-written '31 Dec 2026' froze an English month into Arabic baselines"*: the Arabic card reads **٣١ ديسمبر ٢٠٢٦**, Arabic-Indic numerals and the Arabic month. The coupon NAME and CODE stay Latin (`Spring Textiles`, `WELCOME`) and that is data, not copy. |
| `setting-card-grid` | the icon tint against each tile. |
| `home-stat-tiles-column` | the permitted tile **and** the refused tile; a refused tile must not look like a zero. |
| `customers-screen` | a whole screen: app bar, search row, list, empty space below. |
| `products-screen` | the same, plus the grid; re-exported here because this branch changed the stock verdict. |
| **`orders-screen`** | **see §2 above — do not approve these four.** |
| `coupons-screen` | the list and the add button; the Arabic app bar title. |

---

## How these were produced, and the evidence that they are reproducible

```
flutter test --tags golden --update-goldens          # exit 0, 80 passed, 80 PNGs written
cp test/golden/goldens/*.png docs/evidence/route-1-baseline-candidates/
bash <the five tool/contact_sheet.py commands recorded in docs/development/LANE-W6-FLUTTER-J51-J50-J12.md>
rm test/golden/goldens/*.png                          # nothing armed, nothing released
```

Flutter **3.47.7** / Dart 3.13.5 — the version `.github/workflows/ci.yml` pins as
`FLUTTER_VERSION`. `pubspec.lock` is byte-identical before and after.

**Captured twice and compared byte for byte: 80 of 80 identical.** So these images are reproducible
rather than incidental, and a later diff means the code changed rather than the machine.

**`test/golden/goldens/` was emptied afterwards, deliberately.** Had the PNGs been left there, this
worktree's own `flutter test` would have begun comparing against them — 80 skips would have become
80 passes and the gate would have read as armed. It is not armed. `.gitignore` is unchanged apart
from a stale figure in its own comment (it said *"the eight captured golden images"*; the set has
been 80 for five waves).

---

## What this package does NOT establish

* **That anyone has looked.** That is the whole of route 1 step 2 and it is yours.
* **That the app works on a device.** These are widget rasters: no OS chrome, no platform text
  stack, no real device pixel ratio. `flutter doctor`, run here on 2026-12-02, reports
  **`[✗] Android toolchain — Unable to locate Android SDK`** and **`[✗] Linux toolchain — GTK 3.0
  development libraries are required`**, so neither desktop target can be built in this container.
  (`docs/evidence/RENDER-CLAIM-REFUTATION-2026-12-02.md` additionally records that any web compile
  fails inside `firebase_messaging_web` and that no emulator source is available — measured there,
  not re-measured here.)
* **That the 76 images outside §1 and §2 are correct.** Nothing in this change asserts that. They
  are current and reproducible; whether they are *right* is the question being put to you.

## Superseded, so nobody reviews a stale set

`docs/evidence/route-1-candidates/` (8 images) and `docs/evidence/route-1-screen-candidates/`
(16) are earlier, partial packages. Their READMEs carry real findings and stay. For REVIEW they are
superseded by this directory, and one of them is measurably stale: `orders-screen` differs from the
current code by **31.3%** of its pixels and `products-screen` by **15.3%**, in all four combinations
each, because this branch changed those two screens after they were exported. Reviewing those eight
would be approving pictures the app no longer draws.

`docs/evidence/route-1-slice-surfaces/` is a different thing — two slice surfaces that are not
golden surfaces at all — and is untouched by this package.

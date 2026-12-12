# "No Flutter screen has ever been rendered" — refuted, measured, with the half that still stands

**Date** 2026-12-02 · **Repo** `StoreSyria_app98`, branch `claude/wip2-flutter`
· **SDK** Flutter 3.47.7 / **Dart 3.13.5** (`/opt/flutter-sdk/flutter`)
· **Rows** `P02-K15`, `P02-XC-02` (`GAP-066`), `P2.5-I-02` (`GAP-084`)

Two rows in `MASTER-PLAN-REQUIREMENT-TRACEABILITY.md` carry a clause that is **false as written**:

* `P02-K15` — *"No screen of this app has ever been rendered and seen, by anyone or anything in
  these containers."*
* `P02-XC-02` — *"No Flutter screen has ever been rendered."* and *"no screen of the shipped admin
  app has been rendered in these containers"*.

The **"and seen"** half of `P02-K15` is true and stays. The **"rendered"** half is not. This file
separates the two by measurement, because they have different owners: rendering is engineering's and
is done; *seeing* is the owner's review step, and a device frame is an environment that does not
exist here.

---

## 1. What was executed, and what it produced

```bash
export PATH=/opt/flutter-sdk/flutter/bin:$PATH
CAP=$(mktemp -d)
SS_CAPTURE_DIR="$CAP" flutter test test/screens/        # exit 0 — 422 passed
ls "$CAP" | wc -l                                       # 352
file "$CAP"/*.png | sed -E 's/.*PNG image data, ([0-9]+ x [0-9]+).*/\1/' | sort | uniq -c
#   296 360 x 800
#    56 768 x 1024
```

| | |
|---|---|
| surfaces rendered | **88** |
| images written | **352** = 88 x 4 configurations |
| configurations | `en_ltr_light`, `en_ltr_dark`, `ar_rtl_light`, `ar_rtl_dark` |
| viewports | **296** at 360x800 (phone), **56** at 768x1024 (tablet, 14 surfaces) |
| format | PNG, 8-bit RGBA, non-interlaced |
| surfaces with all four configurations present | **88 of 88** |
| surfaces whose four images are all byte-distinct | **84 of 88** |

Of the 88, counted rather than estimated: **32** are `flutter-component-*` galleries (four of them
the toast variants), **10** are `flutter-sheet-*` bottom-sheet editors, **6** are
`flutter-shell-*` navigation shells, and the remaining **40** are whole merchant surfaces — home,
orders, orders-list, order detail, order detail with a fulfilment stamp, products, products-list,
product detail, product editor, add-rating, customers, customers-list, customer detail, coupons,
coupons-list, coupon detail, create order, categories, categories-list, delivery men,
delivery-men-list, wallet, statistics, statistics charts, my plan, profile, login, welcome,
onboarding, app settings, store settings hub, store info, email settings, language and currency,
payment methods, loyalty, tax list, shipping list, notifications and the more-grid.

So the figure the two rows need is not "four screens": **88 surfaces, 352 images, one command.**

### The four byte-identical pairs are explained, not waved away

`flutter-component-loader` and `flutter-component-loader-tablet` render identically in `ar_rtl` and
`en_ltr` at each brightness. Both are `SizedBox(height: 120, child: LoadingWidget())` — a bare
spinner with no text and no directional content, so an identical LTR and RTL raster is the correct
result. It is worth naming because this project has shipped "four configurations" whose LTR and RTL
images were byte-identical *wrongly* before now
(`RESUME-POINT-2026-10-27.md`); the other **84** surfaces differ in all four, which is the
measurement that says the configurations really took.

### The glyphs are real

`pumpScreen` **fails by name** if `initScreenHarness` has not run, with the reason in the failure
text: without `loadAppFonts()` the test engine paints Ahem, a blank-box placeholder, and *"every
glyph will render as the test font's filled box"*. All seven of the app's fonts are registered from
`assets/fonts/` before any capture. The Arabic images therefore carry shaped Arabic text, which is
also why they differ byte for byte from their English counterparts.

---

## 2. What this does NOT establish — three separate things, none of them engineering's to close

1. **Nobody has looked.** The 352 images above were written to a scratch directory and deleted.
   That is deliberate: releasing a reviewed baseline is `P2.5-I-02` route 1 **step 2**, an owner
   action, and a baseline generated and committed by the same agent that wrote the test records
   whatever the code did, defect included, and then asserts it for ever. `test/golden/goldens/`
   holds a README and **no images**, and `golden_infrastructure_test` reports
   *"0 of 20 surfaces have a reviewed baseline set (0 of 80 images)"* on every run.
   **What IS already committed for review**, by earlier waves on this branch, is
   **32 candidate images of 8 surfaces, plus 3 contact sheets** — `route-1-screen-candidates/`
   (16 images: customers, products, orders and coupons screens, each x 4),
   `route-1-slice-surfaces/` (8: the order-detail fulfilment stamp and the orders-list source
   chip) and `route-1-candidates/` (8: the customer and delivery-boy cards). All labelled
   candidates; none is compared against on any push, and `.gitignore`'s golden rule is untouched.
2. **This is a widget raster, not a device frame.** Measured today: `flutter doctor` reports
   **Android toolchain ✗ (no Android SDK)** and **Linux toolchain ✗ (GTK 3.0 development libraries
   required)**; `flutter emulators` → *"Unable to find any emulator sources"*; `adb`, `avdmanager`,
   `sdkmanager` and `emulator` are not on `PATH` and no Android SDK directory exists.
   `flutter devices` lists **two** — `Linux (desktop)` and `Chrome (web)` — and both are closed:
   Linux by the absent GTK dev libraries (a system-package install, not an app change) and Chrome by
   B4 below. So a widget-harness capture has no OS chrome, no platform text stack and no real device
   pixel ratio, and none of the above claims it does.
3. **One merchant surface cannot be photographed at all, and it is the invoice viewer.**
   `invoice_viewer_capture_test.dart` drives `InvoicePdfViewScreen` in all four combinations and
   deliberately takes no picture: `PdfPreview` rasterises through the `printing` plugin's platform
   channel, which a widget test does not provide, so the body stays a shimmer and the whole screen
   holds **two** `Text` widgets. A capture of that is a picture of a placeholder. That surface is
   genuinely blocked on a device. It is now the only declared exception in
   `test/screens/capture_coverage_census_test.dart`, added with this file.

---

## 3. B4, refined by measurement: it is not a `--release` problem

`P02-K15` and `P02-XC-02` both state the blocker as *"`flutter build web --release` fails inside
`firebase_messaging_web 3.5.18` under Dart 3.13.7"*. Two corrections, both executed here.

**The Dart version is 3.13.5**, not 3.13.7 — `flutter --version` → `Tools • Dart 3.13.5 • DevTools
2.60.0`.

**And it is not release-specific.** `flutter build web --debug` → **exit 1 after 110.9 s**, same
plugin, and the log names two incompatibilities the existing record does not:

```
package:firebase_messaging_web/firebase_messaging_web.dart 7:1  - dart:html unsupported (0)
package:firebase_messaging_web/src/interop/messaging.dart 11:1  - package:js/js.dart unsupported (14)
package:firebase_messaging_web/src/interop/messaging_interop.dart 12:1 - package:js/js.dart unsupported (14)
Target dart2js failed: ...
  messaging_interop.dart:18:10: Error: Type 'PromiseJsImpl' not found.   (x3)
```

`grep -cE "^lib/"` over the whole failure log → **0**: no file of this app is implicated, which
confirms the earlier finding rather than restating it. So the honest wording is *"any web compile
fails"*, and the cause is two layers — the missing js-interop helpers already recorded in
`MOBILE-BUILD-2026-11-30.md` §B2, **plus** `dart:html` and `package:js`, both of which the current
web compiler refuses outright.

**Nothing was changed to get past it, and nothing can be from this lane:** the fix is a version bump
in `pubspec.yaml`/`pubspec.lock`, which are frozen. B4 stays escalated and stays a dependency
decision.

---

## 4. What should change in the Laravel repo's rows

This branch cannot edit `MASTER-PLAN-REQUIREMENT-TRACEABILITY.md`. Recommended, as replacements for
the specific sentences quoted at the top:

* **`P02-K15` — Gap.** Replace *"No screen of this app has ever been rendered and seen, by anyone or
  anything in these containers"* with: *"88 surfaces render to PNG in all four configurations
  (`SS_CAPTURE_DIR=<dir> flutter test test/screens/`, 352 images, 2026-12-02) — so PIXELS ARE
  PRODUCED. What is missing is (a) a human review of them, which is `P2.5-I-02` route 1 step 2, and
  (b) a device frame, which `flutter doctor` measures as absent in both available targets."*
* **`P02-K15` — Responsible / Next action.** *"Obtain a device, emulator or a working web build"*
  remains correct for a DEVICE claim and should say so explicitly, so it is not read as covering the
  render claim it no longer covers.
* **`P02-XC-02` — Actual behaviour.** *"No Flutter screen has ever been rendered"* is false; replace
  with the 88/352 figure and the note that **32 candidate images of 8 surfaces** are already
  committed under `docs/evidence/route-1-*/` awaiting review.
* **Both rows — B4 wording.** *"`flutter build web --release` fails … under Dart 3.13.7"* →
  *"any web compile fails (measured `--debug` too) … under Dart 3.13.5"*, with `dart:html` and
  `package:js` added to the cause.

Each of those is a measurement from this file; none of them claims a human has looked, and none
claims a device.

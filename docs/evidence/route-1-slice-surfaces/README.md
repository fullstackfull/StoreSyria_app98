# The two surfaces this lane built, rendered — candidates, not baselines

**Eight images, two merchant screens, all four combinations.** Captured 2026-12-01 on
Flutter 3.47.7 / Dart 3.13.5 from branch `wkf/fl1`.

**Nothing here is compared against on any push.** These are route-1 *candidates*, like the two
directories beside them: a candidate becomes a baseline only when a person has looked at it and
copied it into `test/golden/goldens/`. `.gitignore` is untouched and no test reads this directory.

`CONTACT-SHEET.png` is all eight at a glance, built by `tool/contact_sheet.py` so it can be
regenerated rather than re-made by hand. The originals are beside it at full size.

| file | surface | language | direction | theme |
|---|---|---|---|---|
| `orders-screen-source-chip.light-ltr.png` | Orders list, with the order-source chip | English | LTR | Light |
| `orders-screen-source-chip.light-rtl.png` | Orders list, with the order-source chip | العربية | RTL | Light |
| `orders-screen-source-chip.dark-ltr.png` | Orders list, with the order-source chip | English | LTR | Dark |
| `orders-screen-source-chip.dark-rtl.png` | Orders list, with the order-source chip | العربية | RTL | Dark |
| `order-detail-fulfilment-packed.light-ltr.png` | Order detail, packed fulfilment stage | English | LTR | Light |
| `order-detail-fulfilment-packed.light-rtl.png` | Order detail, packed fulfilment stage | العربية | RTL | Light |
| `order-detail-fulfilment-packed.dark-ltr.png` | Order detail, packed fulfilment stage | English | LTR | Dark |
| `order-detail-fulfilment-packed.dark-rtl.png` | Order detail, packed fulfilment stage | العربية | RTL | Dark |

Sources: `lib/view/screen/order_screen/order_screen.dart`,
`lib/view/screen/order_screen/order_detail_screen.dart`. Produced by
`SS_CAPTURE_DIR=<dir> flutter test test/screens/order_list_source_chip_test.dart
test/screens/order_fulfilment_stamp_test.dart` — the capture calls return null and write nothing
when that variable is unset, so an ordinary `flutter test` is unchanged by them.

---

## Why these two screens, when four list screens were already captured

`docs/evidence/route-1-screen-candidates/` holds `orders-screen.*.png` in all four combinations —
**but they were captured from `orderListPage()`, whose rows carry no `order_source`**, so the chip
this lane added appears in none of them. A capture of the same widget tree with the key present is
a different picture, and it is the only one that can show the thing that was built.

The **order detail screen is in no candidate set at all**. So ORD-008's read limb — the picked and
packed stamps, whose Arabic-Indic digits were measured rather than assumed when the test for them
was written — had never been looked at as pixels by anybody until these four images.

## What they show, read off the images themselves

The orders list carries **three** rows and **two** chips: `SS-2001` reads *Point of sale* /
*نقطة البيع*, `SS-2002` reads *Entered manually* / *مُدخَل يدوياً*, and **`SS-2003` carries no
`order_source` key and draws nothing at all** — no chip, no line, no spacing. That absence is the
design (the server defines no `SOURCE_UNKNOWN`; an order with no source predates the column), and
it is visible here rather than merely asserted.

The order detail tile reads *Fulfilment stage / Packed / Picked: 28-11-2026 09:15 AM / Packed:
29-11-2026 02:40 PM*, and in Arabic *مرحلة التجهيز / تم التغليف / تم التجهيز: ٢٠٢٦-١١-٢٨ ٠٩:١٥ ص*
— **Arabic-Indic digits and ص for AM**, which is the locale-aware formatting path the test asserts
and the raw wire value `2026-11-28 09:15:00` never appearing.

## The captures were checked for being real, because a blank one reads clean

`kCaptureBoundaryKey`'s own note records 20 captures that were a single flat colour across all
288,000 pixels while the tests that took them passed, and a uniform 360x800 PNG still encodes to
about 2.9 KB — so file size is not the instrument. Measured on these eight:

- 360x800 each, **2,233–2,482 distinct colours**, most-common colour only **31%–52%** of pixels;
- light vs dark differ by a mean absolute **188–206** per channel, and LTR vs RTL by **6–13** —
  which is the right shape: the same layout mirrored with different glyphs, not four photographs
  of the same thing.

## WHAT THIS EVIDENCE IS NOT

**It is not device verification and must not be read as any.** `P02-K15` admits three ways to claim
visual verification — *a device, an emulator, or a working web build* — and **these images are none
of the three**. They are real rasterisation by Flutter's own engine through
`RenderRepaintBoundary.toImage` in the test binding: real layout, real paint, real text shaping,
real theme. What they cannot tell you is anything a real Android device decides: platform fonts and
font fallback, platform scrolling and overscroll, the system keyboard, display density, and any
branch behind `Platform.isAndroid`.

All three of `P02-K15`'s own routes were tried and all three are closed in this container, each by
measurement rather than assumption:

| route | state | measured |
|---|---|---|
| device | none available | — |
| emulator | **impossible here** | `/dev/kvm` does not exist (checked three times, 2026-11-30 and twice 2026-12-01) |
| web build | **impossible at this dependency set** | `flutter build web` exits 1 — see `../MOBILE-BUILD-2026-11-30.md` §3 and its 2026-12-01 appendix |

The images are also **pixelRatio 1**, i.e. 360x800 — `captureScreen` is shared by 23 test files and
by the golden comparisons, so raising it would invalidate every committed baseline and was not
done. A reviewer looking for fine type detail should know that before judging a glyph.

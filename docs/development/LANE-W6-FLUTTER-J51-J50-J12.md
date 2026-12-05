# Lane W6 (Flutter) — owner decisions `J51`, `J50`/`I11` and `J12`

**Branch** `claude/w6-flutter`, based on `88b008f` · **Date** 2026-12-02 ·
**SDK** Flutter 3.47.7 / Dart 3.13.5 (`/opt/flutter-sdk/flutter`), the version
`.github/workflows/ci.yml` pins as `FLUTTER_VERSION`.

**This lane implemented development and test work only.** No production access, no migration, no
deployment, no merge into `main`. Nothing here claims human acceptance, and nothing here releases a
golden baseline.

---

## The three rulings, and what each one turned into

### `J51` — *"Prepare corrected Flutter golden baselines for actual human review. Correct the clipped retry control first. Do not fabricate acceptance or release unreviewed baselines."*

**The ruling has an order in it and the order was kept.** The control was corrected, the baselines
were regenerated afterwards, and they are handed over as candidates.

**What the defect actually was.** `ErrorState` is a `CustomScrollView` with
`SliverFillRemaining(hasScrollBody: false)`, so a bounded box shorter than its content neither
clips nor throws — it **scrolls**, and the retry `IconButton` goes below the fold. Measured in all
four combinations, identical in each:

| specimen box | control rect | viewport | below the fold | scroll extent |
|---|---|---|---|---|
| 190 | y 204..252 | 0..190 | **62.0pt** | 62.0 |
| **210** (the gallery's) | y 204..252 | 0..210 | **42.0pt** | 42.0 |
| 240 | y 204..252 | 0..240 | **12.0pt** | 12.0 |
| 260 | y 208..256 | 0..260 | 0 | 0 |
| **300** (now shared) | y 228..276 | 0..300 | 0, with **24pt clearance** | 0 |

The component's intrinsic height is **252pt** — the golden file's own estimate said "roughly 270".
At 210, **6pt of a 48pt button** was in the frame, which is the "blue crescent" its first capture
recorded. The tap target measures **48.0 x 48.0**, above the approved 44pt floor, in all four.

**It was a defect of an EVIDENCE SPECIMEN, not of the product.** The live call sites pass
`MediaQuery.of(context).size.height * .5` and `* .6`. What was wrong was one figure held in two
copies: `shared_states_golden_test.dart` had corrected itself to 300 and
`component_gallery_capture_test.dart` was still passing 210, and the stale copy is the one that
wrote the evidence. **Both now read `kErrorStateSpecimenBox` in `test/support/golden_harness.dart`**
and a census refuses a third copy anywhere under `test/`.

**And regenerating it exposed a second defect on the same control, which WAS in the product.**
Reading the pixels of the corrected capture: the light image carries **1350 px of `#335DA8`** with a
white glyph; the dark image carried **zero** px of that colour. `AppColor.themeNavyBlueColor` is a
process-global that `AppDarkTheme.darkColor()` reassigns, so the same two source lines paint
`#2AC3E5` in dark — where a white glyph measures **2.09:1**, under WCAG 1.4.11's 3:1 for a graphic
that conveys meaning, on the only control that gets a merchant out of an error screen. The same
2.09:1 `GAP-084` records for `CommonButton`.

Repaired with `AppButton.labelFor()`, which already exists in this codebase and is already used at
other call sites: it returns whichever of white and the app's near-black ink contrasts better with
the fill. **8.65:1** in dark. **No fill and no brand colour moved** — the palette decision bundled
for the owner with `GAP-269`/`271`/`272` was deliberately not taken. Verified by re-capture: of the
80 images, **78 are byte-identical** and the 2 that changed are the dark error states.

**Files:** `lib/view/widget/error_empty_state.dart`, `test/support/golden_harness.dart`,
`test/golden/shared_states_golden_test.dart`, `test/screens/component_gallery_capture_test.dart`,
`test/a11y/error_state_retry_control_fit_test.dart` (new, 18 cases).

### `J50` / `I11` — *"Payment gateway credential configuration remains web-only… Remove demonstrably dead commented files only after verifying zero live references. Preserve all approved non-credential Flutter functionality."*

Six files removed — **815 lines, 100% commented, 0 live**, measured file by file. The verification
is recorded in §"What was searched" below. The guard those files were carrying is replaced by
`test/security/flutter_gateway_credential_surface_test.dart`, which is aimed at the capability
rather than at three filenames.

### `J12` — *"Unify wording on the approved web terminology."*

Seven Arabic values in `lib/translations/ar.dart` re-worded onto `resources/lang/ar.json`'s wording,
read by key. Two keys deliberately unchanged because the web has no Arabic for them. English
untouched. Pinned in both directions by
`test/translations/wallet_type_terminology_matches_web_test.dart`.

---

## What was searched, to prove six files dead before deleting them

Every search was over **tracked files only** (`git grep -I`), across the whole repository — `lib/`,
`test/`, `android/`, `ios/`, `web/`, `macos/`, `linux/`, `windows/`, `assets/`, `.github/`, `tool/`,
`docs/`, `pubspec.yaml` and `pubspec.lock`.

| what was searched for | hits outside the six files themselves |
|---|---|
| the six basenames — `cod_screen`, `stripe_screen`, `bank_transfer_screen`, `cod_controller`, `stripe_controller`, `bank_transfer_controller` | **4**, all in tests: three classification-map keys in `test/ui/screen_state_census_test.dart` and one prose line in `test/a11y/keyboard_and_large_text_scroll_test.dart`. **Zero in `lib/`.** |
| the six class names declared inside them — `CODScreen`, `StripeScreen`, `BankTransferScreen`, `CodController`, `StripeController`, `BankTransferController` (whole-word, `git grep -w`) | **0** |
| the same six names and basenames, **case-insensitively**, across the whole tree | the same 4 test hits, nothing else |
| `lib/routes/routes.dart` (the only route table) | **0** — no gateway route exists; the only payment-shaped entry is `paymentHistory = '/payHistory'` |
| the live `payment_setting_screen.dart` beside them, for navigation into them | **0** — no `Get.to`, no `Navigator`, no reference of any kind |
| generated code (`*.g.dart`), asset manifests, `pubspec.yaml`, `pubspec.lock`, every platform folder | **0** |
| each file's own live-statement count (`codeOnly()`, which blanks comments **and** string literals) | `bank_transfer_controller` 94 lines / **0** live · `cod_controller` 129 / **0** · `stripe_controller` 112 / **0** · `bank_transfer_screen` 152 / **0** · `cod_screen` 159 / **0** · `stripe_screen` 169 / **0** — **815 / 0** |

**What was NOT removed, and why it is reported rather than swept.** The ruling's permission is for
*"demonstrably dead commented **files**"*. Commented-out FRAGMENTS inside live files were left alone:
six endpoint declarations in `lib/utils/base_api.dart` (`getCodPaymentUrl`, `codPaymentUrl`,
`getBankPaymentUrl`, `bankPaymentUrl`, `getStripePaymentUrl`, `stripePaymentUrl`) and three
commented getters in `lib/config/repository/payment_setting_repository.dart`. They are now the
*subject* of the new guard rather than something to delete, which keeps this lane inside the
permission it was given — but 815 lines were removed partly because they "read as a promise", and
the same argument applies to these nine lines. **It is the integrator's call whether a follow-up
slice removes them; this lane did not extend its own permission.**

---

## The replacement ratchet, and the mutations that prove it has teeth

Deleting the three screens removed a real guard: `screen_state_census_test.dart` classified each
`ScreenKind.dead` and tied that to the bytes in both directions, so *"the moment one of them has a
live statement this classification fails"*. `test/security/flutter_gateway_credential_surface_test.dart`
replaces it, framed as a **safe set** rather than a list of forbidden names:

1. the two payment-settings directories hold **exactly** `payment_setting_screen.dart` and
   `payment_setting_controller.dart` — a revived editor under any filename fails;
2. both of those are **LIVE**, not themselves commented out (the half that would otherwise be
   satisfied by deleting the feature, which `J50` forbids: *"preserve all approved non-credential
   Flutter functionality"*);
3. every request on the payment-settings path is a **read** — `getRequest` is the only permitted
   verb, so a verb nobody has thought of fails too;
4. the API class declares **no live gateway-credential endpoint** — and because
   `endpoint_call_site_census_test.dart` already proves every request path comes from an `API.`
   field, that one check covers every file at once.

**Proved by mutation, both restored afterwards:**

| mutation | result |
|---|---|
| uncomment `static String codPaymentUrl = '/cod-payment';` in `base_api.dart` | **RED** — *"these gateway-credential endpoints are declared live in lib/utils/base_api.dart: codPaymentUrl"* |
| add a `saveCodPaymentData` with `NetworkHttps.postRequest` to the repository | **RED** — *"the payment-settings repository performs post — a WRITE"* |
| restore the six files | **RED** — both directory-set cases |

`ScreenKind.dead` is **kept** with its count asserted at **0**, so the ratchet now refuses a
100%-commented screen arriving under any name, classified as anything.

---

## `J12` — the exact wording change

Source: `syriastore98:resources/lang/ar.json`, read by key on 2026-12-02. **Seven values moved; the
owner package's summary said "four".**

| key | web key | app before | app now |
|---|---|---|---|
| `order_paid` | `"Order Paid"` | دفع طلب | **تم دفع الطلب** |
| `order_payment_reversed` | `"Order Payment Reversed"` | إلغاء دفع طلب | **تم عكس دفعة الطلب** |
| `order_cancelled` | `"Order Cancelled"` | إلغاء طلب | **تم إلغاء الطلب** |
| `order_refunded` | `"Order Refunded"` | استرجاع طلب | **تم استرداد الطلب** |
| `withdrawal_refund` | `"Withdrawal Refund"` | استرجاع سحب | **استرداد السحب** |
| `withdrawal_paid` | `"Withdrawal Paid"` | دفع سحب | **تم دفع السحب** |
| `refund` | `"Refund"` | استرجاع | **استرداد** |
| `withdrawal_request` | `"Withdrawal Request"` | طلب سحب | unchanged — already agreed |
| `sale` | `"Sale"` | بيع | unchanged — already agreed |
| `adjustment` | `"Adjustment"` | تسوية | unchanged — already agreed |
| `manual_deposit` | **absent from `ar.json`** | إيداع يدوي | **unchanged on purpose** |
| `manual_withdrawal` | **absent from `ar.json`** | سحب يدوي | **unchanged on purpose** |

The change is one of **register**, not of translation: the web spells a wallet transaction as a
completed action, which is the correct form for a ledger row, and uses استرداد throughout where
this app used استرجاع. After the sweep, **استرجاع appears in zero values** of the Arabic map —
asserted against the runtime map, not the source, so prose about the old word cannot satisfy it.

English is unchanged and that is asserted: the app's English for all twelve already matches the
web's own keys byte for byte.

---

## Open: `J360`, an owner question this lane raises and did not answer

### `J360` — the three wallet STATUS values diverge from the web too, and re-wording them touches every order surface

`J12` names the wallet transaction **types** and those are now unified. The **status** values on the
same card diverge as well, measured 2026-12-02:

| key | app | web `ar.json` |
|---|---|---|
| `pending` | قيد الانتظار | **معلق** |
| `completed` | مكتمل | مكتمل — agrees |
| `cancelled` | ملغى | **تم إلغاؤه** |

**Why this is a decision and not a sweep.** `pending` and `cancelled` are not wallet-specific keys:
they are read across the app's order surfaces — status pills, filter chips, detail screens. Unifying
them re-words a shipped, user-visible label on **every order screen** of a released client, which is
a materially wider blast radius than the twelve wallet values `J12` was answered against, and that
width was not in front of the owner when `J12` was ruled on. `J12`'s own cost note — *"it needs a
coordinated Flutter release with Arabic captures"* — applies with more force here.

**Options.** (a) Unify now, on the web wording, accepting that every order surface in the app
re-words. (b) Unify only the wallet card's rendering of them, leaving the shared keys alone — which
means two Arabic words for one state inside one app, the exact condition `J12` was raised to end.
(c) Leave as is and record the divergence as accepted.

**Recommendation: (a)**, for `J12`'s own reason — the cost rises with every release, and two of the
three words already agree, so the change is two values. But it should be its own slice with
before/after Arabic captures of the order list, the order detail and the filter chips, because
unlike the twelve above it is not confined to one card. **This lane did not do it**, and it is
explicitly **not** a deferral grounded in an engineering recommendation of "none": it is a question
with a recommended answer awaiting the owner.

---

## Also found, reported, and deliberately NOT fixed

1. **`orders-screen`: the section heading is flush against the viewport edge and the first glyph is
   clipped.** Measured on the review capture, all four combinations: the accent heading starts at
   **x = 0** in LTR and ends at **x = 358 of 359** in RTL, while every other element on the screen
   starts at x = 20 / ends at x = 339. `sectionHeaderWithFilterWidget`
   (`lib/view/new_widgets/date_filter.dart`) carries no horizontal padding of its own and the orders
   screen's call site wraps it in `EdgeInsets.only(bottom: 15.h)` only. **Not fixed**: it is not the
   retry control, no ruling here names it, and a gutter on a shipped merchant screen belongs in a
   slice with its own captures. **The four `orders-screen` images must not be approved** and the
   review README says so at the top.
2. **Three of `GAP-084`'s residual findings are stale** and were re-measured on this capture — the
   coupon card's *"no boundary at all in light mode, 1.00:1"* (it now carries a 1px `#CFD9E3` edge at
   **1.43:1**), the *"hand-written '31 Dec 2026' froze an English month into Arabic baselines"* (the
   Arabic card reads **٣١ ديسمبر ٢٠٢٦**), and *"`SearchRowWidget` with no hint renders a completely
   empty box"* (true of the gallery specimen, not of the golden surface, which passes a hint).
3. **Eight of the sixteen images in `route-1-screen-candidates/` are stale** — `orders-screen` by
   **31.26–31.82%** of pixels and `products-screen` by **15.02–15.49%**, in all four combinations
   each. Both READMEs now say so.

---

## How the review package was produced

```bash
export PATH=/opt/flutter-sdk/flutter/bin:$PATH
flutter test --tags golden --update-goldens            # exit 0, 80 passed, 80 PNGs
cp test/golden/goldens/*.png docs/evidence/route-1-baseline-candidates/

D=docs/evidence/route-1-baseline-candidates
NOTE="Flutter 3.47.7 - flutter test --tags golden --update-goldens - captured twice, byte-identical"
NOTE2="CANDIDATES awaiting owner review (J51). Nothing here is compared against on any push."

python3 tool/contact_sheet.py --images-dir "$D" --out "$D/CONTACT-SHEET-wave-1-cards.png" \
  --note "$NOTE" --note "$NOTE2" \
  --surface "customer-card|Customer card|lib/view/new_widgets/customer_widget.dart" \
  --surface "delivery-boy-card|Delivery-man card|lib/view/new_widgets/delivery_boy_widget.dart"

python3 tool/contact_sheet.py --images-dir "$D" --out "$D/CONTACT-SHEET-wave-2-badges.png" \
  --note "$NOTE" --note "$NOTE2" \
  --surface "order-status-badge-column|Order status badge, every value|lib/view/new_widgets/order_status_badge.dart" \
  --surface "payment-status-badge-column|Payment status badge, every value|lib/view/new_widgets/order_status_badge.dart" \
  --surface "transaction-card|Wallet transaction card, credit and debit|lib/view/new_widgets/transactions_widget.dart"

python3 tool/contact_sheet.py --images-dir "$D" --out "$D/CONTACT-SHEET-wave-3a-states-and-controls.png" \
  --note "$NOTE" --note "$NOTE2" \
  --surface "empty-error-stale-column|Empty / error / stale states (the J51 correction)|lib/view/widget/error_empty_state.dart" \
  --surface "blocking-loader|Blocking loader|lib/view/widget/loading_widget.dart" \
  --surface "text-field-column|Shared text field|lib/view/new_widgets/app_txt_field.dart" \
  --surface "button-column|Shared buttons|lib/view/widget/common_button.dart" \
  --surface "app-bar-column|Shared app bar|lib/view/widget/common_appbar_widget.dart" \
  --surface "search-filter-menu-column|Search, filter tabs and row menu|lib/view/new_widgets/search_widget.dart"

python3 tool/contact_sheet.py --images-dir "$D" --out "$D/CONTACT-SHEET-wave-3b-card-families.png" \
  --note "$NOTE" --note "$NOTE2" \
  --surface "status-pill-pair|Status pill, active and inactive|lib/view/new_widgets/status_pill.dart" \
  --surface "product-card-grid|Product card in its real grid geometry|lib/view/screen/product_screen/product_widget.dart" \
  --surface "coupon-card-column|Coupon card|lib/view/new_widgets/coupon_widget.dart" \
  --surface "setting-card-grid|Settings card grid|lib/view/new_widgets/settings_card.dart" \
  --surface "home-stat-tiles-column|Home stat tiles, permitted and refused|lib/view/screen/home_screen/home_screen_widget.dart"

python3 tool/contact_sheet.py --images-dir "$D" --out "$D/CONTACT-SHEET-waves-4-5-screens.png" \
  --note "$NOTE" --note "$NOTE2" \
  --surface "customers-screen|Customers screen|lib/view/screen/customers/customer_screen.dart" \
  --surface "products-screen|Products screen|lib/view/screen/product_screen/products_screen.dart" \
  --surface "orders-screen|Orders screen|lib/view/screen/order_screen/order_screen.dart" \
  --surface "coupons-screen|Coupons screen|lib/view/screen/coupon_screen/coupon_screen.dart"

rm test/golden/goldens/*.png     # nothing armed, nothing released
```

**`test/golden/goldens/` was emptied afterwards on purpose.** Leaving the PNGs there would have made
this worktree's own `flutter test` compare against them — 80 skips would have become 80 passes and
the gate would have read as armed when no human had looked. The directory holds its README and no
image, exactly as before this change, and `.gitignore`'s rule is unchanged apart from a stale figure
in its own comment.

Captured **twice** and compared byte for byte: **80 of 80 identical**.

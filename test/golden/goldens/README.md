# Golden baselines — reviewed by a human, then committed. Never by the agent that wrote the test.

**This directory is empty of images on purpose.** The **80** PNG files you may see beside this README
in a working tree are **generated output**, not committed baselines.

Route 1 of the Flutter rendering-evidence blocker
(`docs/PHASE-2.5-FLUTTER-RENDERING-EVIDENCE-BLOCKER-AR.md` §3) is three steps, and only the first is
automated:

1. **Capture.** The `goldens (capture for human review)` job in `.github/workflows/ci.yml` —
   `workflow_dispatch` only — runs `flutter test --tags golden --update-goldens` and uploads the
   PNGs as an artifact.
2. **Review.** A person downloads that artifact and **looks at every image**, in both themes and
   both directions, then commits the ones that are correct **into this directory**.
3. **Compare.** From then on the ordinary blocking `flutter test` compares pixels on every push,
   because each golden case stops skipping the moment its own baseline file exists
   (`test/support/golden_harness.dart::goldenReady`).

**Why step 2 cannot be skipped.** A baseline generated and committed by the same automation that
wrote the test records whatever the code drew — a defect included — and then asserts it for ever.
The first capture in this repository is the proof: it came back with the customer card's three
info-row icons drawn as **empty squares**, because `flutter test` does not load MaterialIcons unless
something asks it to. Committing that capture unreviewed would have frozen a missing glyph into all
eight images. It was found by *looking*, not by the capture exiting 0.

**Do not commit an image you have not looked at.**

`test/golden/golden_infrastructure_test.dart` guards this directory: it fails if a surface is only
**partly** captured (three correct pictures out of four read as coverage and are not — the direction
defect these goldens exist to catch lived in exactly one of the four combinations), and it prints
how many of the expected baselines are present on every run, so an empty directory is visible in the
test output rather than hidden behind skip lines.

## Expected set: **20 surfaces × 4 combinations = 80 images**

Four combinations each, named `<surface>.<light|dark>-<ltr|rtl>.png`. The set is
`kGoldenSurfaces` in `../golden_infrastructure_test.dart`, which is asserted against the golden
test sources in both directions -- and against this table, so the three cannot drift apart. **The
figure a reviewer plans around is 80, not 8**: this table named only the first two surfaces for
five waves after the other eighteen started rendering, which would have let a reviewer stop after
the eight they were promised and ship the other seventy-two unreviewed.

| wave | surfaces |
|---|---|
| 1 | `customer-card`, `delivery-boy-card` |
| 2 | `order-status-badge-column`, `payment-status-badge-column`, `transaction-card` |
| 3 | `empty-error-stale-column`, `blocking-loader`, `text-field-column`, `button-column`, `app-bar-column`, `search-filter-menu-column`, `status-pill-pair`, `product-card-grid`, `coupon-card-column`, `setting-card-grid`, `home-stat-tiles-column` |
| 4 | `customers-screen`, `products-screen` |
| 5 | `orders-screen`, `coupons-screen` |

A `-column`, `-grid` or `-pair` surface is **one image showing every state that takes a different
code path**, not one widget: the status badge alone carries nineteen hardcoded colour pairs, which
would be forty files as individual chips. Waves 4 and 5 are whole merchant screens pumped through
`screen_harness.dart` -- real controller, stubbed network, app bar, search row and list -- because
a component baseline cannot see a card that stretches to fill an unbounded main axis, and a screen
baseline beside it can.

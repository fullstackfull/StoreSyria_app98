# `SAAS-001` — the subscription section on the plan screen

Eight captures, produced by `test/screens/my_plan_capture_test.dart` with `SS_CAPTURE_DIR` set, and
**inspected one by one by the lane that produced them**. No human linguistic or visual acceptance
is claimed for any of them.

| file | what it shows |
|---|---|
| `flutter-plan-subscription_{en_ltr,ar_rtl}_{light,dark}.png` | a merchant on a trial whose plan-change request is awaiting approval: the `Subscription` / `الاشتراك` heading, the trial end date, and the pending-change row |
| `flutter-plan-no-subscription_{en_ltr,ar_rtl}_{light,dark}.png` | a settled paid plan: **no heading and no card**, `Plan Details` running straight into `Features` |

## What to look at, and why each was photographed

- **The absent case is the half that needed proving.** The section is gated on
  `is_trial_plan || has_requested_plan`, two booleans the server computes. An empty card under a
  heading reads as a payload that failed to arrive, so the absence is asserted in all four
  combinations — and the test checks the plan name rendered FIRST, so an absent section is a
  decision about a payload that arrived rather than a screen that never loaded.
- **The drag is part of the evidence.** The positive and absent pages are different heights. A
  capture taken at the wrong scroll offset photographs the features card and becomes evidence of
  nothing, so each test re-finds its subject AFTER the scroll and before the shutter.
- **The duration row was found here.** `Per Year` / `سنوياً` is rendered from `plans.duration` in
  the phone's language. Before this change the Arabic captures read `Yearly` — the server's
  `duration_text`, which a bare `__()` resolves against `config('app.locale')` on an API that never
  runs `SetLocate`, i.e. English for every merchant. See §10.2 of
  `docs/development/LANE-J-BACKEND-CONTRACT-REQUESTS.md`.
- **One thing these captures show and do NOT fix:** the feature card's `5 GB` renders as `GB 5` in
  Arabic. That is the bidi reordering of a server-supplied Latin value, the same cause as the RTL
  timestamp recorded in §9.1, and it is left open deliberately — the fix belongs across the shared
  value rows at once, not one sentence at a time.

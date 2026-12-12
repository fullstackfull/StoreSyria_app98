# `P02-K17` stages 2 and 3 — read, not built: what this app does the moment a token expires

**Date** 2026-12-01 · **Repo** `StoreSyria_app98`, branch `wkf/fl1` · **Register row** `P02-K17` /
`GAP-063` · **Owner decision** Decision Register row 13: *"APPROVED — staged: observability →
explicit abilities → 30-day expiry for NEW merchant tokens only; customers and drivers out of
scope; no Sanctum global expiration; no mass invalidation."*

**NOTHING WAS BUILT OR SHIPPED FOR THIS ROW.** Read-only, by instruction. Two findings, and the
first one changes what the row says.

---

## 1. STAGES 2 AND 3 ARE ALREADY BUILT ON THE SERVER, AND THE REGISTER ROW IS STALE

`GAP-063` says *"Only stage 1 (observability) … is built"* and *"Sanctum tokens never expire, every
one carries `['*']`"*. Measured in the Laravel checkout at `/home/user/wt/stage` today, **both
halves of that are now out of date**:

- **Stage 2 (explicit abilities) has landed.** Every `createToken` call in `app/` names an ability:
  `['merchant']` at `DashboardController::login`, `['storefront']` at three sites in
  `Api\AuthController`, `['delivery']` for a driver. **No token is minted with `['*']` any more.**
  (`Laravel\Sanctum\Http\Middleware\CheckAbilities` is still imported in `routes/api.php` and still
  used by no route, so the abilities are recorded and not yet *enforced* — which is the honest
  reading of stage 2 as shipped.)
- **Stage 3's mechanism is in place and deliberately INERT.** `DashboardController::login` now
  calls `createToken('auth_token', ['merchant'], $expiresAt)`, where `$expiresAt` comes from
  `config('tokens.merchant_token_lifetime_days')`. That key parses **strictly** — only a string of
  digits greater than zero sets a lifetime, so `true`, `abc`, `0.9`, a negative and unset all mean
  *no expiry* — and it ships `null`. A lifetime past the MySQL `TIMESTAMP` ceiling is refused and
  logged rather than minted, because under `STRICT_TRANS_TABLES` it would turn every merchant login
  into a 500. `CustomAuth::handle()` refuses a token only when `expires_at` is **set and past**, and
  `expires_at` is written at creation, so **switching the config on cannot invalidate a session that
  already exists** — only ones minted afterwards.

So what is actually left of `P02-K17` is not engineering on either side. **It is the owner setting
a number**, against the production figure `php artisan tokens:inventory` was written to measure —
how many merchant tokens are both in use and older than the candidate lifetime — which cannot be
measured from any container in this environment.

## 2. WHAT THIS APP DOES THE MOMENT A TOKEN EXPIRES — the forced logout, step by step

`CustomAuth` answers **401**. This app's reaction, read from its own source:

`NetworkHttps._handleErrorResponse`'s `case 401` (`lib/network/network.dart`) sets
`FailureReason.unauthorized`, rewrites the message to `'session_expired'.tr`, and calls
`onUnauthorized()` → `handleUnauthorized()`, which:

1. takes the `_unauthorizedInFlight` latch, released by a 2-second `Timer`, so a burst of
   concurrent 401s collapses into **one** logout while a genuinely later one is still handled;
2. runs `clearSession()` → `defaultClearSession()`: `FcmTokenService().clearFcmToken()` (so the
   device stops receiving the previous merchant's push), `NotificationController.clearNotificationData()`,
   then `Prefs.clear()`;
3. `Get.offAll(() => NormalLoginWidget())`.

`Prefs.clear()` erases the whole GetStorage container except an **allowlist of two** — `language`
and `onboarding_completed`. That allowlist exists because of this exact path: without it an expiry
returned an English-reading merchant to an Arabic UI, and replayed the three-page product tour at
them instead of showing the login screen.

**So, concretely, on the first expired request:** the merchant is taken to the login screen from
wherever they were, mid-task; whatever they had typed into the form on screen is gone with the
widget tree; the request is **not** queued, retried or replayed, and after re-login the app does not
resume the action — there is no such mechanism anywhere in `lib/`. They retype their credentials and
start the task again. Nothing is corrupted and nothing is lost on the server.

**The app cannot warn in advance.** The `adminlogin` response carries no expiry field, the app
stores none, and nothing in `lib/` reads `expires_at`. The first notice a merchant gets of an expiry
is being logged out by it.

**And `$user->tokens()->delete()` runs at every login**, so a merchant holds exactly one token: a
second device signing in already ends the first one's session the same way. An expiry is a
*scheduled* instance of behaviour that exists today, not a new behaviour.

## 3. WHAT A REFRESH PATH WOULD REQUIRE — both sides, and the two traps

**Server side — and the first item is the blocker.**

- **A new `api/admin` route.** Sanctum has no refresh tokens, so a refresh is a new endpoint, which
  is a **public API contract addition reserved to the owner**. Not added, not called, not stubbed.
- A decision on its semantics, and the two options are not equivalent: (a) mint a fresh access
  token from a still-valid one — a sliding window, cheap, and it weakens the expiry to "30 days of
  inactivity"; or (b) a second, longer-lived token with a restricted ability, which would be the
  **first real use** of the already-imported `CheckAbilities`, and needs its own storage, its own
  revocation and a second `createToken` call.
- **The trap:** `login` does `$user->tokens()->delete()`. A refresh that deletes before it mints,
  or that mints a second row while another request is in flight on the first, produces a 401 on
  that in-flight request — and this app answers any 401 with a full logout. A refresh implemented
  carelessly *causes* the thing it exists to prevent.
- The refusal path must keep `ApiResponser`'s HTTP 200 + `{status: 0}` convention. **A 401 from the
  refresh endpoint itself would trigger the forced logout directly.**

**App side — one good seam and one bad surprise.**

- The good seam: `network.dart` builds the **only** `Authorization` header in the app, and `Prefs`
  holds the only token. A pre-emptive refresh, or a one-shot retry behind a mutex, has exactly one
  place to live; `_unauthorizedInFlight` is the existing precedent for collapsing concurrent
  failures behind a latch.
- The bad surprise: **three** code paths force a logout, not one. Besides the switch in
  `network.dart`, `profile_controller.dart` and `category_controller.dart` each test
  `response.statusCode == 401` on a hand-rolled multipart call and call
  `NetworkHttps.handleUnauthorized()` themselves. A refresh-and-retry added only to the network
  layer would leave those two still logging the merchant out, i.e. the feature would appear to work
  and fail on a profile-photo upload and a category image.
- The 401 branch would then have to distinguish *"refresh succeeded, retry"* from *"refresh itself
  refused, this really is the end of the session"* — and only the second may clear anything. On a
  deliberate logout the refresh credential must be destroyed, so `Prefs.preservedOnClear` must
  **not** grow to include it.
- Storing the expiry at login would let the app refresh *before* a request fails, which is the only
  version of this that is invisible to the merchant — but it needs the server to send the expiry,
  which is another additive key on the login response.

## 4. Escalated

1. **The lifetime figure for `MERCHANT_TOKEN_LIFETIME_DAYS` is the owner's**, against a
   `tokens:inventory` run on production. It cannot be chosen here; there is no production data in
   this environment. Until it is set, stage 3 is merged and inert and no client behaviour changes.
2. **A refresh path needs a new `api/admin` route**, which is an owner decision. Recorded, not
   added — per standing instruction.
3. **`GAP-063`'s wording needs correcting** on the two points in §1: tokens are no longer minted
   with `['*']`, and stage 3's mechanism is built and inert rather than absent. That edit belongs to
   whoever owns the register, not to this repository.
4. **Independent of any expiry decision, the three-forced-logout-sites finding in §3 is a real
   defect surface in this app today**: two 401 paths bypass the network layer's handling entirely.
   It is recorded here and NOT changed, because touching the forced-logout path is exactly the kind
   of change that must not ride along with a documentation read.

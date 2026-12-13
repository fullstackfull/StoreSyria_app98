# Route 2 — an Android emulator in CI, with device screenshots

**Date** 2026-12-03 · **Repo** `StoreSyria_app98`, branch `claude/w9-f3-ci`
· **SDK** Flutter 3.47.7 (`/opt/fl/flutter`, the pin `ci.yml` declares as `FLUTTER_VERSION`)
· **Register rows** `P2.5-I-02` (route 2), and the three it unblocks: `P02-K15`, Flutter `G1`'s
visual half, `E2`
· **Backlog** `IMPLEMENTATION-BACKLOG-2026-12-02.md` bucket 2 item **#7**

---

## 0. THE STATUS LINE, BEFORE ANYTHING ELSE

> **THE EMULATOR JOB IS UNRUN. It has never executed, anywhere.** No emulator booted, no APK was
> built from the new entrypoint, no screenshot was taken, and no PNG exists. Nothing in this
> document claims otherwise, and nothing in it should be read as a green CI result.

Three measured reasons, all in this container:

| | measured |
|---|---|
| `/dev/kvm` | **absent** (`ls /dev/kvm` → *No such file or directory*). The Linux Android emulator needs KVM for an x86_64 system image, so no emulator can start here whatever else is installed. Re-measured today; `MOBILE-BUILD-2026-11-30.md` §6 measured the same thing twice before. |
| Android SDK | **absent.** `which sdkmanager avdmanager adb emulator` → nothing; `ANDROID_HOME` and `ANDROID_SDK_ROOT` unset. So `flutter build apk` cannot run here either, with or without the new `--target`. |
| the workflow itself | **CI does not run on `claude/*` branches.** `ci.yml`'s `on:` is `pull_request` plus pushes to `[main, master]`, plus `workflow_dispatch`. The first execution of this job will therefore be on a pull request, and it will be that job's first test. |

That last fact is why the job is **advisory** — see §4. A gate whose first run is also its first
test does not belong in a required-checks set.

What *was* executed here is in §6, with its output. What a previous session already executed and
that this design depends on is in §5.

---

## 1. What the row asked for, and which branch of it this is

`P2.5-I-02` costs three routes and states the dispositions plainly:

- **route 1** — golden tests: *"no cost, no approval"*. Partly taken. `test/golden/` now holds
  eight golden files including whole screens, and `ci.yml` has a `workflow_dispatch`-only capture
  job. It stands at **its own step 2**, human review of captured images, which is an owner action.
- **route 2** — *"Android emulator in CI (no cost)"*, **needs no owner decision**. Recorded as
  **not taken**. **This is route 2.**
- **route 3** — real devices: *"owner decision: approval + billing"*, and none is recorded.
  **Out of scope here. Nothing in this change proposes, prepares or costs route 3.**

The row's gap sentence is the specification: *"Goldens cover 2 widgets of 75 surfaces. The
emulator-in-CI route, which needed no owner decision, was not taken. **No Flutter surface has a
device frame.**"*

So a job that boots an emulator and runs `flutter test` would close nothing: the deliverable is a
**device frame** — a real screen, drawn by a real Android device, in Arabic (RTL) and English
(LTR), light and dark, retrievable as a CI artifact. That is what the three dependent rows are
waiting on, and the bucket-2 entry says so: *"this is also the lever that unblocks the Flutter RTL
visual pass (`G1`'s larger half) and `P02-K15`"*.

---

## 2. What was added

| file | what it is |
|---|---|
| `tool/device_screenshots/main.dart` | the harness: a Flutter **app entrypoint** that mounts four real merchant screens in four combinations, waits for each to really hold its data, captures the device's own rasterisation of each, and writes sixteen PNGs plus `manifest.json` into the app's own data directory |
| `.github/scripts/pull-device-screenshots.sh` | the device side: installs the debug APK, launches it, waits for the harness's own `DONE` line in logcat, pulls the PNGs off the device with `adb exec-out run-as`, takes one true framebuffer `screencap`, and reads a verdict out of the harness's own counts |
| `.github/workflows/ci.yml` → job `device-screenshots` | the CI job: pinned Flutter, pinned JDK, `--enforce-lockfile`, a debug APK built from the harness entrypoint, KVM enabled, a cached AVD, two pinned invocations of the emulator action, and an artifact upload |
| `test/tooling/device_screenshot_harness_test.dart` | **34** guards on all of the above — **35 since 2026-12-13**, which added the tie between this job and the Arabic proposal that asked for it; the captured run below is this record's own and is left exactly as it ran — — the matrix, the file-name convention, the harness/script agreement, the job's pinning, caching, advisory status and artifact handling, **plus the two pieces of the harness that are real logic and can be driven without a device**: `devicePackageName` (which decides *where* the captures are written — get it wrong and sixteen pictures exist where nobody looks for them) and `DeviceApiStub` (the network seam the whole harness rests on — if it does not answer, every screen renders an error state and the job uploads sixteen pictures of nothing) |

### The matrix, explicitly

Four whole screens × four combinations = **sixteen** captures per run.

| | |
|---|---|
| surfaces | `customers-screen`, `products-screen`, `orders-screen`, `coupons-screen` |
| combinations | `light-ltr` (en), `light-rtl` (ar), `dark-ltr` (en), `dark-rtl` (ar) |
| file names | `<surface>_<lang>_<dir>_<theme>.png` — e.g. `orders-screen_ar_rtl_dark.png` |

The four surfaces are deliberately **the same four** `test/golden/screen_golden_test.dart` renders
on the host, so the device set is a *comparison* rather than a new population: for every device
capture there is a host baseline of the same screen in the same cell to read it against. A test
asserts that correspondence, so a surface cannot be added here without a host counterpart.

The file names are deliberately `captureName()`'s from `test/support/screen_harness.dart`, which is
the Laravel side's convention — so the web captures, the host Flutter captures and the device
captures sort together and a reviewer can line up the same screen across all three.

**The expected count is written down nowhere.** The harness prints `SURFACES 4 COMBINATIONS 4` and
`DONE written=16 failed=0`; the script multiplies the first pair and compares. A test asserts that
neither the script nor the workflow contains the literal. Adding a fifth surface therefore cannot
leave a stale `16` anywhere — this repository has paid for a duplicated figure more than once.

---

## 3. THE ONE REAL DESIGN DEPARTURE: no `integration_test/`

`docs/PHASE-2.5-FLUTTER-RENDERING-EVIDENCE-BLOCKER-AR.md` §3 describes route 2 as
*"`reactivecircus/android-emulator-runner` plus an `integration_test/` directory"*, and
`MOBILE-BUILD-2026-11-30.md` §6 repeats it: *"the remaining distance to route 2 is a CI job and an
`integration_test/` directory"*.

**That shape was not taken, and the reason is measured rather than preferred.** From the SDK pinned
for this repository, `flutter_tools/lib/src/commands/test.dart:648`:

```dart
if (buildInfo.packageConfig['integration_test'] == null) {
  throwToolExit(
    'Error: cannot run without a dependency on "package:integration_test". '
    ...
```

`flutter test -d <device>` **refuses** without that dependency. Adding it rewrites `pubspec.lock`:
`integration_test` plus its transitive closure. And the committed lock being installable
byte-for-byte under `--enforce-lockfile` is one of this repository's blocking gates — added
precisely because, in `ci.yml`'s own words, *"every figure this project reported for repo B came
from a RE-RESOLVED package set that nobody had committed"*.

Taking route 2 is not a reason to reopen that hole. So the harness is built from packages the app
**already declares as direct dependencies**:

- `package:http` — `runWithClient` is the network seam (the same one the host harness uses, and the
  reason that harness's header says it *"costs no production change"*), and `package:http/testing.dart`
  supplies `MockClient`;
- `package:get`, `get_storage`, `flutter_screenutil`, `intl`, `visibility_detector` — all already
  direct dependencies, all already used by the host harness for the same purposes.

**Measured: `pubspec.lock` is byte-identical.** `flutter pub get --enforce-lockfile` → *"Got
dependencies!"*, and `git diff --stat pubspec.lock` is empty. See §6.

### What that costs, said plainly

There is no test runner on the device, so **there are no assertions** — these are evidence, exactly
as `captureScreen()`'s images are on the host, and `ci.yml`'s own note says the same of the golden
capture job's output. What the harness does instead is **fail loudly rather than silently**:

- each surface must reach a **premise** before it is photographed — its controller holding the
  fixture's rows, *and* the stub having actually seen the request. A fixture whose key is wrong
  parses to an empty list and renders a convincing empty state; this project has frozen that
  picture twice, and a capture of a shimmer labelled as a screen is worse than no capture.
- a timeout, an unmounted boundary, or a PNG under 1 KB is a named `FAILED <name> :: <reason>` line
  and a non-zero `failed` count in the manifest;
- the pull script fails the step on `failed != 0`, on `written != surfaces × combinations`, and on
  fewer files coming off the device than that.

So the job has a verdict; it just is not a test-runner verdict.

### Two further mechanics worth knowing before changing this

**The binding is initialised INSIDE the client zone.** `http.runWithClient` is `runZoned` with a
zone value, and `dart:ui` invokes `PlatformDispatcher.onBeginFrame` in the zone that was current
when that handler was *registered* — i.e. when the binding was initialised. A screen fetches from
`initState`/`onInit`, which runs in a frame callback. Hoist `WidgetsFlutterBinding.ensureInitialized()`
above `runWithClient` and every fetch escapes to the real network: the screens then render error
states against a host that is not there, and sixteen pictures of nothing get uploaded.

**The captures are written by the app, not by `screencap`.** `RenderRepaintBoundary.toImage()` at
the device's own `devicePixelRatio`. The alternative — a `screencap` per combination — needs a
handshake between the host and a self-advancing app, and every variant of that is a race. Writing
from inside the frame the harness has just settled is deterministic. **The distinction is honest
and it is stated in the artifact's own notice:** these PNGs are the real device's real
rasterisation of the real widget tree, with real font fallback and real Arabic shaping, but of the
**Flutter view only** — no status bar, no navigation bar. One true framebuffer capture,
`device-framebuffer.png`, is taken by `adb exec-out screencap` after the matrix, which is why the
harness deliberately stays alive after printing `DONE`.

**And `adb pull` is not how the files come off.** The harness writes to the app's own data
directory (`/data/data/<package>/ss-device-screens`), derived from `/proc/self/cmdline` rather than
hard-coded. `adb pull` cannot read that path; `adb exec-out run-as <package> cat` can, for any
**debuggable** build, on every API level. The two alternatives were worse: `path_provider` is only
a *transitive* dependency here, so importing it raises a `depend_on_referenced_packages` info — and
this repository ratchets the informational count at 248 *and* the suppression count at 43, so the
lint's own fix would trip the other gate. The app-specific external directory under
`/sdcard/Android/data` has readability rules that have changed with scoped storage across API
levels and differ between system images.

---

## 4. ADVISORY OR REQUIRED, AND WHAT THE OWNER WOULD DO

**The job is ADVISORY.** It carries `continue-on-error: true`, and the word *advisory* is in its
name — `Device screenshots (Android emulator, advisory)` — so a reader of a green run can tell that
this check did not vote. A test asserts both halves.

Two structural reasons, neither of them a judgement about the job's value:

1. **Branch protection is the repository owner's, not engineering's.** `P01-LEDGER-OWN-06` is open
   for exactly this: *"the repository owner must set branch protection on `main` with the four
   required checks"*. Adding a blocking job from here would not make it required — it would only
   make this workflow red without anyone having agreed to that.
2. **Nothing in the job has ever run** (§0). 

### To make it required

1. The owner adds **`Device screenshots (Android emulator, advisory)`** to the required status
   checks for `main` (Settings → Branches → branch protection rule → *Require status checks to
   pass*). The check's name is the job's `name:`, so if the name changes the requirement must be
   re-selected.
2. Whoever does that **removes `continue-on-error: true` and the word `advisory` from the job name
   in the same commit.** A required check that is also `continue-on-error` reports success whatever
   it found, which is worse than not having the check at all.

**The order matters:** let it run advisory on a few pull requests first, read the logs and look at
the artifacts, *then* make it required. The first run is where the unknowns in §7 resolve.

---

## 5. What this design rests on that was already measured

Not re-measured here — cited, with its source:

| fact | source |
|---|---|
| `flutter build apk --debug` → exit 0, a 174 MiB `app-debug.apk`, `package com.syriastore.app`, `minSdkVersion 24`, `targetSdkVersion 36`, `compileSdkVersion 36`, debug-signed | `MOBILE-BUILD-2026-11-30.md` §1, with `aapt2 dump badging` and `apksigner verify` output |
| a release build is *meant* to fail without `android/key.properties` (finding SEC-21/R7-01), and no runner has the keystore | `android/app/build.gradle.kts`, and `ci.yml`'s header |
| the `http.runWithClient` zone really does reach a fetch started from `initState` | `test/support/screen_harness.dart` §1 and `screen_harness_test.dart` |
| the four surfaces' fixtures parse into their models, and each screen renders a named row from them | `test/golden/screen_golden_test.dart`, which asserts a premise per case |
| `google-services.json` and `assets/.env` are both **tracked**, so a Gradle build on a clean checkout has what the `com.google.gms.google-services` plugin and the asset manifest need | `git ls-files` (checked today) |

The APK in that record was built from the **default** entrypoint. This job builds with
`--target tool/device_screenshots/main.dart`, which has not been built anywhere — see §7.

---

## 6. What was executed here, with its output

All in `/home/user/wtf/f3-ci` on `claude/w9-f3-ci`, Flutter 3.47.7.

### The lockfile is untouched

```
$ flutter pub get --enforce-lockfile
Got dependencies!
132 packages have newer versions incompatible with dependency constraints.

$ git diff --stat pubspec.lock
(no output)
```

### The analyzer

```
$ flutter analyze
0 errors · 0 warnings · 248 infos      (248 issues found)
$ flutter analyze --no-fatal-infos
exit 0
```

**248 is exactly the ceiling `ci.yml` declares, and neither new file contributes a single issue** —
`grep -E 'device_screenshots|device_screenshot_harness'` over the analyzer output matches nothing.
So the ratchet is neither raised nor quietly consumed. `analysis_options.yaml`, which the SDK
rewrites during `analyze`, was restored afterwards; `git status --porcelain` shows only the four
intended paths.

### The new tests, and the five mutations that prove they bite

```
$ flutter test test/tooling/device_screenshot_harness_test.dart
00:10 +34: All tests passed!
```

Per this project's stricter TDD rule, each guard was then checked against the change it claims to
catch — mutate, run, restore. **Nine mutations, and the two that are most worth reading are the two
that ESCAPED and changed the assertions.**

| # | mutation | result |
|---|---|---|
| M1 | drop `continue-on-error: true` from the job | **1 failed** — *"is ADVISORY, and says so in its own name"* |
| M2 | repoint the emulator action to the floating tag `@v2` | **2 failed** — *"pins every action to a commit SHA"*, *"uses the emulator action, pinned at the audited commit"* |
| M3 | change `MARKER=` in the pull script to a different string | **1 failed** — *"on the marker every log line carries"* |
| M4 | add `import 'package:flutter_test/flutter_test.dart';` to `test/support/list_page_fixtures.dart` | **1 failed** — *"the shared fixtures stay compilable into an app"* |
| M5 | delete the two RTL rows from `kDeviceCombinations` | **4 failed** — the matrix, the combination list, the language set, the count guard |
| M6 | hard-code the count in a verdict: `[ "$written" -ne 16 ]` | **1 failed** |
| M7 | replace the derivation with `expected=16` | **1 failed** |
| M8 | make the workflow pass the script a count: `… "$SHOTS_DIR" 16` | **PASSED — escaped.** Fixed, then caught |
| M9 | replace the script invocation with `script: echo nothing` | **1 failed** |
| M10 | make `DeviceApiStub`'s unmatched-request fallback a `404` with an error body | **2 failed** |
| M11 | make `DeviceApiStub.reset()` clear the call log but not the rules | **1 failed** |
| M12 | make `devicePackageName` stop dropping a `:suffix` | **1 failed** |

Every file was restored and the file re-run green after every mutation (22 passed before the last
two groups were added, 34 after), and `git status --porcelain` was checked at the end to confirm
nothing was left mutated.

M10 and M11 are worth naming because they are the two ways this harness can produce a *convincing*
wrong picture rather than an obvious failure. A 404 fallback paints an error state over a screen
whose main list is correct, so the capture shows a defect the product does not have. A `reset()`
that keeps the previous shot's rules means shot two is answered by shot one's fixture **and** the
premise check that is meant to prove *this* screen fetched is satisfied by the *previous* screen's
request — green, and photographing the wrong thing.

### M4 escaped once too, and both escapes taught the same thing

**M4, first attempt.** The import was inserted at line 1, *above* `list_page_fixtures.dart`'s
`library;` directive — which is a syntax error, so the whole test file failed to LOAD. Red, but for
the wrong reason: the suite would have gone red on that mutation whether or not the guard existed.
Redone with the import placed after `library;`, the file compiles and the intended assertion fires
alone: **21 passed, 1 failed, *"the shared fixtures stay compilable into an app"***. A mutation that
breaks compilation proves nothing about a guard.

**M8 escaped outright, and the fix is in the committed test.** The assertion was
`expect(job, contains('pull-device-screenshots.sh "$HARNESS_APK" "$SHOTS_DIR"'))` — and a job
mutated to pass `… "$SHOTS_DIR" 16` **still contains that prefix**. A prefix match cannot see an
appended argument, which is the entire thing that assertion is for. It now extracts the whole
`script:` line and compares it exactly; M8 and M9 are both caught.

### And the count guard was wrong twice before it was right

This is this repository's own census hazard in miniature — *enumerate the safe shape, do not hunt
for a dangerous spelling* — arriving in the assertion that was written to enforce a figure living
in one place.

1. **First form:** `expect(job, isNot(contains('16')))`. It **failed against a correct job**,
   because the `upload-artifact` pin `ea165f8d65b6e75b540449e92b4886f43607fa02` contains `16`. A
   40-character hex string contains most short numbers.
2. **Second form:** the same, with `uses:` lines dropped and a digit boundary. Green — until the
   pull script gained `adb logcat -G 16M`, a ring-buffer size that is not a capture count. The
   second form would have failed the build on a correct change.
3. **Committed form:** it names the safe shape. The script must contain
   `expected=$(( surfaces * combinations ))` and must compare `written` and `pulled` against
   `"$expected"`; no comparison over those variables may be against a numeric literal (`failed`
   is excluded, because `-ne 0` is exactly what it should say); and the workflow's invocation line
   must be exactly the two arguments. `-G 16M` cannot trip it, and M6, M7, M8 and M9 all do.

### The whole suite, on the final tree

```
$ flutter test --reporter expanded
06:22 +2669 ~80: All tests passed!      exit 0
```

**2,669 passed · 80 skipped · 0 failed.** The 80 skips are the pre-existing golden cases, which
skip themselves while their reviewed baselines are absent; `[E]` appears 0 times in the log.

**That figure is from a run on the FINAL tree, and getting there took four runs rather than one.**
This repository's own rule is that a long run measures one tree only if nothing changes under it,
and PHPUnit's lazy source reading has already cost it a 67-minute run and nearly an escalated
seven-route security finding. The Dart runner compiles each test file when it reaches it, so the
same hazard applies: each of the first three runs was green but was started before a later edit
(the harness's shot-ordering fix, two added test groups, four fixes to the pull script found by
re-reading it). Earlier runs read 2,657 — twelve fewer, which is exactly the two groups added
afterwards — and only the last one is quoted as the result. The intermediate greens are not
evidence of anything and are not offered as such.

**No figure from another tree is comparable to this one.** `CLAUDE.md` records 2,548 passed / 80
skipped for this app, measured on a different checkout; the arithmetic between the two is not
34 new tests and should not be read as if it were.

### The hygiene job's two scripts

```
$ ./.github/scripts/check-signing-material.sh   → "Signing-material check passed."   exit 0
$ ./.github/scripts/check-no-new-suppressions.sh → "Suppression check passed."        exit 0
```

The second prints *"analyzer ignore directives in lib/: 38 (ceiling 43)"* and a notice to lower
the ceiling. **That is pre-existing and not this change's to claim:** nothing here touches `lib/`
and nothing here adds an `// ignore:` anywhere. Lowering a ratchet on somebody else's fix is the
move `ci.yml`'s own infos note refuses, and it is refused here for the same reason.

### The workflow

Parsed with PyYAML 6.0.3, not eyeballed:

```
parsed OK; jobs in order: ['hygiene', 'analyze-and-test', 'device-screenshots', 'goldens']
name: Device screenshots (Android emulator, advisory) | runs-on: ubuntu-24.04 | continue-on-error: True
13 steps, 5 of them pinned `uses:` refs
```

The new job was deliberately placed **before** `goldens:`, not appended after it. `test/golden/
golden_infrastructure_test.dart` scopes one of its assertions by taking the substring from
`  goldens:` **to the end of the file** — an adversarial review had narrowed it to that job on
purpose — so appending after `goldens:` would have silently widened that guard to cover two jobs.
Re-checked after the move: the goldens-to-EOF body is 1,962 characters and contains no `git commit`
or `git push`, `--exclude-tags` appears nowhere in the file's code, and the blocking
`run: flutter test --reporter expanded` step is still there.

### The shell script

```
$ bash -n .github/scripts/pull-device-screenshots.sh
(clean)
```

`shellcheck` is **not installed in this container**, so the script has had a syntax check and not a
lint. Stated rather than skipped.

### The action pins, resolved and verified

The method is `ci.yml`'s own, documented in its header: `git ls-remote` for the tag, then
`git fetch --depth 1 <url> <sha>` and `git cat-file -t` to confirm the object is a **commit** in
that repository.

| action | tag | SHA pinned | `cat-file -t` | commit |
|---|---|---|---|---|
| `reactivecircus/android-emulator-runner` | v2.38.0 | `a421e43855164a8197daf9d8d40fe71c6996bb0d` | `commit` | *"Merge branch 'main' into release/v2"*, 2026-07-05 |
| `actions/cache` | v4.3.0 | `0057852bfaa89a56745cba8c7296529d2fc39830` | `commit` | *"Merge pull request #1655 … prepare-4.3.0"*, 2025-09-24 |
| `actions/setup-java` | v5.7.0 | `b6effb05e454b25005698d916606bdc6ffcbf961` | `commit` | *"Deprecate legacy Adopt distributions in v5"*, 2026-07-31 |

`actions/checkout@11bd71901bbe…` (v4.2.2), `subosito/flutter-action@f2c4f6686ca8…` (v2.18.0) and
`actions/upload-artifact@ea165f8d65b6…` (v4.6.2) are the SHAs this workflow already carries, reused
unchanged.

**One of these is an ANNOTATED tag and the others are not, which changes which column to copy.**
`git ls-remote --tags` printed a peeled `^{}` line for v2.38.0 only:

```
c9c93e6ba9c4194322e114c40970d5983d9a07cc  refs/tags/v2.38.0
a421e43855164a8197daf9d8d40fe71c6996bb0d  refs/tags/v2.38.0^{}
```

`c9c93e…` is the **tag object**; `a421e4…` is the commit. A `uses:` ref must be the commit, so the
peeled value is the one pinned. `ci.yml`'s existing note — *"Neither printed a peeled `^{}` line, so
both tags are lightweight"* — was true of those two actions and is **not** a general rule; copying
the first column without checking for the peeled line is how an annotated tag gets pinned to an
object that is not a commit.

### Why v2.38.0, and why the inputs are known to exist

v2.38.0 is the **newest** tag of `reactivecircus/android-emulator-runner` (`git ls-remote --tags`),
and its tip commit is dated 2026-07-05, so the action is maintained. It is pinned to an exact
version, never a floating major: a mutable tag means whoever controls the action repository can
point it at code nobody here reviewed, with this checkout and an emulator in reach.

Its `action.yml` was read **at that commit** (`git cat-file -p <sha>:action.yml`) rather than from
its README, so every `with:` key in the job is known to exist at the version pinned:
`api-level`, `target`, `arch`, `ram-size`, `disk-size`, `force-avd-creation`, `emulator-options`,
`disable-animations`, `disable-spellchecker`, `script`. It declares `runs: using: node24`, which
`ubuntu-24.04` supports.

`setup-java` is pinned at **v5.7.0** rather than v4: the tip of v4 is literally *"Deprecate
setup-java v4"*. It is in the job at all because an APK build is new to this repository's CI — the
Gradle build declares `JavaVersion.VERSION_17` and Gradle 8.14 / AGP 8.11.1, and the runner image's
default JDK is not a fixed thing.

### The AVD cache

`actions/cache` over `~/.android/avd/*` and `~/.android/adb*`, keyed
`avd-<api-level>-<target>-<arch>` from the same three `env:` values the two emulator steps use — so
a cached AVD cannot be restored for a system image it was not created with. On a miss, the first
emulator step creates the AVD and cold-boots it once with `script: echo …`, whose purpose is the
**side effect**: the snapshot the cache then carries. The capture step runs with
`-no-snapshot-save`, so a capture run cannot rewrite the cached snapshot with whatever state it
left behind. This is the pattern the action documents.

**The system image download is not cached, only the AVD** — which is what the action's own
documentation does. If the first real runs turn out to be dominated by that download rather than by
AVD creation, the same cache can be extended to `$ANDROID_SDK_ROOT/system-images`. Deliberately not
done blind.

---

## 7. What is still unknown, and will be answered by the first real run

Listed so that the first red run is read as information rather than as a regression.

1. **Whether `flutter build apk --debug --target tool/device_screenshots/main.dart` builds.** The
   default entrypoint is known to build (§5); this one has only been **analyzed** — `dart analyze
   tool/device_screenshots/main.dart` → *"No issues found!"*, which type-checks every symbol it
   touches but compiles nothing for Android.
2. **Whether a relative import reaching from `tool/` into `test/` survives an APK build.** It is
   legal Dart and the analyzer accepts it; `flutter build` has not been asked.
3. **Whether the four screens render on a device without the host harness's mocks.** The host
   harness fakes the `path_provider` method channel for `get_storage`; on a device `GetStorage.init()`
   is real, and so is every other plugin the APK registers. The harness does **not** call
   `Firebase.initializeApp()` — nothing in it needs Firebase — but the plugins are in the package
   and attach to the engine.
4. **Whether `adb exec-out run-as com.syriastore.app cat` reads the files.** It should, for a
   debuggable build on any API level, and the script fails loudly with the directory listing if not.
5. **Whether the harness's own timings are enough on a cold emulator.** `kSurfaceReadyTimeout` is
   30 s per surface and the script waits 900 s overall; both are generous on purpose, because a
   timeout on a slow runner would report a product defect that is not there.
6. **How long the job takes.** Unknown. AVD creation is paid once per cache key; the system image
   download is paid every run.

If the job fails on its first pull request, the artifact is still uploaded — the upload step is
`if: always()` and `logcat.txt` is in it, which is exactly when it is most useful.

---

## 8. What this does and does not change for the register

**Does:** route 2 of `P2.5-I-02` now exists as code — a pinned, cached, advisory CI job that
produces sixteen device-drawn screenshots per run across both languages and both themes, with
guards that make its properties testable from this repository. The row's *"Route 2 (Android
emulator in CI) was not taken"* is addressed by construction.

**Does not:**

- it does not produce a single image until it runs on a pull request, so `P02-K15`, Flutter `G1`'s
  visual half and `E2` are **unblocked, not closed** — they close when a human has looked at an
  artifact;
- it does not touch route 3, which is the owner's;
- it does not make any Flutter surface PREMIUM VERIFIED — that needs the owner's visual acceptance,
  which `P2.5-I-01` records as never having been requested or refused;
- it does not commit a baseline. Nothing compares these PNGs; committing one as a golden would
  freeze whatever the device happened to draw. The assertions stay in `test/golden/goldens/`, where
  a human approves each one.

**And it is not Flutter web.** The row is explicit — *"Flutter web is explicitly not device
verification and must not be presented as such"* — and `MOBILE-BUILD-2026-11-30.md` records
`flutter build web` failing outright in `firebase_messaging_web` interop. Nothing here substitutes
it.

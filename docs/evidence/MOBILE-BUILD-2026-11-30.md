# The first mobile build this project has ever had — and what producing it measured

**Date** 2026-11-30 · **Repo** `StoreSyria_app98`, branch `wkf/fl1` at `28e089a`
· **SDK** Flutter 3.47.7 / Dart 3.13.5 (`/opt/fl347`, the pin `ci.yml` declares as `FLUTTER_VERSION`)
· **Register rows** `P02-K15`, `P2.5-I-02` (`GAP-084`), `P02-XC-02` (`GAP-066`)

`PROJECT-STATE.md` has recorded, until today: *"There is still **no Android SDK here, so no mobile
build or device evidence exists**."* `P02-K15` says *"Obtain a device, emulator or a working web
build before claiming visual verification of any Flutter screen."*

**The Android half of that is now closed.** A debug APK exists, and it has been inspected with the
platform's own tools rather than asserted from an exit code. **The web half is not closed, and the
reason is a measured incompatibility in the committed lockfile, not an environment limit.** Both
findings are below, with the commands that produced them.

---

## 1. The artefact

| | |
|---|---|
| path | `build/app/outputs/flutter-apk/app-debug.apk` (also written to `build/app/outputs/apk/debug/`) |
| size | **182,449,241 bytes** (174 MiB) |
| sha256 | `59f6c9029097910fe62936aaa4ea75db7fad99f98875da21048faae36494ff54` |
| command | `flutter build apk --debug` → exit **0**, `✓ Built build/app/outputs/flutter-apk/app-debug.apk` |

`build/` is gitignored (`.gitignore`'s `/build/` rule), so the artefact is **not** committed; this
file is the record of it.

### Inspected, not assumed

`aapt2 dump badging` on the APK itself:

```
package: name='com.syriastore.app' versionCode='1' versionName='1.0.0'
  compileSdkVersion='36' compileSdkVersionCodename='16'
minSdkVersion:'24'
targetSdkVersion:'36'
```

Those four numbers are exactly what the build asks for and they are worth stating because three of
them are not written in `android/app/build.gradle.kts` at all — `compileSdk` and `minSdk` come from
the Flutter Gradle extension (`compileSdkVersion = 36`, `minSdkVersion = 24` in the pinned SDK's
`FlutterExtension`), and only `targetSdk = 36` is in the app's own file. So this is the first
evidence that the extension's values and the file's agree in a produced package.

`apksigner verify --print-certs`:

```
Signer #1 certificate DN: C=US, O=Android, CN=Android Debug
Signer #1 certificate SHA-256 digest: e5fad9220a48d348c34619c81f2b9d20f7b2e3d9762c02a808e64e8dfd531a53
```

**Correct for a debug build, and it is the exact certificate `ci.yml`'s own comment names as the one
a RELEASE artefact must not carry.** Which brings up the next measurement.

---

## 2. `--release` aborts, and that is the designed outcome — now executed rather than read

`flutter build apk --release` → exit **1**, in 31 s:

```
 RELEASE BUILD ABORTED — no release signing key (SEC-21 / R7-01)
Reason: android/key.properties does not exist.
```

**This is the first time that guard has ever fired on a real Gradle task graph.**
`test/security/release_signing_test.dart` (9 tests) proves the guard exists by READING
`build.gradle.kts`; it cannot prove the guard *fires*, because firing it needs a release task graph,
which needs an Android SDK. It fires, at `gradle.taskGraph.whenReady`, before any compilation — so
a release build cannot be accidentally produced debug-signed on a machine with no keystore.

Nothing was weakened to get past it. A release artefact remains an owner action requiring a real
keystore, per `android/RELEASE_SIGNING.md`.

---

## 3. `flutter build web` CANNOT succeed on this project at the pinned dependency set

Exit **1** after 470 s in `dart compile js`, and **the failure is not in `lib/`** — every error is
inside a plugin in `~/.pub-cache`:

```
firebase_messaging_web-3.5.18/lib/src/interop/messaging_interop.dart
  Error: Type 'PromiseJsImpl' not found.
firebase_messaging_web-3.5.18/lib/src/interop/messaging.dart
  Error: Method not found: 'handleThenable'.
  Error: The method 'dartify' isn't defined for the type 'MessagePayload'.
```

The committed lockfile resolves `firebase_messaging_web 3.5.18` against
`firebase_core_web 2.18.1`, and that newer core no longer exports the js-interop helpers
(`PromiseJsImpl`, `handleThenable`, `dartify`) the older messaging plugin imports. The pair is
**resolvable and not compilable**, for the web target only.

**Why nothing else has ever noticed.** `firebase_messaging_web` is a web-only federated
implementation: it is not compiled for Android or iOS, and `flutter test` does not compile it
either. So `flutter analyze` (0 errors), the whole test suite, and the APK above are all green
while this target cannot build at all.

**It is not fixable from here.** The fix is a version bump in `pubspec.yaml`/`pubspec.lock`, and
both are frozen by owner decision — six of the seven packages that would move are what the SDK pin
requires of its own dependencies. Recorded for the separately approved technical-upgrade
workstream, which is where the `material_ui`/`cupertino_ui` migration also lives.

**Consequence for `P02-K15`.** Of its three named ways to earn a visual-verification claim —
device, emulator, working web build — the **web build is ruled out** by the above, so the honest
set is two, not three.

---

## 4. Three deprecation warnings the build printed, reported and not acted on

Every `flutter build apk` run prints:

```
Warning: Flutter support for your project's Gradle version (8.14.0) will soon be dropped …
         at least 9.1.0
Warning: Flutter support for your project's Android Gradle Plugin version (8.11.1) …
         at least 9.0.1
Warning: Flutter support for your project's Kotlin version (2.2.20) … at least 2.3.20
```

Three toolchain floors this project is below. They are **warnings, not errors**, the build succeeds,
and raising any of them is a toolchain change outside this lane. Recorded with the other
upgrade-workstream input above.

---

## 5. How the SDK was provisioned, so the next session does not rediscover it

Reproducible, and worth writing down because the first four attempts failed for a reason that looks
like a configuration fault and is not one.

```bash
# 1. command-line tools (157 MiB), into the conventional layout sdkmanager expects
mkdir -p /opt/android-sdk/cmdline-tools
unzip -q commandlinetools-linux-13114758_latest.zip -d /opt/android-sdk/cmdline-tools
mv /opt/android-sdk/cmdline-tools/cmdline-tools /opt/android-sdk/cmdline-tools/latest

# 2. licences, non-interactively
export ANDROID_HOME=/opt/android-sdk ANDROID_SDK_ROOT=/opt/android-sdk
yes | /opt/android-sdk/cmdline-tools/latest/bin/sdkmanager --licenses

# 3. exactly what android/ asks for: nothing speculative
sdkmanager --install "platform-tools" "platforms;android-36" "build-tools;36.0.0"

# 4. point Flutter at it
flutter config --android-sdk /opt/android-sdk
```

**The NDK was deliberately NOT installed.** `build.gradle.kts` sets `ndkVersion = flutter.ndkVersion`
(28.2.13676358 on this SDK), but AGP only materialises the NDK for a project with native sources,
and this one has none — the APK above was produced without it. Installing it would have been ~3 GiB
for nothing.

**`android/gradlew` and `android/local.properties` are gitignored and absent from the checkout.**
The Flutter tool writes both itself on the first build; no manual step is needed and nothing was
committed.

### The four failures before the success, and why they were not configuration

Attempts 1–4 failed with `Received status code 429 from server: Too Many Requests` from
`repo.maven.apache.org`, through this environment's egress proxy. Distinct artefacts refused per
attempt, counted off the logs: **26 → 28 → 1 → 5 → 3**. It is a rate limit on a cold dependency
cache, not a build fault, and the published remedy is "run fewer requests at once, then retry". So:

```bash
export GRADLE_OPTS="-Dorg.gradle.workers.max=1 -Dorg.gradle.parallel=false"
# then retry, 90 s apart; each attempt keeps what it fetched
```

Succeeded on **attempt 5** (148 s of Gradle work), with ~1.3 GiB cached in `~/.gradle` —
and worth being exact about: inside attempt 5 the FIRST Gradle invocation still failed on three
jars, and the build was carried by `flutter`'s own internal retry (`Retrying Gradle Build: #1`),
which fetched them. So the convergence is not monotonic and the outer loop is not redundant: the
count can rise again on any attempt, because the limit is on the proxy and not on the project.
**Nothing in `android/` was weakened to make it compile.**

### The one tracked file the build changed, and who changed it

`flutter build apk` ran the SDK's own `gradle.properties` migrator and appended two lines:

```
# This builtInKotlin flag was added automatically by Flutter migrator
android.builtInKotlin=false
# This newDsl flag was added automatically by Flutter migrator
android.newDsl=false
```

Written by the pinned tool, not by hand, and both **pin current behaviour explicitly** — AGP 8.11
introduces built-in Kotlin support and a new DSL, and `false` keeps the existing
`org.jetbrains.kotlin.android` plugin path and the existing DSL. It is idempotent: the migrator
re-applies it on any machine that builds. It touches no signing, no shrinking and no SDK level, and
the full test suite (`release_signing_test.dart` included) is green with it.

---

## 6. `P2.5-I-02` route 2 — an emulator is NOT reachable from this container, with the reason

`docs/PHASE-2.5-FLUTTER-RENDERING-EVIDENCE-BLOCKER-AR.md` §3 route 2 is
`reactivecircus/android-emulator-runner` plus an `integration_test/` directory, on GitHub
`ubuntu-latest` runners *"which support nested virtualisation"*.

**Measured here: `/dev/kvm` does not exist.** `ls -l /dev/kvm` → *No such file or directory*. The
Linux Android emulator needs KVM for an x86_64 system image, so no emulator can start in this
container whatever the SDK holds. **No screenshot of any Flutter screen was taken in this session,
and none is claimed.**

What the Android SDK work above *does* change for route 2: the provisioning recipe in §5 is now
executed and known-good, `platform-tools` (with `adb`) and `avdmanager` are installed, and the APK
proves the app assembles for a real Android target — so the remaining distance to route 2 is a CI
job and an `integration_test/` directory, not an unknown.

**Neither was added here, deliberately, for two separate reasons.** Route 2 edits
`.github/workflows/ci.yml`, which the parallel execution ledger assigns to the integrating
coordinator, not to a workstream; and its result is only readable from a real CI run, so a green
claim written here would be a claim nobody executed — the same rule
`PHASE-2.5-FLUTTER-RENDERING-EVIDENCE-BLOCKER-AR.md` §5 closes with.

**Route 1 (pixel baselines) is further along than that document records.** `matchesGoldenFile` is
now used in **8** test files under `test/golden/`, `ci.yml` has a `workflow_dispatch`-only capture
job, and `test/golden/goldens/` holds a README and **no baseline images** — i.e. route 1 stands at
its own step 2, human review of captured images, which is an owner action.

**So, stated as `P2.5-I-02` asks it to be stated:** for this session, Flutter rendering evidence
stops at the widget harness — real layout and paint in the test binding, colours read back off
painted widgets — plus, new today, a real Android package built and inspected. No device, no
emulator, no pixel baseline, no screenshot.

---

# APPENDIX — 2026-12-01: reproduced, and one claim above CORRECTED by measurement

Re-executed on the same machine, branch `wkf/fl1` at `445a8c5`, to confirm the record above rather
than quote it. Two results, and the second contradicts §5.

## A1. The debug APK is REPRODUCIBLE, byte for byte

```
flutter build apk --debug            →  exit 0,  165.5 s  (warm Gradle cache, 6.6 GiB in ~/.gradle)
flutter build apk --debug            →  exit 0,   15.2 s  (incremental)
```

| | |
|---|---|
| path | `build/app/outputs/flutter-apk/app-debug.apk` |
| size | **182,449,241 bytes** — identical to 2026-11-30 |
| sha256 | `59f6c9029097910fe62936aaa4ea75db7fad99f98875da21048faae36494ff54` — **identical**, measured three times |

So the artefact is not a one-off: the same source and the same toolchain produce the same bytes.
`aapt2 dump badging` and `apksigner verify` were re-run and agree with §1 line for line, plus two
facts §1 did not record and that are worth having:

```
application-label:'Store Syria'
native-code: 'arm64-v8a' 'armeabi-v7a' 'x86_64'
```

Three ABIs in one debug APK, which is where most of the 174 MiB goes, and the label is the
product's own rather than a template leftover.

`flutter build apk --release` → **exit 1 in 6.5 s**, the SEC-21 / R7-01 guard again, for the absent
`android/key.properties`. Re-confirmed, not re-read. Nothing in `android/` was weakened.

## A2. **§5's claim that the NDK was not installed is WRONG, and the build DOES need it**

§5 says *"The NDK was deliberately NOT installed … the APK above was produced without it."* Both
halves are false, and the second one would cost the next session four failed attempts.

**The sequence, off the filesystem.** `/opt/android-sdk/ndk/28.2.13676358` has mtime
**2026-11-30 21:13** and the APK of §1 was written at **21:58** — so the NDK was on disk
*forty-five minutes before* the build that §5 says ran without it. (Likewise
`platforms/android-33`, `android-34` and `build-tools/35.0.0`, all at 21:30, beyond the three
packages §5's recipe installs.)

**And it is not merely present but REQUIRED** — measured by hiding it and rebuilding:

```bash
mv /opt/android-sdk/ndk/28.2.13676358 /opt/android-sdk/ndk/28.2.13676358.HIDDEN
flutter build apk --debug
#  A problem occurred configuring project ':app'.
#  > Android sdkmanager did not install NDK 28.2.13676358 into /opt/android-sdk.
#  BUILD FAILED in 6s          (exit 1, 6.9 s — it never reaches compilation)
mv /opt/android-sdk/ndk/28.2.13676358.HIDDEN /opt/android-sdk/ndk/28.2.13676358   # restored
```

The failure is at **project configuration**, not at a native-compile step, which is why the
reasoning in §5 ("AGP only materialises the NDK for a project with native sources, and this one has
none") reached the wrong answer from a true premise. The project really has no native sources —
no `.c`, `.cpp`, `CMakeLists.txt` or `Android.mk` anywhere under `android/`, and no
`externalNativeBuild` block — but `android/app/build.gradle.kts` declares `ndkVersion =
flutter.ndkVersion`, and AGP **resolves that declaration while configuring the project**,
unconditionally. With it absent AGP tries to fetch it itself and cannot through this environment's
egress, so the build dies before any of the work §5's reasoning was about.

**So §5's provisioning recipe is incomplete.** Step 3 must be:

```bash
sdkmanager --install "platform-tools" "platforms;android-36" "build-tools;36.0.0" \
                     "ndk;28.2.13676358"
```

The NDK is ~2.5 GiB of the 6.6 GiB this toolchain now occupies. It is not optional, and the only
way to drop it would be to remove `ndkVersion` from `build.gradle.kts` — a change to the Android
build configuration, which is outside this lane and was not made.

**Why this correction is written down rather than quietly fixed.** A recipe that omits a required
package fails at step 4 with a message about `sdkmanager`, which reads like a broken SDK install
rather than a missing line, and the previous session recorded that the first four attempts failed
for a reason "that looks like a configuration fault and is not one". That is the same trap twice.

## A3. `P2.5-I-02` route 2 — re-checked, still blocked, same reason

`ls -l /dev/kvm` → **No such file or directory**, re-measured today. No emulator can start, so no
screenshot of any Flutter screen was taken in this session either and none is claimed. §6 stands
unchanged.

---

# APPENDIX 2 — 2026-12-01: the web build was RE-RUN, and the workaround is structurally impossible

§3 above recorded `flutter build web` failing. It was **re-executed today** rather than quoted, the
root cause was confirmed **from the pub cache instead of from the error text**, and the obvious
workaround was tested and refuted. Three measurements.

## B1. `flutter build web` → exit **1**, in 90.5 s

```
Compiling lib/main.dart for the Web...                             90.5s
Error: Failed to compile application for the Web.
```

Faster than §3's 470 s only because the rest of the program was already compiled; the failure is
identical. `Target dart2js failed`, **7 errors, every one of them inside a plugin**, none in `lib/`:

```
firebase_messaging_web-3.5.18/lib/src/interop/messaging_interop.dart:18,21,25
  Error: Type 'PromiseJsImpl' not found.                           (x3)
firebase_messaging_web-3.5.18/lib/src/interop/messaging.dart:35,43,49
  Error: Method not found: 'handleThenable'.
  Error: The method 'handleThenable' isn't defined for the type 'Messaging'.   (x2)
firebase_messaging_web-3.5.18/lib/src/interop/messaging.dart:119
  Error: The method 'dartify' isn't defined for the type 'MessagePayload'.
```

## B2. The cause, read off the two packages rather than inferred from the message

```bash
grep -rln "PromiseJsImpl\|handleThenable" /root/.pub-cache/.../firebase_core_web-2.18.1/lib
#   (no output — the helpers are not there)
grep -rn  "PromiseJsImpl\|handleThenable\|dartify" \
          /root/.pub-cache/.../firebase_messaging_web-3.5.18/lib/src/interop/*.dart
#   messaging.dart:35,43,49  handleThenable(...)
#   messaging.dart:119       dartify(jsObject.data)
#   messaging_interop.dart:18,21,25  PromiseJsImpl<...>
```

`firebase_messaging_web 3.5.18` uses three js-interop helpers that `firebase_core_web 2.18.1` — the
version the committed lockfile resolves — **does not define**. The pair is resolvable and not
compilable, for the web target only. That is a fact about the two packages on disk, independent of
any build.

## B3. **"Use a different entrypoint" does NOT work, and the generated file says why**

The tempting workaround is `flutter build web -t <some harness>.dart` that never imports Firebase.
It cannot work, and this is not an opinion:

```dart
// .dart_tool/flutter_build/<hash>/main.dart — "Generated file. Do not edit."
import 'package:store_go_app/main.dart' as entrypoint;
import 'web_plugin_registrant.dart' as pluginRegistrant;
...
  registerPlugins: () { pluginRegistrant.registerPlugins(); },
```

and `web_plugin_registrant.dart`, also generated, **unconditionally imports all fifteen web
plugins**, `firebase_messaging_web` among them. The registrant is generated from the project's
**plugin list**, not from what the entrypoint imports — so the broken plugin is compiled for *any*
`-t`. Changing that set means changing `pubspec.yaml`, which is frozen by owner decision.

**Consequence, restated:** of `P02-K15`'s three named ways to earn a visual-verification claim —
device, emulator, working web build — **all three are closed in this container**, each measured:
no device; `/dev/kvm` absent; web uncompilable at the pinned dependency set. The fix for the third
is a version bump belonging to the separately approved technical-upgrade workstream.

What was produced instead, and labelled as exactly what it is, is
`docs/evidence/route-1-slice-surfaces/` — eight real rasterised captures of the two surfaces this
lane built. Its README states plainly that they are **not** device verification and lists what they
cannot tell you.

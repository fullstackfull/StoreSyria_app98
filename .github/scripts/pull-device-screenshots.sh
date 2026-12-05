#!/usr/bin/env bash
#
# ROUTE 2, DEVICE SIDE — install the screenshot harness on the running emulator, wait for it to
# finish, and pull the PNGs off the device.
#
# This is the other half of `tool/device_screenshots/main.dart`. It runs INSIDE
# `reactivecircus/android-emulator-runner`'s `script:` input, which is the only point at which the
# emulator is up.
#
# WHY `run-as` AND NOT `adb pull`. The harness writes to the app's own data directory
# (`/data/data/<package>/ss-device-screens`). `adb pull` cannot read that path — it is owned by the
# app's uid — but `adb exec-out run-as <package> cat` can, for any DEBUGGABLE build, on every API
# level. The alternative was the app-specific external directory under `/sdcard/Android/data`,
# whose readability from the `shell` user has changed with scoped storage across API levels and
# differs between system images; the app's own data directory has not changed since `run-as`
# existed. `exec-out` rather than `shell` because `shell` allocates a pty that mangles binary.
#
# WHY THE EXPECTED COUNT IS NOT WRITTEN DOWN HERE. The harness prints
# `SURFACES <n> COMBINATIONS <m>` and `DONE written=<x> failed=<y>`, and this script multiplies the
# first pair and compares. The figure therefore lives in exactly one place — the code that owns the
# matrix — so adding a fifth surface cannot leave a stale number in a workflow or a script. This
# repository has paid for a duplicated figure more than once.
#
# USAGE
#   pull-device-screenshots.sh <apk> <output-dir> [package]
#
# ENVIRONMENT
#   SS_DEVICE_SHOTS_TIMEOUT   seconds to wait for the harness to finish (default 900)

set -euo pipefail

APK="${1:?usage: pull-device-screenshots.sh <apk> <output-dir> [package]}"
OUT="${2:?usage: pull-device-screenshots.sh <apk> <output-dir> [package]}"
PACKAGE="${3:-com.syriastore.app}"

# MUST MATCH `kDeviceShotsMarker` IN tool/device_screenshots/main.dart.
# `test/tooling/device_screenshot_harness_test.dart` asserts that it does: a marker that drifts
# turns the wait below into a silent timeout that reads like a hung emulator.
MARKER='SS-DEVICE-SHOTS'

TIMEOUT="${SS_DEVICE_SHOTS_TIMEOUT:-900}"

if [ ! -f "$APK" ]; then
  echo "::error::No APK at $APK. The build step did not produce one."
  exit 1
fi

mkdir -p "$OUT"
LOG="$OUT/logcat.txt"

echo "--- device ---"
adb wait-for-device
# DIAGNOSTICS, so `|| true` on every one. An image is only readable against the device that drew
# it — the API level, the ABI, the resolution and the density all belong in the log beside the
# captures. But `set -e` is in force, so a `wm` subcommand that is missing on some system image
# would abort the whole capture run over a line that was only ever informational.
adb shell getprop ro.build.version.sdk || true
adb shell getprop ro.product.cpu.abi || true
adb shell wm size || true
adb shell wm density || true

echo "--- install ---"
# `-t` allows a test-only APK; `-r` reinstalls over a cached AVD snapshot that already has it.
adb install -r -t "$APK"

echo "--- launch ---"
adb logcat -c || true
# A BIG RING BUFFER, so a long run cannot rotate the harness's own early lines -- including the
# `DIR` line everything below depends on -- out of the buffer before they are read.
adb logcat -G 16M || echo "(this device does not support -G; using the default buffer)"

# `am start` EXITS 0 ON FAILURE and prints `Error type 3` instead, so its output is checked rather
# than its status. The explicit component is tried first because it records in the log which
# activity was started; the launcher intent is the fallback, so renaming MainActivity cannot
# silently stop this script from launching anything.
start_output="$(adb shell am start -W -n "$PACKAGE/$PACKAGE.MainActivity" 2>&1 || true)"
echo "$start_output"

if printf '%s' "$start_output" | grep -qi 'error'; then
  echo "::warning::am start -n did not launch the activity; falling back to the launcher intent."
  adb shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1
fi

echo "--- waiting for the harness (timeout ${TIMEOUT}s) ---"
deadline=$(( $(date +%s) + TIMEOUT ))

# `adb logcat -d` -- DUMP AND EXIT -- ON EVERY POLL, NOT A STREAMING READER IN THE BACKGROUND.
# A streamed `adb logcat > file` is BLOCK-buffered by stdio because the destination is not a tty,
# so the file can sit empty for kilobytes while the run progresses normally: the wait goes blind
# and a healthy run is indistinguishable from a hang. (This project has measured the same hazard on
# the Laravel side, piping a long test suite through `tail`.) A `-d` dump exits, which flushes, so
# every poll sees everything the device has logged. Re-dumping the whole buffer each time also
# leaves `logcat.txt` complete at the end, with no duplicated lines from a second reader.
while true; do
  adb logcat -d -v time > "$LOG" 2>&1 || true

  if grep -q "$MARKER DONE" "$LOG"; then
    break
  fi

  if grep -q 'FATAL EXCEPTION' "$LOG"; then
    echo "::error::The harness process crashed on the device."
    grep -A 30 'FATAL EXCEPTION' "$LOG" | head -60
    exit 1
  fi

  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "::error::The harness did not print '$MARKER DONE' within ${TIMEOUT}s."
    echo "Last 80 lines of logcat:"
    tail -80 "$LOG" || true
    exit 1
  fi

  sleep 5
done

echo "--- harness output ---"
grep "$MARKER" "$LOG" | sed 's/\r$//'

strip_cr() { tr -d '\r'; }

DONE_LINE="$(grep -m1 "$MARKER DONE" "$LOG" | strip_cr)"
COUNT_LINE="$(grep -m1 "$MARKER SURFACES" "$LOG" | strip_cr)"
DEVICE_DIR="$(sed -n "s/.*$MARKER DIR \(.*\)$/\1/p" "$LOG" | head -1 | strip_cr)"

if [ -z "$DEVICE_DIR" ]; then
  echo "::error::The harness never printed its output directory ('$MARKER DIR ...')."
  exit 1
fi

echo "--- pulling from $DEVICE_DIR ---"
# `run-as` cds to the app's home directory and runs with the app's uid. A non-debuggable build
# refuses here, which is why the workflow builds a DEBUG apk.
device_files="$(adb exec-out run-as "$PACKAGE" ls "$DEVICE_DIR" | strip_cr)"

if [ -z "$device_files" ]; then
  echo "::error::$DEVICE_DIR is empty on the device."
  exit 1
fi

pulled=0

# UNQUOTED ON PURPOSE: `ls` gives one name per line and the loop wants them split. Every name was
# written by the harness from a kebab-case surface plus fixed tokens — a test asserts the
# kebab-case — so none can contain whitespace.
# shellcheck disable=SC2086
for name in $device_files; do
  if adb exec-out run-as "$PACKAGE" cat "$DEVICE_DIR/$name" > "$OUT/$name"; then
    echo "  $name  $(wc -c < "$OUT/$name") bytes"
    pulled=$(( pulled + 1 ))
  else
    echo "::error::could not read $DEVICE_DIR/$name off the device"
    exit 1
  fi
done

echo "--- framebuffer ---"
# A TRUE FRAMEBUFFER CAPTURE, and it is here for a reason the PNGs above cannot serve. Those are
# `RenderRepaintBoundary.toImage()` — a real rasterisation by the real device of the real widget
# tree, but of the FLUTTER VIEW only. This one is the whole window, status bar and all, and it is
# the evidence that an Android device ran this app rather than a rasteriser on the host. The
# harness deliberately stays alive after `DONE` so that the last combination is still on screen.
#
# GUARDED, AND THE FILE REMOVED ON FAILURE. It is corroborating evidence, not the deliverable, so
# it must not abort a run that already has sixteen captures in hand. And a zero-byte PNG left
# behind would be UPLOADED — the artifact globs `*.png` — for somebody to open and find nothing.
if adb exec-out screencap -p > "$OUT/device-framebuffer.png"; then
  echo "  device-framebuffer.png  $(wc -c < "$OUT/device-framebuffer.png") bytes"
else
  echo "::warning::screencap failed; the matrix captures are unaffected."
  rm -f "$OUT/device-framebuffer.png"
fi

echo "--- verdict ---"
echo "$COUNT_LINE"
echo "$DONE_LINE"

surfaces="$(printf '%s\n' "$COUNT_LINE" | sed -n 's/.*SURFACES \([0-9]\{1,\}\) COMBINATIONS \([0-9]\{1,\}\).*/\1/p')"
combinations="$(printf '%s\n' "$COUNT_LINE" | sed -n 's/.*SURFACES \([0-9]\{1,\}\) COMBINATIONS \([0-9]\{1,\}\).*/\2/p')"
written="$(printf '%s\n' "$DONE_LINE" | sed -n 's/.*written=\([0-9]\{1,\}\).*/\1/p')"
failed="$(printf '%s\n' "$DONE_LINE" | sed -n 's/.*failed=\([0-9]\{1,\}\).*/\1/p')"

if [ -z "$surfaces" ] || [ -z "$combinations" ] || [ -z "$written" ] || [ -z "$failed" ]; then
  echo "::error::Could not parse the harness's own counts. Its output format changed; fix this script."
  exit 1
fi

expected=$(( surfaces * combinations ))

echo "expected $expected  written $written  failed $failed  pulled $pulled"

if [ "$failed" -ne 0 ]; then
  echo "::error::$failed of $expected captures failed on the device. See the FAILED lines above and manifest.json."
  exit 1
fi

if [ "$written" -ne "$expected" ]; then
  echo "::error::The harness wrote $written captures but its own matrix is $surfaces x $combinations = $expected."
  exit 1
fi

# A FLOOR, NOT AN EQUALITY, and the asymmetry is deliberate. `pulled` counts everything in the
# device directory, which is the matrix captures PLUS manifest.json — so it should be expected+1,
# and asserting equality would fail the moment the harness writes one more bookkeeping file.
# `device-framebuffer.png` is not in that count: it is written on the host, after this.
if [ "$pulled" -lt "$expected" ]; then
  echo "::error::Only $pulled files came off the device for $expected captures plus a manifest."
  exit 1
fi

echo "::notice::$expected device captures pulled: $surfaces surfaces x $combinations combinations (ar/en, light/dark)."

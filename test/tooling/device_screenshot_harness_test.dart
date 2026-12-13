// THE GUARDS ON ROUTE 2 — the emulator job and the harness it drives.
// =================================================================================================
//
// `tool/device_screenshots/main.dart` is an APP ENTRYPOINT, so no test runner executes it and
// nothing in this repository can assert what it draws without an emulator, which no container
// here has. What CAN be asserted is everything that makes the job meaningful when it does run,
// and every case below exists because the alternative failure is SILENT:
//
//   * the matrix really is ar/en x light/dark — a job that captured one locale would satisfy
//     "screenshots exist" while unblocking nothing, and `P2.5-I-02`'s whole point is the four
//     combinations;
//   * the file names match the host goldens' and the Laravel captures' convention, so the three
//     evidence sets line up instead of being three populations nobody can compare;
//   * the marker the harness prints is the marker the pull script greps for — drift there turns
//     the CI wait into a 15-minute timeout that reads like a hung emulator;
//   * `test/support/list_page_fixtures.dart` still has NO imports, because the device entrypoint
//     compiles it into an APK and one `flutter_test` import there breaks the build of a job that
//     cannot be built here;
//   * the job is pinned, cached, advisory, and uploads rather than asserts.
//
// THE PRECEDENT IS `test/golden/golden_infrastructure_test.dart`, which guards route 1's CI wiring
// the same way, and the trap it records applies here verbatim: THE PROSE MUST NOT BE SEARCHED.
// ci.yml's own comments discuss `continue-on-error`, `--enforce-lockfile` and the action SHAs at
// length, so a whole-file `contains` would pass against this file's explanation of the thing it is
// checking. Comments are stripped before every assertion below.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../tool/device_screenshots/main.dart';
import '../support/source_tree.dart';

/// ci.yml with its comment lines removed. See the header.
String _codeOnly(String yaml) => yaml
    .split('\n')
    .where((String line) => !line.trimLeft().startsWith('#'))
    .join('\n');

/// The body of one job, from its key to the next top-level job key or EOF.
///
/// SCOPED, for the reason `golden_infrastructure_test.dart` records: asking whether a string
/// appears ANYWHERE in ci.yml answers a different question from the one being asked, and an
/// unrelated job can satisfy or break it.
String _jobBody(String code, String job) {
  final int start = code.indexOf('\n  $job:');

  if (start == -1) return '';

  final RegExp nextJob = RegExp(r'\n  [a-z][a-z0-9-]*:\n');
  final int next = nextJob.firstMatch(code.substring(start + 1))?.start ?? -1;

  return next == -1 ? code.substring(start) : code.substring(start, start + 1 + next);
}

void main() {
  final String root = packageRoot().path;

  late String workflow;
  late String code;
  late String job;
  late String script;

  setUp(() {
    workflow = File('$root/.github/workflows/ci.yml').readAsStringSync();
    code = _codeOnly(workflow);
    job = _jobBody(code, 'device-screenshots');
    script = File('$root/.github/scripts/pull-device-screenshots.sh').readAsStringSync();
  });

  group('the capture matrix', () {
    test('is exactly the four combinations this project checks everything in', () {
      expect(kDeviceCombinations.length, 4);

      expect(
        kDeviceCombinations.map((DeviceCombination c) => c.goldenName).toList(),
        <String>['light-ltr', 'light-rtl', 'dark-ltr', 'dark-rtl'],
        reason: 'the device set must be the same four cells as test/golden/, in the same order, or '
            'a device capture cannot be put beside its host baseline',
      );
    });

    test('covers both languages and both themes, in both directions', () {
      expect(
        kDeviceCombinations.map((DeviceCombination c) => c.language).toSet(),
        <String>{'ar', 'en'},
        reason: 'a capture set with one language does not unblock the RTL visual pass, which is '
            'most of what P2.5-I-02 and G1 are for',
      );
      expect(kDeviceCombinations.where((DeviceCombination c) => c.dark).length, 2);
      expect(
        kDeviceCombinations.where((DeviceCombination c) => c.direction == 'rtl').length,
        2,
      );
    });

    test('derives the locale as the app resolves it, not as a bare language code', () {
      for (final DeviceCombination combination in kDeviceCombinations) {
        // GetX matches its translation map on the FULL locale: `TranslationService.locales` are
        // `ar_AE` and `en_US`, so a bare `Locale('ar')` misses every key and an Arabic capture
        // freezes English identifiers.
        expect(combination.locale.countryCode, isNotNull,
            reason: '${combination.goldenName} has no country code');
        expect(combination.locale.languageCode, combination.language);
      }
    });

    test('the theme flag and the theme name cannot disagree', () {
      for (final DeviceCombination combination in kDeviceCombinations) {
        expect(combination.dark, combination.theme == 'dark',
            reason: '${combination.goldenName} says "${combination.theme}" but dark='
                '${combination.dark}; a capture named dark that renders light is the worst '
                'possible evidence');
      }
    });
  });

  group('the capture file names', () {
    test('are the convention the host captures and the Laravel set already use', () {
      // `captureName()` in test/support/screen_harness.dart: <surface>_<lang>_<dir>_<theme>.
      expect(
        kDeviceCombinations
            .map((DeviceCombination c) => deviceCaptureName('orders-screen', c))
            .toList(),
        <String>[
          'orders-screen_en_ltr_light',
          'orders-screen_ar_rtl_light',
          'orders-screen_en_ltr_dark',
          'orders-screen_ar_rtl_dark',
        ],
      );
    });

    test('are unique across the whole matrix', () {
      final List<String> names = <String>[
        for (final DeviceSurface surface in kDeviceSurfaces)
          for (final DeviceCombination combination in kDeviceCombinations)
            deviceCaptureName(surface.name, combination),
      ];

      expect(names.toSet().length, names.length,
          reason: 'two cells would write to the same PNG and the second would silently overwrite '
              'the first, so the artifact would be short and nothing would say so');
    });
  });

  group('the surfaces', () {
    test('are whole screens, named the way test/golden/ names the same ones', () {
      expect(kDeviceSurfaces, isNotEmpty);

      for (final DeviceSurface surface in kDeviceSurfaces) {
        expect(surface.name, matches(RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$')),
            reason: '"${surface.name}" is not kebab-case, so it will not sort with the host set');
        expect(surface.name, endsWith('-screen'),
            reason: 'a COMPONENT capture adds nothing here — the host golden harness already does '
                'components, and the row\'s gap is a whole screen with a device frame');
      }
    });

    test('every surface this harness claims is also a host golden surface', () {
      // THE DEVICE SET IS A COMPARISON, NOT A NEW POPULATION. If a surface exists here and
      // nowhere in test/golden/, there is no host baseline to read the device capture against.
      final String goldens =
          File('$root/test/golden/screen_golden_test.dart').readAsStringSync();

      for (final DeviceSurface surface in kDeviceSurfaces) {
        expect(goldens, contains("'${surface.name}'"),
            reason: '${surface.name} has no counterpart in screen_golden_test.dart');
      }
    });

    test('the shared fixtures stay compilable into an app', () {
      // THE PREMISE OF THE WHOLE HARNESS. tool/device_screenshots/main.dart imports
      // test/support/list_page_fixtures.dart so the device set and the host set photograph the
      // same payloads — that file's own header is the argument, and this project has twice frozen
      // a baseline against a near-miss fixture key. It can only be imported from an app
      // entrypoint while it stays free of test-only imports: one `package:flutter_test` there and
      // `flutter build apk` fails in a job that cannot be built in this container, so the failure
      // would arrive on a pull request with no local reproduction.
      final List<String> imports = File('$root/test/support/list_page_fixtures.dart')
          .readAsLinesSync()
          .where((String line) => line.trimLeft().startsWith('import '))
          .toList();

      expect(imports, isEmpty,
          reason: 'list_page_fixtures.dart has acquired an import, so the device screenshot '
              'entrypoint may no longer build: $imports');
    });
  });

  group('the harness and the pull script agree', () {
    test('on the marker every log line carries', () {
      expect(script, contains("MARKER='$kDeviceShotsMarker'"),
          reason: 'the script greps for a different marker than the harness prints, so its wait '
              'for "DONE" can only ever time out — and a timeout reads like a hung emulator');
    });

    test('on the lines the script parses out of logcat', () {
      // The harness prints DIR / SURFACES..COMBINATIONS / WROTE / FAILED / MANIFEST / DONE, and
      // the script's verdict is built from three of them. Naming them here means renaming one in
      // the harness fails a test rather than a job.
      for (final String token in <String>['DIR', 'SURFACES', 'DONE', 'written=', 'failed=']) {
        expect(script, contains(token),
            reason: 'the script no longer reads "$token" out of the harness output');
      }
    });

    test('the expected capture count is computed, never written down', () {
      // A DUPLICATED FIGURE IS ONLY SAFE IF SOMETHING CHECKS IT, and this repository has paid for
      // that repeatedly. The script multiplies the harness's own `SURFACES n COMBINATIONS m`, so
      // adding a fifth surface cannot leave a stale count in a script or a workflow.
      //
      // ENUMERATE THE SAFE SHAPE, DO NOT HUNT FOR A DANGEROUS SPELLING — and this assertion is the
      // worked example, because its first two forms were both wrong in the same way. The blunt
      // version asked whether the number `16` appeared anywhere in the job, and it FAILED AGAINST
      // A CORRECT JOB: the upload-artifact pin `ea165f8d65b6...` contains `16`. Dropping `uses:`
      // lines fixed that and then broke again the moment the pull script gained
      // `adb logcat -G 16M`, which is a ring-buffer size and not a capture count. A list of
      // dangerous spellings is always short by the one nobody thought of.
      //
      // So this names the SAFE shape instead: the three verdicts compare the DERIVED variables,
      // and no verdict over those variables compares against a numeric literal. `failed` is
      // deliberately outside that rule — `-ne 0` is exactly what it should say.
      expect(script, contains(r'expected=$(( surfaces * combinations ))'),
          reason: 'the script no longer derives the expected count from the harness output');
      expect(script, contains(r'[ "$failed" -ne 0 ]'));
      expect(script, contains(r'[ "$written" -ne "$expected" ]'),
          reason: 'the written-count verdict no longer compares against the derived expectation');
      expect(script, contains(r'[ "$pulled" -lt "$expected" ]'),
          reason: 'the pulled-count verdict no longer compares against the derived expectation');

      final RegExp literalComparison =
          RegExp(r'"\$(written|expected|pulled)"\s+-(eq|ne|lt|gt|le|ge)\s+[0-9]');

      expect(literalComparison.hasMatch(script), isFalse,
          reason: 'a verdict in the pull script compares a capture count against a numeric '
              'literal. It must compare against the expectation derived from the harness output');

      // And the job passes the script no count at all: an apk, an output directory, nothing else.
      //
      // THE WHOLE LINE, NOT `contains`. A `contains` of the two-argument invocation PASSED against
      // a job mutated to pass `… "$SHOTS_DIR" 16` — because the mutated line still contains the
      // unmutated prefix. Found by running that mutation; a prefix match cannot see an appended
      // argument, which is the whole thing this assertion is for.
      final String invocation = job
          .split('\n')
          .firstWhere(
            (String line) => line.contains('pull-device-screenshots.sh'),
            orElse: () => '',
          )
          .trim();

      expect(
        invocation,
        r'script: ./.github/scripts/pull-device-screenshots.sh "$HARNESS_APK" "$SHOTS_DIR"',
        reason: 'the workflow passes the pull script something other than exactly the apk and the '
            'output directory — a count passed in here would be a second copy of the figure',
      );
    });

    test('the script is executable', () {
      final ProcessResult result = Process.runSync(
        'test',
        <String>['-x', '$root/.github/scripts/pull-device-screenshots.sh'],
      );

      expect(result.exitCode, 0,
          reason: 'a workflow `script:` that is not executable fails with "Permission denied", '
              'which looks like an emulator problem');
    });
  });

  group('devicePackageName', () {
    // THE ONE PIECE OF REAL LOGIC IN THE HARNESS THAT CAN BE TESTED WITHOUT A DEVICE, and it
    // decides WHERE the captures are written — so a mistake here is sixteen pictures nobody can
    // find, reported as "the directory is empty on the device".
    //
    // `/proc/self/cmdline` is NUL-separated, and Dart's `readAsStringSync` hands back the WHOLE
    // file including the trailing NUL and any further argv entries. An Android app's first field
    // is its process name, which is the package, except for a secondary process where it carries
    // a `:suffix`.

    test('takes the first NUL-separated field', () {
      expect(devicePackageName('com.syriastore.app\u0000'), 'com.syriastore.app');
    });

    test('drops a secondary-process suffix', () {
      // A `:suffix` process writing to `/data/data/com.syriastore.app:remote/...` would be a path
      // that does not exist, and `createSync` would fail with a filesystem error rather than
      // anything that names the cause.
      expect(devicePackageName('com.syriastore.app:remote\u0000'), 'com.syriastore.app');
    });

    test('tolerates no NUL at all', () {
      expect(devicePackageName('com.syriastore.app'), 'com.syriastore.app');
    });

    test('ignores argv entries after the first', () {
      expect(
        devicePackageName('com.syriastore.app\u0000--extra-arg\u0000'),
        'com.syriastore.app',
      );
    });

    test('reports an empty cmdline as empty, so the caller can refuse by name', () {
      // `_outputDirectory` throws a StateError naming /proc/self/cmdline on this. Returning
      // something plausible instead would write to `/data/data//ss-device-screens`.
      expect(devicePackageName(''), isEmpty);
      expect(devicePackageName('\u0000'), isEmpty);
    });
  });

  group('DeviceApiStub', () {
    // THE NETWORK SEAM THE WHOLE HARNESS RESTS ON. If the stub does not answer, each screen
    // renders an error state or an empty list against a host that is not there — and sixteen
    // pictures of nothing get uploaded for somebody to review. It is plain Dart, so it can be
    // driven here even though the screens cannot.

    test('answers a matching path fragment with the rule body', () async {
      final DeviceApiStub stub = DeviceApiStub()
        ..on('customerlist', <String, Object?>{'status': 1, 'data': <Object?>[]});

      final http.Response response = await stub
          .client()
          .get(Uri.parse('https://example.test/api/customerlist?store_id=7'));

      expect(response.statusCode, 200);
      expect(response.headers['content-type'], contains('application/json'));
      expect(jsonDecode(response.body), <String, Object?>{'status': 1, 'data': <Object?>[]});
    });

    test('records the query string, not only the path', () async {
      // A screen that fetched nothing and a screen whose fetch was never intercepted look
      // identical on screen, so `calls` is what tells them apart — and the page, the status
      // filter and the date range all live in the query. The host harness records measuring
      // exactly this: a rule keyed on `page=2` answered correctly while the assertion that the
      // request had happened was false.
      final DeviceApiStub stub = DeviceApiStub()..on('orderlist', <String, Object?>{'status': 1});

      await stub.client().get(Uri.parse('https://example.test/api/orderlist?page=2'));

      expect(stub.calls.single, 'GET /api/orderlist?page=2');
      expect(stub.sawRequestFor('page=2'), isTrue);
      expect(stub.sawRequestFor('orderlist'), isTrue);
      expect(stub.sawRequestFor('productlist'), isFalse);
    });

    test('matches rules in the order they were added', () async {
      final DeviceApiStub stub = DeviceApiStub()
        ..on('orderlist', <String, Object?>{'which': 'first'})
        ..on('order', <String, Object?>{'which': 'second'});

      final http.Response response =
          await stub.client().get(Uri.parse('https://example.test/api/orderlist'));

      expect((jsonDecode(response.body) as Map<String, Object?>)['which'], 'first',
          reason: 'a narrower rule added first must win, or a broad fragment silently shadows it');
    });

    test('answers an unmatched request with a SHAPED 200, not an error', () async {
      // DELIBERATE, and the reason is in the harness: several screens fire secondary fetches this
      // harness has no opinion about. Answering those with a 404 or an error body paints an error
      // state over a screen whose main list is correct, and the capture then shows a defect the
      // product does not have.
      final DeviceApiStub stub = DeviceApiStub();

      final http.Response response =
          await stub.client().get(Uri.parse('https://example.test/api/something-else'));

      expect(response.statusCode, 200);
      expect(jsonDecode(response.body),
          <String, Object?>{'status': 1, 'data': <String, Object?>{}});
    });

    test('reset clears both the rules and the call log', () async {
      // CALLED BETWEEN EVERY SHOT. Without it, shot two answers shot one's endpoints and
      // `sawRequestFor` is satisfied by shot one's request — so the premise check that is
      // supposed to prove this screen fetched would pass for the previous screen's fetch.
      final DeviceApiStub stub = DeviceApiStub()
        ..on('couponlist', <String, Object?>{'status': 1});

      await stub.client().get(Uri.parse('https://example.test/api/couponlist'));
      expect(stub.calls, hasLength(1));

      stub.reset();

      expect(stub.calls, isEmpty);
      expect(stub.sawRequestFor('couponlist'), isFalse);

      final http.Response response =
          await stub.client().get(Uri.parse('https://example.test/api/couponlist'));

      expect(jsonDecode(response.body),
          <String, Object?>{'status': 1, 'data': <String, Object?>{}},
          reason: 'the rule survived reset, so a later shot would be answered by an earlier '
              'shot\'s fixture');
    });

    test('encodes a String body as-is and a Map as JSON', () async {
      final DeviceApiStub stub = DeviceApiStub()..on('raw', '{"hand":"written"}');

      final http.Response response =
          await stub.client().get(Uri.parse('https://example.test/api/raw'));

      expect(response.body, '{"hand":"written"}');
    });

    test('carries a non-200 status when a rule asks for one', () async {
      final DeviceApiStub stub = DeviceApiStub()
        ..on('boom', <String, Object?>{'status': 0}, status: 500);

      final http.Response response =
          await stub.client().get(Uri.parse('https://example.test/api/boom'));

      expect(response.statusCode, 500);
    });
  });

  group('the device-screenshots job', () {
    test('exists', () {
      expect(job, isNot(isEmpty), reason: 'the device-screenshots job is gone from ci.yml');
    });

    test('is ADVISORY, and says so in its own name', () {
      expect(job, contains('continue-on-error: true'),
          reason: 'branch protection is the repository owner\'s (P01-LEDGER-OWN-06), and nothing '
              'in this job has ever run. Until the owner makes it required it must annotate '
              'rather than fail');
      expect(job, contains('advisory'),
          reason: 'the job name must say advisory, so a reader of a green run knows this check '
              'did not vote. A REQUIRED check that is also continue-on-error reports success '
              'whatever it found, which is worse than not having it');
    });

    test('pins every action to a commit SHA with its version in a trailing comment', () {
      final Iterable<RegExpMatch> uses =
          RegExp(r'uses:\s*(\S+)').allMatches(job);

      expect(uses, isNotEmpty);

      for (final RegExpMatch match in uses) {
        final String ref = match.group(1)!;

        expect(ref, matches(RegExp(r'^[\w./-]+@[0-9a-f]{40}$')),
            reason: '$ref is not pinned to a 40-character commit SHA. A version tag is mutable: '
                'whoever controls the action repository can move it to code nobody here reviewed, '
                'with this checkout and an emulator in reach');
      }

      // The VERSION the SHA resolved from, so a human can re-resolve it. These are on the raw
      // file, because that is where a trailing comment lives.
      expect(workflow, contains('# v2.38.0'),
          reason: 'the emulator action\'s resolved tag is no longer recorded beside its SHA');
    });

    test('uses the emulator action, pinned at the audited commit', () {
      expect(
        job,
        contains(
          'reactivecircus/android-emulator-runner@a421e43855164a8197daf9d8d40fe71c6996bb0d',
        ),
        reason: 'v2.38.0 is an ANNOTATED tag, so `git ls-remote`\'s first column is the TAG '
            'object (c9c93e6b...) and the commit is the peeled `^{}` value. A `uses:` ref must be '
            'the commit',
      );
    });

    test('caches the AVD, keyed on the system image it actually boots', () {
      expect(job, contains('actions/cache@'),
          reason: 'without an AVD cache this job cold-creates and boots an emulator on every run');
      expect(job, contains(r'~/.android/avd/*'));
      expect(job, contains(r"key: avd-${{ env.EMULATOR_API_LEVEL }}"),
          reason: 'the cache key must carry the api level, target and arch, or a cached AVD will '
              'be restored for a system image it was not created with');
      expect(job, contains("cache-hit != 'true'"),
          reason: 'the AVD creation step must be skipped on a cache hit, which is the whole point');
    });

    test('runs the pinned Flutter and the committed lockfile, like every other job here', () {
      expect(job, contains(r'flutter-version: ${{ env.FLUTTER_VERSION }}'),
          reason: 'a capture is only comparable against a known SDK, and FLUTTER_VERSION is '
              'pinned at the top of this file for exactly that reason');
      expect(job, contains('flutter pub get --enforce-lockfile'),
          reason: 'a bare `pub get` re-resolves and rewrites pubspec.lock, so this job would '
              'photograph a package set nobody committed');
    });

    test('builds a DEBUG apk, from the harness entrypoint', () {
      expect(job, contains('flutter build apk --debug'),
          reason: 'a RELEASE packaging task fails without android/key.properties by design '
              '(SEC-21/R7-01) and no runner has the keystore. A debug build is also what makes '
              '`adb exec-out run-as` able to read the captures off the device');
      expect(job, contains('tool/device_screenshots/main.dart'),
          reason: 'the job no longer names the harness entrypoint');
      expect(job, isNot(contains('--release')),
          reason: 'this job must never attempt a release build');
    });

    test('uploads the images rather than committing them, and fails on an empty artifact', () {
      expect(job, contains('upload-artifact'));
      expect(job, contains('if-no-files-found: error'),
          reason: 'a capture run that produced nothing must fail loudly instead of uploading an '
              'empty artifact for somebody to "review"');
      expect(job.contains('git commit') || job.contains('git push'), isFalse,
          reason: 'this job must not commit what it captured: these are evidence for a human, and '
              'committing one as a baseline would freeze whatever the device drew');
    });

    test('does not weaken any existing gate', () {
      // The blocking job's bars live in `analyze-and-test`. Asserting they are untouched here is
      // cheap and catches the most tempting shortcut: making a new job pass by lowering an old one.
      final String analyze = _jobBody(code, 'analyze-and-test');

      expect(analyze, contains('flutter analyze --no-fatal-infos'));
      expect(analyze, contains('run: flutter test --reporter expanded'));
      expect(analyze, contains('flutter pub get --enforce-lockfile'));
      expect(code, isNot(contains('--no-fatal-warnings')),
          reason: 'the warnings bar is deliberately zero rather than non-fatal');
      expect(code, isNot(contains('--exclude-tags')));
    });

    test('the proposal that asked for this job no longer records it as missing', () {
      // THIS JOB WAS BUILT ON 2026-12-03 AND THE OWNER-FACING DOCUMENT THAT PROPOSED IT WENT ON
      // LISTING «ولا وظيفة محاكي في CI» AS A MEASURED GAP FOR TEN DAYS, while its §5 asked the
      // owner to approve a route that needs no approval and was already taken. Nothing could
      // notice: every case above reads `ci.yml`, and the proposal is read by a person. The ledger
      // row in the Laravel repository went stale the same way and dispatched this job a second
      // time, which is what a lane then nearly rebuilt.
      //
      // The tie is deliberately one-directional -- the job existing is what obliges the document
      // to say so -- and it is keyed on two strings the JOB itself carries, so a rename fails here
      // and in 'is ADVISORY, and says so in its own name' together. The document's 2026-11-05
      // measurement stays verbatim; what is asserted is that the correction beside it is there.
      final File proposal =
          File('$root/docs/PHASE-2.5-FLUTTER-RENDERING-EVIDENCE-BLOCKER-AR.md');

      expect(proposal.existsSync(), isTrue,
          reason: 'premise: the proposal this job answers is at ${proposal.path}');

      final String text = proposal.readAsStringSync();

      expect(text, contains('Device screenshots (Android emulator, advisory)'),
          reason: 'the document that asked for an emulator job does not name the emulator job '
              'that exists. A reader of its §1 would still be told there is none, and a lane '
              'reading its §5 would take route 2 a second time');
      expect(text, contains('tool/device_screenshots/main.dart'),
          reason: 'the document must say HOW this job drives the app, because it proposed '
              '`integration_test/` and that directory is deliberately still absent: the job '
              'builds an APK of the harness entrypoint instead');
    });
  });
}

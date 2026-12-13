/// A SCREEN-LEVEL TEST HARNESS — pump a real merchant screen, with the network under control and
/// without ever hanging.
/// =================================================================================================
///
/// WHAT WAS IN THE WAY, AND WHAT EACH PIECE HERE ANSWERS.
///
/// `test/ui/setting_gate_rendering_test.dart` recorded the blocker: screens "fire
/// `getTopOrderData()`, `_fetchInitialData()` and `getDeliveryBoysData()` themselves, in
/// `initState` and a post-frame callback — an `onInit` override touches none of them, the calls
/// reach the network, and their failure toasts leave GetX timers pending so `pumpAndSettle` hangs
/// for reasons unrelated to any gate." Only `SettingScreen` could be pumped, and only because it
/// builds through `GetBuilder<ThemeController>(init: ThemeController())` and constructs its own.
///
/// Four things were MEASURED before this file was written, and each one decided a design choice.
///
/// 1. THE NETWORK SEAM IS `runWithClient`, AND IT COSTS NO PRODUCTION CHANGE.
///    `lib/network/network.dart` calls the top-level `http.get` / `http.post`, which resolve their
///    `Client` from a zone value. `package:http` warns that "Flutter does not guarantee that
///    callbacks are executed in a particular Zone", so this was measured rather than assumed: a
///    `MockClient` installed with `runWithClient` DOES receive a request started from a
///    `WidgetsBinding.instance.addPostFrameCallback` inside `initState` —
///    `hits=1 [GET /api/admin/customerlist]`. That is the whole fetch path the blocker names.
///
///    The alternative was swapping each controller's repository field. It is NOT universal: of 23
///    repository fields across the controllers, **8 are `final`** — `OrderController`'s three among
///    them — so that seam would have needed production edits to reach the screens that matter most.
///    This one reaches every controller through one mechanism, and changes no shipped code.
///
/// 2. `pumpAndSettle` CANNOT WORK HERE, AND THE REASON IS NOT GETX TIMERS.
///    The loading state is a shimmer, and `lib/view/new_widgets/shimmer.dart:76` is
///    `_controller.repeat(min: -0.5, max: 1.5, period: ...)` — an animation that never ends. While
///    a screen is loading the tree therefore never reaches quiescence, so `pumpAndSettle` has
///    nothing to settle to. Every helper below pumps a BOUNDED number of frames and returns.
///
/// 3. THE FAILURE PATH DOES NOT LEAVE A PENDING TIMER, measured on a 500. The toast is
///    `Get.snackbar` with `duration: 4s` and a 350ms animation (`app_snackbar.dart:52-80`), and it
///    drains cleanly when the fake clock is advanced past it — which is what [drainToasts] does.
///    Nothing about production toast behaviour is changed; the test waits the clock out.
///
/// 4. A SCREEN NEEDS `StoreChangeService` REGISTERED. Six controllers call
///    `StoreChangeService.instance.register(...)` in `onInit`, and `main.dart:55` is the only place
///    it is put. Without it the first pump throws `"StoreChangeService" not found` — which is what
///    the first probe did.
///
/// WHAT THIS HARNESS DELIBERATELY DOES NOT DO. It does not stub a controller, override `onInit` or
/// inject a fake repository, because each of those tests something other than the screen. It puts
/// the REAL controller in front of a controlled network and renders what the merchant sees.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:store_go_app/core/controller/setting_controller/theme_controller.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/main.dart' as app;
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/translations/translation_service.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'golden_harness.dart';

// =================================================================================================
//  ONE-TIME SETUP
// =================================================================================================

Directory? _storageDir;

/// The PATH the mocked `path_provider` channel answers with, kept for the life of the PROCESS.
///
/// P06-WS8-FLAKE-01. THIS USED TO BE READ OFF `_storageDir!`, AND THAT WAS AN INTERMITTENT
/// FAILURE OF THE BLOCKING `flutter test` GATE — roughly one run of `test/screens/` in ten,
/// measured over ten captured runs, on a DIFFERENT test name each time.
///
/// `get_storage` finishes every flush with `_madeBackup()`, which is `_getFile(true).then(...)`
/// and is awaited by nothing (`storage/io.dart:44-54`). `_getFile` asks this channel for the
/// documents directory. So a write that is still in flight when `disposeScreenHarness()` nulls
/// `_storageDir` reaches a handler that throws on `!`, the throw comes back as
/// `PlatformException(error, Null check operator used on a null value)`, and because nothing
/// awaits `_madeBackup()` it is an UNHANDLED ASYNC ERROR — which `flutter_test` charges to
/// whichever test in the file is still open. The captured failure shows it arriving after
/// `(tearDownAll)`, which is why the name moved from run to run and why re-running was green.
///
/// Keeping the path is the whole repair: the DIRECTORY may still be deleted, because
/// `_getFile` re-creates it with `createSync(recursive: true)`, so a late write lands in a
/// throwaway directory under the OS temp root instead of raising. Every other `path_provider`
/// mock in this repository already captures a non-nullable local and so was never exposed.
///
/// Pinned by test/support/screen_harness_teardown_race_test.dart.
String? _storageDirPath;

/// Whether [initScreenHarness] has run. [pumpScreen] refuses to mount without it.
///
/// WHY THIS IS A HARD FAILURE AND NOT A DOCUMENTED CONVENTION. The last line of
/// [initScreenHarness] is `loadAppFonts()`, and a capture taken without it is not an error --
/// it is a perfectly valid PNG in which every glyph is the test font's filled box. Layout,
/// direction and colour all still read correctly, so the image looks like evidence and gets
/// filed as evidence; only a side-by-side with an older capture shows the text never rendered.
///
/// MEASURED: a new capture file was written without a `setUpAll`, and all twenty of its images
/// came back in tofu while the gallery's captures from the day before, through this same
/// function, rendered Tajawal. Every other capture file in `test/` calls this, so the guard
/// costs nothing and closes the one way the set can go quietly wrong.
bool _harnessReady = false;

/// HOW MANY TIMES A TEST HAS REACHED PAST THE STUB TO A REAL `HttpClient`.
///
/// THE ESCAPE THIS COUNTS IS THIS HARNESS'S WORST FAILURE MODE, and it is SILENT. [pumpScreen]
/// installs the stub with `http.runWithClient`, which is a zone value, so any fetch started after
/// that call returns -- a tap that opens a sheet, a scroll that loads page two -- runs in the
/// original zone and goes to the real client. The app's network layer catches the resulting
/// `SocketException` and logs it as `STATUS CODE: 400 / (empty response)`, so the SCREEN renders
/// its error or empty state and the test goes on to judge that while reporting on the surface it
/// named.
///
/// MEASURED, four surfaces, all of them passing at the time: the announcement help sheet was
/// judging an error banner, and the delivery-man, customer and product pickers were each judging
/// an empty list -- `api.calls` was `[]` for all three. One of those, once its rows existed,
/// turned out to be throwing a framework assertion on every row.
///
/// `HttpOverrides.global` CATCHES IT WHEREVER IT HAPPENS, which no zone-scoped instrument can: it
/// is consulted when `package:http`'s `IOClient` builds its `HttpClient`, so it sees the escape
/// even though the escape is defined by being outside the zone. Counting rather than throwing is
/// deliberate -- the app catches broadly, so a throw here would be swallowed into the same 400
/// that hides the problem.
///
/// AND IT DELEGATES, WHICH IS THE WHOLE REASON THIS IS SAFE. `TestWidgetsFlutterBinding` installs
/// its OWN `HttpOverrides.global`, which is what turns an escaped request into `400` with an empty
/// body rather than a real socket -- that 400 in the logs is flutter_test, not the server.
/// Replacing it would hand escaped requests the real network. So the previous override is captured
/// from `HttpOverrides.current` and asked for the client; `super` is only the fallback for a host
/// that installed none. There is no `HttpOverrides.global` GETTER, which is why `current` is read
/// instead.
///
/// Assert on it with [expectNoRealNetwork] after driving a surface whose content comes from a
/// fetch. It is reset by [resetScreenHarness].
int realHttpClientsCreated = 0;

bool _networkCounterInstalled = false;

class _CountingHttpOverrides extends HttpOverrides {
  _CountingHttpOverrides(this.inner);

  /// Whatever was installed before -- in a widget test, flutter_test's own mock.
  final HttpOverrides? inner;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    realHttpClientsCreated++;

    final HttpOverrides? previous = inner;

    return previous == null
        ? super.createHttpClient(context)
        : previous.createHttpClient(context);
  }
}

/// Fails when the surface under test reached the real network, naming what that means.
void expectNoRealNetwork(String where) {
  expect(realHttpClientsCreated, 0,
      reason: '$where reached past the HTTP stub to the real network '
          '$realHttpClientsCreated time(s), so it is rendering whatever that failure produced '
          '-- an error banner or an empty list -- and not the fixture. Wrap the interaction that '
          'triggers the fetch in `runWithApi(api, () async { ... })`: the stub is a zone value '
          'and `pumpScreen` has already returned.');
}

/// Call once from `setUpAll`. Idempotent.
///
/// GetStorage writes through `path_provider`, which has no implementation in a test binding, so the
/// channel is answered with a throwaway directory — the same shape `permission_store_switch_test`
/// and `setting_gate_rendering_test` already use.
Future<void> initScreenHarness() async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  _storageDirPath = (_storageDir ??= Directory.systemTemp.createTempSync('ss_screen_harness')).path;

  binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    // NOT `_storageDir!.path`. See [_storageDirPath]: a late, un-awaited get_storage backup write
    // reaches this handler after teardown, and a throw here is an unhandled async error charged
    // to an unrelated test. The fallback is belt and braces -- this is only ever installed after
    // the assignment above, and systemTemp is always a real directory.
    (call) async => _storageDirPath ?? Directory.systemTemp.path,
  );

  // See [realHttpClientsCreated]. Installed once, for the life of the process, wrapping
  // whatever the binding put there.
  if (!_networkCounterInstalled) {
    _networkCounterInstalled = true;
    HttpOverrides.global = _CountingHttpOverrides(HttpOverrides.current);
  }

  await GetStorage.init();
  app.getStorage = GetStorage();

  // DATE SYMBOLS, the same call `main()` makes. Without it `DateFormat(fmt, 'ar')` throws
  // LocaleDataException, so every Arabic capture of a screen that prints a date would fail --
  // and a harness that only ever runs en_US cannot show that `MMM` rendered `Nov` in Arabic,
  // which is the defect this initialisation exists to let us fix.
  await initializeDateFormatting();

  Get.addTranslations({'en': en, 'ar': ar});

  /// VISIBILITY DETECTOR SCHEDULES A TIMER, AND THE TEST BINDING FAILS ON PENDING TIMERS.
  ///
  /// `visibility_detector` batches its callbacks behind an internal `Timer` whose period is
  /// `VisibilityDetectorController.updateInterval` (500 ms by default). Any screen holding one
  /// therefore ends its test with a timer outstanding and fails with
  /// `A Timer is still pending even after the widget tree was disposed` — regardless of how much
  /// the test pumps, because the timer is rescheduled rather than drained.
  ///
  /// `Duration.zero` is the package's own documented setting for tests: callbacks fire
  /// synchronously and no timer is scheduled. It is set HERE and not worked around in production
  /// code, because the production behaviour is correct.
  ///
  /// Measured by bisecting the analytics screen section by section: `platform only` failed and
  /// every other section passed. `PlatformBarChart` is the single `VisibilityDetector` in `lib/`
  /// (`statistics_screen_widget.dart:1077`), where it starts the bar animation once the chart
  /// scrolls into view.
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  await loadAppFonts();

  _harnessReady = true;
}

/// Call from `tearDownAll`.
void disposeScreenHarness() {
  try {
    _storageDir?.deleteSync(recursive: true);
  } catch (_) {
    // A locked temp directory must not fail a suite that has already passed.
  }

  _storageDir = null;

  // `_storageDirPath` IS DELIBERATELY NOT CLEARED. Clearing it would restore exactly the flake
  // this harness carried: a get_storage backup write still in flight would find the handler
  // without an answer. See [_storageDirPath].
}

/// Call from `tearDown`.
///
/// THREE THINGS SURVIVE A TEST AND EACH ONE PRODUCES A FALSE READING.
///
///   `Get` — a controller, and its already-loaded data, leaks into the next test.
///
///   `MerchantPermissions` — a staff permission set persists and silently gates a screen the next
///   test expects to be whole.
///
///   **GET STORAGE — and this is the one that cost two red tests before it was understood.**
///   `CacheService` (`cahe.dart:16`) writes every successful page to GetStorage under `cache_*`,
///   and controllers read it back on mount. `Get.reset()` does not touch it, so a test that stubs
///   a 500 still showed the PREVIOUS test's customers: the screen rendered data the stub never
///   served. Measured — the two tests failed together and passed in isolation, which is the
///   signature of exactly this.
///
/// Clearing it is a TEST-side reset of test-side state; no production caching behaviour changes.
void resetScreenHarness() {
  realHttpClientsCreated = 0;
  MerchantPermissions.forget();
  Get.reset();
  resetThemeColours();

  final storage = app.getStorage;

  if (storage != null) {
    for (final key in storage.getKeys<Iterable<dynamic>>().toList()) {
      if (key is String && key.startsWith('cache_')) {
        storage.remove(key);
      }
    }
  }
}

// =================================================================================================
//  THE API STUB
// =================================================================================================

String _encodeBody(Object body) => body is String ? body : jsonEncode(body);

/// What the app's HTTP calls answer with, declared per test.
///
/// Matching is by PATH FRAGMENT rather than by full URL, because `lib/utils/base_api.dart` builds
/// each endpoint by string concatenation with query parameters appended (`?store_id=`,
/// `&delivered_status=`), so the full URL of a call is an implementation detail of the screen under
/// test. The fragment is the endpoint name, which is the stable part.
class ApiStub {
  ApiStub({this.fallbackStatus = 200, Object? fallbackBody})
      : _fallbackBody =
            fallbackBody ?? <String, Object?>{'status': 1, 'data': <String, Object?>{}};

  final int fallbackStatus;
  final Object _fallbackBody;

  final List<_StubRule> _rules = <_StubRule>[];

  /// Every request the screen made, as `METHOD /path?query`, in order.
  ///
  /// Recording them is not decoration: a screen that fetches nothing and a screen whose fetch was
  /// never intercepted look identical on screen. This is how a test tells them apart, and every
  /// test below asserts on it before asserting on pixels.
  ///
  /// **THE QUERY STRING IS PART OF IT.** This used to record `request.url.path` alone, which drops
  /// everything that distinguishes one call to an endpoint from another — the page, the status
  /// filter, the date range. `on()` matched against the full URL even then, so a rule keyed on
  /// `page=2` answered correctly while `sawRequestFor('page=2')` was false: the stub was working
  /// and the assertion said the request had never happened. Measured while driving the orders list
  /// to a second page.
  final List<String> calls = <String>[];

  /// Answer any request whose path contains [pathFragment] with [body].
  ///
  /// Rules match in the order they were added, so a narrower rule goes first.
  ///
  /// [method] narrows a rule to ONE HTTP VERB, and it exists because two doors can share a URI.
  /// `api/admin/stock-holds` is a GET that lists reservations and a POST that places one — the
  /// server's own route comment records that they do not collide, because the replacement rule is
  /// per method+URI — so a stub keyed on the path alone answers the write with the list and a test
  /// asserting the write's refusal passes in both directions. Null (the default) matches any verb,
  /// so every existing rule in every existing file behaves exactly as before.
  ApiStub on(
    String pathFragment,
    Object body, {
    int status = 200,
    String? method,
  }) {
    _rules.add(_StubRule(pathFragment, body, status, method?.toUpperCase()));

    return this;
  }

  /// True when at least one request's path contained [pathFragment].
  bool sawRequestFor(String pathFragment) => calls.any((call) => call.contains(pathFragment));

  /// Called for every intercepted request with its path and its raw BODY, before any rule is
  /// matched. Null by default, so every existing caller is unaffected.
  ///
  /// WHY THE BODY NEEDS ITS OWN HOOK. [calls] records method and URL, which is enough to prove a
  /// request happened and which endpoint it hit. It is not enough for a write, where the keys and
  /// values sent ARE the contract — and a client built against an endpoint the server does not
  /// have yet is nothing but that contract. `P02-K12`'s notification read-state writers are the
  /// first use: `NotificationReadState.markOneBody` is the one place their body is spelled, and a
  /// test that could not read the body could only check that some POST went somewhere.
  ///
  /// A HOOK RATHER THAN A SECOND LIST, so this adds no state to the hundred-odd files that use
  /// this harness and nothing to reset between cases.
  void Function(String path, String body)? onRequest;

  http.Client client() => MockClient((request) async {
        calls.add(
          request.url.query.isEmpty
              ? '${request.method} ${request.url.path}'
              : '${request.method} ${request.url.path}?${request.url.query}',
        );

        onRequest?.call(request.url.path, request.body);

        for (final rule in _rules) {
          if (rule.method != null && rule.method != request.method.toUpperCase()) {
            continue;
          }

          if (request.url.path.contains(rule.pathFragment) ||
              request.url.toString().contains(rule.pathFragment)) {
            return http.Response(
              _encodeBody(rule.body),
              rule.status,
              headers: const {'content-type': 'application/json; charset=utf-8'},
            );
          }
        }

        return http.Response(
          _encodeBody(_fallbackBody),
          fallbackStatus,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });
}

class _StubRule {
  const _StubRule(this.pathFragment, this.body, this.status, [this.method]);

  final String pathFragment;
  final Object body;
  final int status;

  /// An upper-case HTTP verb, or null for any.
  final String? method;
}

// =================================================================================================
//  PUMPING — bounded and deterministic, never `pumpAndSettle`
// =================================================================================================

/// Pump [frames] frames of [step] each. Deterministic, and it ALWAYS returns.
///
/// This is the REPLACEMENT for `pumpAndSettle`, not a wrapper around it. See note 2 at the top of
/// this file: a loading screen schedules frames for ever, so "settled" is not a state this
/// application reaches while it is fetching.
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 12,
  Duration step = const Duration(milliseconds: 50),
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

/// Pump until [condition] holds, or FAIL with a readable message at the cap.
///
/// Turning a hang into a failure is the whole point: a screen whose data never arrives should fail
/// a test naming what it was waiting for, not hold the suite open.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  String? reason,
  int maxFrames = 60,
  Duration step = const Duration(milliseconds: 50),
}) async {
  for (var i = 0; i < maxFrames; i++) {
    if (condition()) return;

    await tester.pump(step);
  }

  if (condition()) return;

  fail(
    'pumpUntil gave up after $maxFrames frames of ${step.inMilliseconds}ms '
    '(${maxFrames * step.inMilliseconds}ms of fake time)'
    '${reason == null ? '' : ': $reason'}. '
    'This is a BOUNDED failure on purpose — pumpAndSettle would not have returned at all, '
    'because the loading shimmer repeats for ever.',
  );
}

/// Advance the fake clock past the snackbar so a toast cannot outlive the test.
///
/// `app_snackbar.dart` uses `duration: 4s` with a 350ms animation. Measured on the real failure
/// path (a 500 answer): advancing 10s of fake time drains it with no pending-timer complaint.
/// Nothing about production toast behaviour changes — the test waits the clock out.
Future<void> drainToasts(WidgetTester tester) =>
    pumpFrames(tester, frames: 20, step: const Duration(milliseconds: 500));

// =================================================================================================
//  THE PUMP ITSELF
// =================================================================================================

/// Runs [body] with [api] answering the network, for work done AFTER [pumpScreen] has returned.
///
/// **THIS IS NOT OPTIONAL FOR POST-MOUNT INTERACTIONS, AND LEAVING IT OUT FAILS QUIETLY.**
/// [pumpScreen] installs the stub by calling `http.runWithClient`, which is `runZoned` with a zone
/// value — so the stub is in force only for the duration of that call. A fetch triggered after it
/// returns (tapping a filter, scrolling to page 2, pulling to refresh, calling a controller method
/// directly) runs in the ORIGINAL zone and goes to the real `http` client.
///
/// What that looks like when it happens: the request never appears in `api.calls`, so a `pumpUntil`
/// waiting on it times out saying the screen never made the call — which reads as "the screen
/// stopped fetching" rather than "the test lost the stub". Measured while driving the orders list
/// to a second page; `flutter_test` also prints its "At least one test in this suite creates an
/// HttpClient" warning, which is the real tell.
///
/// ```dart
/// await pumpScreen(tester, const OrderScreen(), api: api, register: ...);
/// await runWithApi(api, () async {
///   await controller.getOrderData(2);
///   await pumpFrames(tester);
/// });
/// ```
Future<T> runWithApi<T>(ApiStub api, Future<T> Function() body) =>
    http.runWithClient(body, api.client);

/// Mount [screen] in the app's real shell, in [combination], with [api] answering the network.
///
/// [register] runs INSIDE the client zone and before the first pump: put the controllers the screen
/// does `Get.find` for there. `StoreChangeService` is registered already.
///
/// [pages] supplies a route table for screens that navigate by NAME. Without it,
/// `Get.offAllNamed('/x')` throws `Could not find a generator for route` at teardown.
///
/// **WRITE [register] WITH A BLOCK BODY, NEVER AN ARROW.** `register: () => Get.put(Foo())` is a
/// silent trap: the parameter's type is `void Function()`, so Dart infers the generic of
/// `S Get.put<S>(S)` from that `void` CONTEXT and registers the instance under `void`. The screen's
/// own `Get.find<Foo>()` then throws `"Foo" not found`, which reads like a missing registration
/// rather than a mis-typed one. MEASURED:
///
///     arrow  isRegistered<Foo>=false  isRegistered<void>=true
///     block  isRegistered<Foo>=true   isRegistered<void>=false
///
/// This cost an hour the first time. [pumpScreen] now detects it and fails by name instead.
/// THE BOUNDARY EVERY CAPTURE IS TAKEN FROM, and the reason it is keyed rather than searched for.
///
/// [captureScreen] used to take the FIRST `RenderRepaintBoundary` it found walking down from the
/// root. In a `MaterialApp` that is not the view -- it is the boundary `_ModalScopeState.build`
/// wraps the first route's page in, so it holds that page and NOTHING ABOVE IT. Every
/// `OverlayEntry` inserted later is a SIBLING of that page inside the navigator's `Overlay`, so a
/// toast, a dialog, a `showModalBottomSheet`, a dropdown menu and a popup menu all fell outside
/// the photograph.
///
/// MEASURED on the four toast types in four combinations: 20 captures, each one a single flat
/// colour across all 288,000 pixels -- the scaffold background and nothing else -- while
/// `find.text(message)` in the same test found the toast. The test passed; the evidence was blank.
/// The `lengthSync() > 1000` guard every capture case carries did not catch it either, because a
/// uniform 360x800 PNG still encodes to ~2.9 KB.
///
/// So the boundary is now pinned at the top of the pumped tree and looked up by key. A capture
/// cannot silently photograph a sub-tree again: if this key resolves nothing, [captureScreen]
/// fails by name instead of falling back to a search.
final GlobalKey kCaptureBoundaryKey = GlobalKey(debugLabel: 'ss-capture-boundary');

Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  required ApiStub api,
  GoldenCombination combination = const GoldenCombination(
    'light-ltr',
    dark: false,
    direction: TextDirection.ltr,
  ),
  void Function()? register,
  List<GetPage<dynamic>>? pages,
  /// The surface to render on. Defaults to the 360x800 design size; pass `kGoldenTabletSize` for
  /// the responsive set.
  Size surface = kGoldenDesignSize,
  int frames = 12,
  Duration step = const Duration(milliseconds: 50),
}) async {
  if (!_harnessReady) {
    fail(
      'pumpScreen was called before `initScreenHarness`, so the app fonts are not loaded and '
      'every glyph will render as the test font\'s filled box. Add '
      '`setUpAll(initScreenHarness);` and `tearDownAll(disposeScreenHarness);` to this file, as '
      'every other capture file does.',
    );
  }

  pinGoldenSurface(tester, size: surface);

  await http.runWithClient(() async {
    // `permanent: true` matches main.dart:55. Six controllers call
    // `StoreChangeService.instance.register(...)` in onInit and throw without it.
    if (!Get.isRegistered<StoreChangeService>()) {
      Get.put(StoreChangeService(), permanent: true);
    }

    register?.call();

    // THE ARROW TRAP, TURNED INTO A NAMED FAILURE. Nothing in this application ever registers a
    // dependency under `void`, so its presence means exactly one thing. See the note on
    // [register] above.
    if (Get.isRegistered<void>()) {
      fail(
        'A dependency is registered under the type `void`, which means `register:` was written '
        'as an ARROW — `register: () => Get.put(Foo())`. The parameter is `void Function()`, so '
        'Dart inferred `Get.put<void>` from that context and the screen\'s own `Get.find<Foo>()` '
        'will throw `"Foo" not found`. Use a block body instead: '
        '`register: () { Get.put(Foo()); }`.',
      );
    }

    /// ALIGN THE APP'S OWN THEME STATE WITH THE COMBINATION.
    ///
    /// **Without this, a "dark" mount renders HALF dark and the capture is a lie.** Many screens
    /// do not ask `Theme.of(context).brightness`; they build through
    /// `GetBuilder<ThemeController>` and branch on `themeController.isDark.value`
    /// (`home_screen.dart:81`). That controller is whatever the test registered, and
    /// `ThemeController.onInit` seeds `isDark` from `Prefs.getBool(...)` — **false** in a fresh
    /// harness — so it stayed light while `theme:` below was dark.
    ///
    /// Measured on the dashboard: `themeController.isDark=false` with
    /// `Theme.brightness=Brightness.dark`, and the store-selector row rendered its LIGHT fill
    /// (`#FFFFFF`) inside the dark page. That was nearly written up as a white-surface-in-dark
    /// defect; it was this.
    ///
    /// The `AppColor` statics need no help here: `appTheme()` below reads `ThemeController.theme`,
    /// whose getter applies `AppDarkTheme.darkColor()` / `AppLightTheme.lightThemeColor()` as a
    /// side effect, and it runs after this.
    if (Get.isRegistered<ThemeController>()) {
      Get.find<ThemeController>().isDark.value = combination.dark;
    }

    await tester.pumpWidget(
      // The capture boundary, ABOVE everything including the navigator's overlay. See
      // [kCaptureBoundaryKey].
      RepaintBoundary(
        key: kCaptureBoundaryKey,
        child: ScreenUtilInit(
        // ScreenUtil's design size stays the DESIGN size even on a wider surface: that is what
        // the app does on a tablet, and scaling the design size with the window would hide
        // exactly the reflow this set exists to show.
        designSize: kGoldenDesignSize,
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, __) => GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(dark: combination.dark),
          locale: combination.direction == TextDirection.rtl
              ? const Locale('ar', 'AE')
              : const Locale('en', 'US'),
          translations: _HarnessTranslations(),
          fallbackLocale: const Locale('en', 'US'),
          // The app's OWN delegates and locales. Without `GlobalWidgetsLocalizations`, MaterialApp
          // falls back to `DefaultWidgetsLocalizations`, whose `textDirection` is ALWAYS ltr — so
          // Material's built-ins would render unmirrored inside a tree the test calls RTL.
          // `golden_harness.dart` records the same trap.
          localizationsDelegates: TranslationService.localizationsDelegates,
          supportedLocales: TranslationService.supportedLocales,
          // ROUTES, FOR SCREENS THAT NAVIGATE AWAY FROM THEMSELVES.
          //
          // A screen that calls `Get.offAllNamed('/somewhere')` on a timer -- the welcome screen
          // does, 1500 ms after mount -- throws
          // `Could not find a generator for route RouteSettings("/onboarding")` in a shell with no
          // route table, and the throw happens during TEARDOWN, so it reads as an unrelated
          // failure. Supplying stub pages lets the navigation resolve, which also makes "did it
          // really redirect?" an assertion a test can make.
          getPages: pages,
            home: Directionality(textDirection: combination.direction, child: screen),
          ),
        ),
      ),
    );

    await pumpFrames(tester, frames: frames, step: step);
  }, api.client);
}

// =================================================================================================
//  CAPTURE — evidence, deliberately not a baseline
// =================================================================================================

/// Where captures are written, when capturing is switched on.
///
/// `SS_CAPTURE_DIR=<dir> flutter test test/screens/...` writes PNGs; with the variable unset
/// nothing is written and the tests are ordinary mount tests.
///
/// WHY THIS IS NOT `matchesGoldenFile`. A golden is an ASSERTION — it fails a run when the pixels
/// move, which is why `test/golden/goldens/*.png` is gitignored by owner instruction and why a
/// human has to approve each baseline before it becomes one. These images are EVIDENCE for the
/// Phase 2.5 coverage matrix: they record what a screen drew so a person can look at it. Writing
/// them through the golden comparator would quietly turn every captured screen into a pixel
/// assertion that any font or anti-aliasing difference could break in CI.
String? get captureDir {
  const dir = String.fromEnvironment('SS_CAPTURE_DIR');

  if (dir.isNotEmpty) return dir;

  return Platform.environment['SS_CAPTURE_DIR'];
}

/// Write what the tester is currently showing to `<captureDir>/<name>.png`, if capturing is on.
///
/// Returns the file written, or null when capturing is off — so a caller can assert on the file
/// in a capture run without the test failing in an ordinary one.
Future<File?> captureScreen(WidgetTester tester, String name) async {
  final dir = captureDir;

  if (dir == null) return null;

  // THE PINNED BOUNDARY, NOT A SEARCH. See [kCaptureBoundaryKey] for what the search photographed
  // instead -- and for the 20 blank captures that measured it.
  final context = kCaptureBoundaryKey.currentContext;

  if (context == null) {
    fail(
      'no capture boundary is mounted, so "$name" cannot be photographed. Every capture has to be '
      'pumped through `pumpScreen`, which installs the boundary; a test that calls '
      '`tester.pumpWidget` itself and then `captureScreen` will land here.',
    );
  }

  final repaint = context.findRenderObject();

  if (repaint is! RenderRepaintBoundary) {
    fail('the capture boundary for "$name" is a ${repaint.runtimeType}, not a RenderRepaintBoundary');
  }

  late final File file;

  // `runAsync`, because toImage/toByteData need real async and a widget test's fake clock
  // otherwise never completes them.
  await tester.runAsync(() async {
    final image = await repaint.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ImageByteFormat.png);

    image.dispose();

    if (bytes == null) fail('encoding "$name" to PNG produced no bytes');

    final target = Directory(dir);

    if (!target.existsSync()) target.createSync(recursive: true);

    file = File('$dir/$name.png')..writeAsBytesSync(bytes.buffer.asUint8List());
  });

  return file;
}

/// The capture file name this project uses, matching the Laravel side's convention so the two
/// evidence sets read the same: `<surface>_<lang>_<dir>_<theme>`.
String captureName(String surface, GoldenCombination combination) {
  final parts = combination.name.split('-');
  final theme = parts.first;
  final direction = parts.last;
  final lang = direction == 'rtl' ? 'ar' : 'en';

  return '${surface}_${lang}_${direction}_$theme';
}

/// The app's own two translation maps, as a `Translations`.
///
/// `TranslationService` is not reused directly because it reads the STORED locale, and a screen
/// test must render the combination it was asked for rather than whatever the last test left in
/// storage.
class _HarnessTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {'en_US': en, 'ar_AE': ar};
}

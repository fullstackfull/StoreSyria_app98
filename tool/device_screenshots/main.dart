// ROUTE 2 OF THE FLUTTER RENDERING-EVIDENCE BLOCKER — THE ON-DEVICE SCREENSHOT HARNESS.
// =================================================================================================
//
// WHAT THIS IS FOR. `P2.5-I-02` costs three routes for Flutter rendering evidence and says of the
// second: *"Android emulator in CI (no cost)"*, needing **no owner decision**. Route 1 (the golden
// widget harness) is partly taken — `test/golden/` renders whole screens on the HOST, with
// `flutter_tester`'s software rasteriser. Route 3 (real devices) is the owner's. This file is
// route 2: the same four screens, in the same four combinations, rendered by a **real Android
// device** — real GPU rasterisation, real system font fallback, real Arabic shaping, the real
// device viewport and the real device pixel ratio — written out as PNGs a person can look at.
//
// It is what `P02-K15` and the Flutter RTL visual pass (`G1`) were waiting on: the row's gap is
// *"No Flutter surface has a device frame"*, and a job that merely boots an emulator and runs
// `flutter test` does not produce one.
//
// -------------------------------------------------------------------------------------------------
// WHY THIS IS AN APP ENTRYPOINT AND NOT AN `integration_test`
// -------------------------------------------------------------------------------------------------
//
// The obvious shape for this is `integration_test/` plus `flutter test -d <device>`. MEASURED in
// the SDK pinned for this repository (`flutter_tools/lib/src/commands/test.dart:648`):
//
//     if (buildInfo.packageConfig['integration_test'] == null) {
//       throwToolExit('Error: cannot run without a dependency on "package:integration_test". ...
//
// so `flutter test -d` REFUSES without that dependency, and adding it rewrites `pubspec.lock` —
// seven more packages and their transitive closure. This repository's CI gate is that the
// committed lock installs byte-for-byte under `--enforce-lockfile`, and the whole reason the lock
// is gated (ci.yml's "THE LOCKFILE, WHICH USED TO BE THE BIGGEST HOLE HERE") is that every figure
// it reported had come from a package set nobody had committed. Taking route 2 is not a reason to
// reopen that hole, so this harness is built from packages the app **already declares**:
// `package:http` (a direct dependency) supplies both the zone seam and `MockClient`.
//
// The cost of that choice, stated plainly: there is no test runner here, so there are no
// assertions. This harness produces EVIDENCE, exactly as `captureScreen()` does on the host side,
// and it fails loudly rather than silently — a surface whose data never arrived, a boundary that
// did not paint, or a PNG under 1 KB is a named failure in the log and a non-zero `failed` count
// in the manifest, which the CI step reads as a job failure.
//
// -------------------------------------------------------------------------------------------------
// THE FOUR TRAPS THIS INHERITS FROM THE HOST HARNESS, AND WHY EACH LINE BELOW IS HERE
// -------------------------------------------------------------------------------------------------
//
// 1. THE BINDING IS INITIALISED **INSIDE** THE CLIENT ZONE. `http.runWithClient` is `runZoned`
//    with a zone value, so it covers only work whose zone is this one. A screen fetches from
//    `initState`/`onInit`, which runs in a frame callback — and `dart:ui` invokes
//    `PlatformDispatcher.onBeginFrame` in whatever zone was current when that handler was
//    REGISTERED, i.e. when the binding was initialised. Initialise the binding outside the zone
//    and every fetch escapes to the real network; the screens then render an error state against a
//    host that is not there, and the pictures are of nothing.
//
// 2. THE APP'S OWN `ThemeData`, AND THE CONTROLLER ALIGNED WITH IT. `test/support/screen_harness`
//    records the measurement: many screens do not ask `Theme.of(context).brightness`, they build
//    through `GetBuilder<ThemeController>` and branch on `isDark.value`. A "dark" mount with a
//    light controller renders half dark, and the capture is a lie.
//
// 3. THE APP'S OWN TRANSLATIONS, DELEGATES AND LOCALES. Without `translations:`, GetX's `.tr`
//    returns the key unchanged, so every Arabic capture freezes an English identifier — in the
//    half of the matrix that exists to check Arabic. Without `GlobalWidgetsLocalizations`,
//    MaterialApp falls back to `DefaultWidgetsLocalizations`, whose `textDirection` is always LTR,
//    so Material's own built-ins render unmirrored inside a surface labelled RTL.
//
// 4. THE CAPTURE BOUNDARY IS PINNED ABOVE THE NAVIGATOR AND LOOKED UP BY KEY. Walking down for the
//    first `RenderRepaintBoundary` finds `_ModalScopeState`'s, which holds the first route's page
//    and nothing above it: 20 host captures came back a single flat colour that way, each ~2.9 KB,
//    while the test's own finder found the widget. The boundary here is the root of the pumped
//    tree, so an overlay — a toast, a dialog, a sheet — is inside the photograph.
//
// -------------------------------------------------------------------------------------------------
// WHAT IT WRITES, AND HOW CI GETS IT OFF THE DEVICE
// -------------------------------------------------------------------------------------------------
//
// `<app data dir>/ss-device-screens/<surface>_<lang>_<dir>_<theme>.png`, plus `manifest.json`.
//
// The naming is `captureName()`'s from `test/support/screen_harness.dart`, which is the Laravel
// side's convention, so the device set, the host set and the web set all read the same.
//
// THE DIRECTORY IS THE APP'S OWN DATA DIRECTORY, DERIVED FROM `/proc/self/cmdline`, and the two
// alternatives were both worse. `path_provider` is only a TRANSITIVE dependency here, so importing
// it raises a `depend_on_referenced_packages` info — and this repository's CI ratchets the
// informational count at 248 and the suppression count at 43, so the "fix" for the lint would trip
// the other gate. `Directory.systemTemp` depends on `TMPDIR` being set by the embedding, which is
// not a documented guarantee. The app's own data directory is writable by the app on every API
// level, and `adb exec-out run-as <package> cat` reads it out of a DEBUGGABLE build on every API
// level — no scoped-storage rules, no permission, no system image variant to get right.
// `.github/scripts/pull-device-screenshots.sh` is the other half of that.
//
// Every line this prints is prefixed with [kDeviceShotsMarker] and goes through
// `debugPrintSynchronously` rather than `debugPrint`: the throttled default queues output at
// 12 KB/s, and the CI step waits for the `DIR` line before it can do anything.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui show Image, ImageByteFormat;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_go_app/config/theme_light/light_theme.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/home_controller/new_coupon_controller.dart';
import 'package:store_go_app/core/controller/home_controller/store_change_service.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/theme_controller.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/main.dart' as app;
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/translations/translation_service.dart';
import 'package:store_go_app/view/screen/coupon_screen/coupon_screen.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';
import 'package:visibility_detector/visibility_detector.dart';

// THE FIXTURES ARE THE HOST HARNESS'S, NOT A COPY. `test/support/list_page_fixtures.dart` has ZERO
// import directives — it is pure map builders — so an app build can compile it, and
// `test/tooling/device_screenshot_harness_test.dart` asserts that it stays that way. Its own
// header is the argument for sharing rather than copying: this project has twice frozen a baseline
// against a near-miss fixture key (`email` nested where `CustomerInfo` does not read it, `mobile`
// for `contact`), and both times the test went green against the wrong picture. A second copy of
// these payloads is how the host set and the device set come to photograph different screens while
// reporting the same name.
import '../../test/support/list_page_fixtures.dart';

/// The prefix on every line this harness prints.
///
/// `.github/scripts/pull-device-screenshots.sh` greps for it, and
/// `test/tooling/device_screenshot_harness_test.dart` asserts the script and this constant still
/// agree — a marker that drifts turns the CI step's "wait for the app" into a silent timeout.
const String kDeviceShotsMarker = 'SS-DEVICE-SHOTS';

/// The directory name, under the app's own data directory, that the PNGs are written to.
const String kDeviceShotsDirName = 'ss-device-screens';

/// How long one surface is given to fill from the stub before it is declared failed.
///
/// Generous on purpose: a cold emulator's first frame can take seconds, and a timeout that fires
/// on a slow runner reports a product defect that is not there.
const Duration kSurfaceReadyTimeout = Duration(seconds: 30);

// =================================================================================================
//  THE MATRIX
// =================================================================================================

/// One cell of the locale × theme matrix every surface in this project must be checked in.
@immutable
class DeviceCombination {
  const DeviceCombination({
    required this.theme,
    required this.direction,
    required this.dark,
  });

  /// `light` or `dark`.
  final String theme;

  /// `ltr` or `rtl`.
  final String direction;

  final bool dark;

  /// `en` or `ar`. The language is a function of the direction, not a third axis: this app has
  /// exactly two locales and Arabic is the RTL one.
  String get language => direction == 'rtl' ? 'ar' : 'en';

  /// The app's own locale objects, not bare language codes.
  ///
  /// `TranslationService.locales` are `ar_AE` and `en_US`, and GetX matches its translation map on
  /// the FULL locale — a bare `Locale('ar')` misses every key.
  Locale get locale =>
      direction == 'rtl' ? const Locale('ar', 'AE') : const Locale('en', 'US');

  TextDirection get textDirection =>
      direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr;

  /// The name `test/golden/` uses for the same cell, so a device PNG and a host baseline of the
  /// same surface can be put side by side.
  String get goldenName => '$theme-$direction';
}

/// Arabic (RTL) and English (LTR), light and dark — the four this project checks everything in.
const List<DeviceCombination> kDeviceCombinations = <DeviceCombination>[
  DeviceCombination(theme: 'light', direction: 'ltr', dark: false),
  DeviceCombination(theme: 'light', direction: 'rtl', dark: false),
  DeviceCombination(theme: 'dark', direction: 'ltr', dark: true),
  DeviceCombination(theme: 'dark', direction: 'rtl', dark: true),
];

/// The capture file name for [surface] in [combination], **without** the extension.
///
/// This is `captureName()` from `test/support/screen_harness.dart` — `<surface>_<lang>_<dir>_<theme>`
/// — and it is deliberately the same string, so the three evidence sets (web, host Flutter, device
/// Flutter) sort together and a reviewer can line them up.
String deviceCaptureName(String surface, DeviceCombination combination) =>
    '${surface}_${combination.language}_${combination.direction}_${combination.theme}';

// =================================================================================================
//  THE SURFACES
// =================================================================================================

/// A screen mounted and ready to be photographed, with the predicate that says when it is.
class MountedSurface {
  MountedSurface({required this.screen, required this.isReady, required this.endpoint});

  final Widget screen;

  /// True once the screen's own controller holds the fixture's rows.
  ///
  /// **A PREMISE, NOT A CONVENIENCE.** A fixture whose key is wrong parses to an empty list and
  /// renders a convincing empty state; this project has frozen that picture twice. Capturing
  /// before this is true photographs a shimmer or an empty state and calls it the screen.
  final bool Function() isReady;

  /// The endpoint fragment the screen must have asked the stub for.
  ///
  /// A screen that fetched nothing and a screen whose fetch was never intercepted look identical
  /// on screen. This is how the harness tells them apart.
  final String endpoint;
}

/// A surface in the device set: a name, and how to mount it in front of [DeviceApiStub].
class DeviceSurface {
  const DeviceSurface(this.name, this.mount);

  /// Kebab-case, and the same name `test/golden/screen_golden_test.dart` gives the same screen.
  final String name;

  final MountedSurface Function(DeviceApiStub api) mount;
}

/// The four whole screens this harness photographs.
///
/// Deliberately the same four `test/golden/screen_golden_test.dart` renders on the host, so the
/// device set is a comparison and not a new population. They are the merchant's list screens —
/// the surfaces a merchant lives on, and the ones where Arabic line-breaking, numeral shaping and
/// leading-edge alignment actually show.
final List<DeviceSurface> kDeviceSurfaces = <DeviceSurface>[
  DeviceSurface('customers-screen', (DeviceApiStub api) {
    api.on('customerlist', customerListPage());

    // A BLOCK, AND THE INSTANCE HELD IN A LOCAL. `Get.put` infers its generic from the context,
    // which is why the host harness fails by name on `register: () => Get.put(Foo())`: the arrow
    // makes the context `void` and the screen's own `Get.find<Foo>()` then throws "not found".
    final CustomerController controller = CustomerController();
    Get.put(controller);

    return MountedSurface(
      screen: const CustomerScreen(),
      endpoint: 'customerlist',
      isReady: () => controller.customerList.isNotEmpty,
    );
  }),
  DeviceSurface('products-screen', (DeviceApiStub api) {
    api.on('productlist', productListPage());

    final ProductController controller = ProductController();
    Get.put(controller);

    return MountedSurface(
      screen: const ProductsScreen(isBack: false),
      endpoint: 'productlist',
      isReady: () => controller.productList.isNotEmpty,
    );
  }),
  DeviceSurface('orders-screen', (DeviceApiStub api) {
    // `toporder` answers EMPTY deliberately: the header counts a top-orders slot into itemCount
    // when one exists, and the ordinary list is the surface being photographed. A populated strip
    // is a different picture and deserves its own name.
    api
      ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
      ..on('orderlist', orderListPage());

    final OrderController controller = OrderController();
    Get.put(controller);

    return MountedSurface(
      screen: const OrderScreen(),
      endpoint: 'orderlist',
      // `>= 2`, because the controller de-duplicates by id: a fixture whose two rows shared an id
      // would satisfy `isNotEmpty` and photograph a one-row list.
      isReady: () => controller.orderList.length >= 2,
    );
  }),
  DeviceSurface('coupons-screen', (DeviceApiStub api) {
    api.on('couponlist', couponListPage());

    final NewCouponController controller = NewCouponController();
    Get.put(controller);

    return MountedSurface(
      screen: const CouponScreen(),
      endpoint: 'couponlist',
      isReady: () => controller.couponsList.isNotEmpty,
    );
  }),
];

// =================================================================================================
//  THE NETWORK STUB
// =================================================================================================

String _encodeBody(Object body) => body is String ? body : jsonEncode(body);

class _StubRule {
  const _StubRule(this.pathFragment, this.body, this.status);

  final String pathFragment;
  final Object body;
  final int status;
}

/// What the app's HTTP calls answer with on the device.
///
/// The same design as `test/support/screen_harness.dart`'s `ApiStub`, and the same reason for it:
/// `lib/utils/base_api.dart` builds each endpoint by string concatenation with query parameters
/// appended, so the full URL of a call is an implementation detail of the screen. The stable part
/// is the endpoint name, so matching is by path fragment.
///
/// **ONE INSTANCE FOR THE WHOLE RUN.** `http.runWithClient` installs a client FACTORY once, for
/// the life of the zone, so the rules have to be mutable and reset between surfaces rather than
/// the stub replaced.
class DeviceApiStub {
  final List<_StubRule> _rules = <_StubRule>[];

  /// Every request the app made, as `METHOD /path?query`, in order. The query string is part of
  /// it: it is what distinguishes one call to an endpoint from another.
  final List<String> calls = <String>[];

  DeviceApiStub on(String pathFragment, Object body, {int status = 200}) {
    _rules.add(_StubRule(pathFragment, body, status));

    return this;
  }

  bool sawRequestFor(String pathFragment) =>
      calls.any((String call) => call.contains(pathFragment));

  void reset() {
    _rules.clear();
    calls.clear();
  }

  http.Client client() => MockClient((http.Request request) async {
        calls.add(
          request.url.query.isEmpty
              ? '${request.method} ${request.url.path}'
              : '${request.method} ${request.url.path}?${request.url.query}',
        );

        for (final _StubRule rule in _rules) {
          if (request.url.path.contains(rule.pathFragment) ||
              request.url.toString().contains(rule.pathFragment)) {
            return http.Response(
              _encodeBody(rule.body),
              rule.status,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
        }

        // A SHAPED FALLBACK, NOT A 404. Several screens fire secondary fetches this harness has
        // no opinion about (a settings read, a counter); answering them with an error body paints
        // an error state over a screen whose main list is correct.
        return http.Response(
          _encodeBody(const <String, Object?>{'status': 1, 'data': <String, Object?>{}}),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });
}

// =================================================================================================
//  THE DRIVER
// =================================================================================================

void _say(String message) => debugPrintSynchronously('$kDeviceShotsMarker $message');

/// The app's own package name, read from the kernel rather than hard-coded.
///
/// `/proc/self/cmdline` is NUL-separated and its first field is the process name, which for an
/// Android app is the package (possibly with a `:suffix` for a secondary process).
String devicePackageName(String cmdline) {
  final int nul = cmdline.indexOf('\u0000');
  final String first = nul == -1 ? cmdline : cmdline.substring(0, nul);

  return first.split(':').first.trim();
}

Directory _outputDirectory(String package) {
  // NOT ANDROID — a desktop build of this entrypoint, which is how the capture loop can be
  // exercised without an emulator. `/proc/self/cmdline` there is an executable path, not a
  // package, so the data directory derivation does not apply.
  if (!Platform.isAndroid) {
    return Directory('${Directory.systemTemp.path}/$kDeviceShotsDirName');
  }

  if (package.isEmpty) {
    throw StateError(
      'could not read this process\'s package name from /proc/self/cmdline, so there is nowhere '
      'to write the captures',
    );
  }

  return Directory('/data/data/$package/$kDeviceShotsDirName');
}

Future<void> main() async {
  final DeviceApiStub stub = DeviceApiStub();

  // THE BINDING IS INITIALISED INSIDE THIS ZONE. See trap 1 in this file's header: `dart:ui`
  // invokes `onBeginFrame` in the zone that was current when the handler was registered, and a
  // screen's fetch happens in a frame callback. Hoisting `ensureInitialized()` above
  // `runWithClient` sends every fetch to the real network.
  await http.runWithClient<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await GetStorage.init();
    // `Prefs` reads this top-level global from `main.dart`; without it every `Prefs.getString`
    // throws on a null check.
    app.getStorage = GetStorage();

    // DATE SYMBOLS, the same call `main()` makes. `DateFormat(fmt, 'ar')` throws
    // LocaleDataException without it, so every Arabic capture of a screen that prints a date would
    // fail — and showing that `MMM` rendered `Nov` inside an Arabic line is most of what an RTL
    // capture is for.
    await initializeDateFormatting();

    // `PlatformBarChart` is a `VisibilityDetector`, whose default 500 ms update interval means a
    // chart can still be unpainted when a capture is taken.
    VisibilityDetectorController.instance.updateInterval = Duration.zero;

    final String package = Platform.isAndroid
        ? devicePackageName(File('/proc/self/cmdline').readAsStringSync())
        : 'host';
    final Directory output = _outputDirectory(package);

    if (output.existsSync()) output.deleteSync(recursive: true);

    output.createSync(recursive: true);

    _say('DIR ${output.path}');
    _say('PACKAGE $package');
    _say('SURFACES ${kDeviceSurfaces.length} COMBINATIONS ${kDeviceCombinations.length}');

    final GlobalKey<_DeviceHarnessState> harness = GlobalKey<_DeviceHarnessState>();

    runApp(_DeviceHarness(key: harness));

    await WidgetsBinding.instance.endOfFrame;

    final List<String> written = <String>[];
    final List<String> failed = <String>[];

    for (final DeviceSurface surface in kDeviceSurfaces) {
      for (final DeviceCombination combination in kDeviceCombinations) {
        final String name = deviceCaptureName(surface.name, combination);

        try {
          final _DeviceHarnessState? state = harness.currentState;

          if (state == null) {
            throw StateError('the harness widget is not mounted');
          }

          await state.show(surface, combination, stub);

          final File file = await state.capture(output, name);

          written.add(name);
          _say('WROTE ${file.path} ${file.lengthSync()} bytes');
        } catch (error) {
          // NO STACK IN THE LOG LINE, ON PURPOSE. logcat truncates long lines, and the message is
          // what names the surface; the stack goes in the manifest where nothing truncates it.
          failed.add(name);
          _say('FAILED $name :: $error');
        }
      }
    }

    final File manifest = File('${output.path}/manifest.json');

    manifest.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'marker': kDeviceShotsMarker,
        'surfaces': kDeviceSurfaces.map((DeviceSurface s) => s.name).toList(),
        'combinations':
            kDeviceCombinations.map((DeviceCombination c) => c.goldenName).toList(),
        'written': written,
        'failed': failed,
      }),
    );

    _say('MANIFEST ${manifest.path}');
    _say('DONE written=${written.length} failed=${failed.length}');

    // THE APP IS LEFT RUNNING, DELIBERATELY. The step that follows takes an `adb exec-out
    // screencap` of the device, which is a true framebuffer capture — status bar, navigation bar,
    // the real window — and is the evidence that this ran on a device at all rather than in a
    // rasteriser. Exiting here would leave it photographing the launcher.
  }, stub.client);
}

// =================================================================================================
//  THE HARNESS WIDGET
// =================================================================================================

class _DeviceHarness extends StatefulWidget {
  const _DeviceHarness({super.key});

  @override
  State<_DeviceHarness> createState() => _DeviceHarnessState();
}

class _DeviceHarnessState extends State<_DeviceHarness> {
  /// The boundary every capture is taken from, pinned ABOVE the navigator so an overlay is inside
  /// the photograph. See trap 4 in this file's header.
  final GlobalKey _boundary = GlobalKey(debugLabel: 'ss-device-capture-boundary');

  DeviceCombination _combination = kDeviceCombinations.first;
  MountedSurface? _surface;

  /// Forces a whole new `GetMaterialApp` subtree per shot, so no GetX state, no scroll offset and
  /// no animation controller survives from the previous combination.
  int _shot = 0;

  /// Mounts [surface] in [combination] and waits until it is really showing its data.
  Future<void> show(
    DeviceSurface surface,
    DeviceCombination combination,
    DeviceApiStub stub,
  ) async {
    // UNMOUNT THE PREVIOUS SURFACE FIRST, AND THIS ORDER IS LOAD-BEARING. `Get.reset()` deletes
    // every registered controller; doing it while the previous screen is still in the tree leaves
    // widgets whose `dispose` — or whose last rebuild — calls `Get.find` for something that has
    // just been removed, which throws during teardown and is charged to the NEXT capture. Showing
    // nothing for two frames retires the old subtree before anything is deleted.
    setState(() {
      _surface = null;
      _shot++;
    });

    await _frames(2);

    // THE SAME RESET THE HOST HARNESS DOES BETWEEN TESTS, AND FOR THE SAME REASONS.
    // `ThemeController.theme` mutates the process-global `AppColor`, so a dark shot leaves the
    // globals dark for whatever runs next; `MerchantPermissions` memoises; and the API layer
    // caches responses in `get_storage` under `cache_`-prefixed keys, which on a device PERSIST
    // across shots and would serve the previous surface's rows.
    MerchantPermissions.forget();
    Get.reset();
    AppLightTheme.lightThemeColor();
    _clearCachedResponses();
    stub.reset();

    // RE-ADDED AFTER THE RESET, NOT ONCE AT STARTUP. `Get.reset()` clears the translation map, so
    // a single `Get.addTranslations` in `main()` would survive only until the first shot ended —
    // and a missing key makes GetX's `.tr` return the IDENTIFIER, which in Arabic is exactly the
    // defect an RTL capture exists to find. `GetMaterialApp`'s own `translations:` re-registers
    // the `en_US`/`ar_AE` maps when it rebuilds; these are the bare language codes, for the call
    // sites that look a key up before the full locale is resolved.
    Get.addTranslations(<String, Map<String, String>>{'en': en, 'ar': ar});

    // `permanent: true` matches `main.dart`. Six controllers call
    // `StoreChangeService.instance.register(...)` in `onInit` and throw without it.
    Get.put(StoreChangeService(), permanent: true);

    // REGISTERED, THEN ALIGNED. See trap 2: a screen that branches on
    // `GetBuilder<ThemeController>`'s `isDark` renders light inside a dark theme otherwise, and
    // `onInit` seeds `isDark` from `Prefs`, which is false on a fresh device.
    final ThemeController theme = Get.put(ThemeController());
    theme.isDark.value = combination.dark;

    final MountedSurface mounted = surface.mount(stub);

    setState(() {
      _combination = combination;
      _surface = mounted;
      _shot++;
    });

    await _frames(8);

    await _waitUntil(
      mounted.isReady,
      what: '${surface.name} in ${combination.goldenName}: the controller never filled. '
          'Check the fixture\'s keys against the model before assuming the screen is at fault. '
          'Calls: ${stub.calls}',
    );

    if (!stub.sawRequestFor(mounted.endpoint)) {
      throw StateError(
        'premise failed: ${surface.name} never asked for "${mounted.endpoint}" through the stub, '
        'so either the screen stopped fetching or the client zone no longer reaches it. '
        'Calls: ${stub.calls}',
      );
    }

    // Settle: images decode, shimmer stops, the list lays out at its final extent.
    await _frames(24);
  }

  /// Writes what is on screen to `<output>/<name>.png` and returns the file.
  Future<File> capture(Directory output, String name) async {
    final BuildContext? context = _boundary.currentContext;

    if (context == null) {
      throw StateError('no capture boundary is mounted, so "$name" cannot be photographed');
    }

    final RenderObject? object = context.findRenderObject();

    if (object is! RenderRepaintBoundary) {
      throw StateError(
        'the capture boundary for "$name" is a ${object.runtimeType}, not a RenderRepaintBoundary',
      );
    }

    // THE DEVICE'S OWN PIXEL RATIO, NOT 1. The host goldens pin a 360x800 surface at ratio 1
    // because a baseline has to be byte-comparable. This is the opposite job: the point of a
    // device capture is that it shows what the device really drew, at the resolution it drew it.
    final double ratio = View.of(context).devicePixelRatio;
    final ui.Image image = await object.toImage(pixelRatio: ratio);
    final ByteData? bytes = await image.toByteData(format: ui.ImageByteFormat.png);

    image.dispose();

    if (bytes == null) {
      throw StateError('encoding "$name" to PNG produced no bytes');
    }

    final File file = File('${output.path}/$name.png');

    file.writeAsBytesSync(bytes.buffer.asUint8List(), flush: true);

    // A UNIFORM 360x800 PNG STILL ENCODES TO ~2.9 KB, so this bar does not catch a blank
    // capture — the pinned boundary above is what does. It catches the degenerate case: a
    // zero-area boundary, or a write that was truncated.
    final int length = file.lengthSync();

    if (length < 1000) {
      throw StateError('"$name" encoded to only $length bytes, which is not a screen');
    }

    return file;
  }

  void _clearCachedResponses() {
    final GetStorage? storage = app.getStorage;

    if (storage == null) return;

    for (final dynamic key in storage.getKeys<Iterable<dynamic>>().toList()) {
      if (key is String && key.startsWith('cache_')) {
        storage.remove(key);
      }
    }
  }

  Future<void> _frames(int count) async {
    for (int i = 0; i < count; i++) {
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  Future<void> _waitUntil(bool Function() predicate, {required String what}) async {
    final DateTime deadline = DateTime.now().add(kSurfaceReadyTimeout);

    while (!predicate()) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException(what, kSurfaceReadyTimeout);
      }

      await Future<void>.delayed(const Duration(milliseconds: 50));
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  @override
  Widget build(BuildContext context) {
    final MountedSurface? surface = _surface;

    return RepaintBoundary(
      key: _boundary,
      child: ScreenUtilInit(
        // THE DESIGN SIZE STAYS THE DESIGN SIZE on a wider device, which is what the app does:
        // scaling it with the window would hide exactly the reflow a device capture can show.
        designSize: const Size(360, 800),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, __) => GetMaterialApp(
          key: ValueKey<String>('shot-$_shot'),
          debugShowCheckedModeBanner: false,
          theme: _themeFor(_combination),
          locale: _combination.locale,
          translations: _DeviceTranslations(),
          fallbackLocale: const Locale('en', 'US'),
          // The app's OWN delegates and locales. See trap 3.
          localizationsDelegates: TranslationService.localizationsDelegates,
          supportedLocales: TranslationService.supportedLocales,
          home: Directionality(
            textDirection: _combination.textDirection,
            child: surface?.screen ??
                const Scaffold(body: Center(child: Text(kDeviceShotsMarker))),
          ),
        ),
      ),
    );
  }

  /// The app's OWN `ThemeData`, built the way `store_go.dart` builds it.
  ///
  /// Not `ThemeData(brightness: ...)`: the getter applies `AppDarkTheme.darkColor()` /
  /// `AppLightTheme.lightThemeColor()` as a side effect, and those statics are what the app's own
  /// text styles read.
  ThemeData _themeFor(DeviceCombination combination) {
    final ThemeController controller = ThemeController();

    controller.isDark.value = combination.dark;

    return controller.theme;
  }
}

/// The app's own two translation maps, as a `Translations`.
///
/// `TranslationService` is not reused directly because it reads the STORED locale, and a capture
/// must render the combination it was asked for rather than whatever the previous shot left in
/// `get_storage`.
class _DeviceTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys =>
      <String, Map<String, String>>{'en_US': en, 'ar_AE': ar};
}

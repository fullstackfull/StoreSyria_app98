// ORD-008 -- THE FULFILMENT-STAGE TILE AND ITS CONTROLS, CONTRAST-MEASURED FROM PIXELS.
// =================================================================================================
//
// The owner's decision of 2026-11-30 asks for the Flutter workflow to be verified in
// *"Arabic/English, RTL/LTR, light/dark"*. `order_fulfilment_stage_workflow_test.dart` covers the
// copy and the journey in all four combinations; this file asks the question that one cannot: can
// the merchant READ it.
//
// ── WHY PIXELS AND NOT `Text.style.color` ───────────────────────────────────────────────────────
//
// This repository has been bitten repeatedly by a test that read a DECLARATION and reported it as
// what ships. `status_pill_contrast_test.dart`'s own note says it, and CLAUDE.md records a quick
// colour probe reporting FAIL twice where the real harness read clean, because it measured an
// anchor's inherited colour and an un-composited 15% tint. The tile's fill is a 4.5% tint of the
// accent over the card, and the dark control's fill is an opaque cyan -- so the only honest
// instrument is the composited raster.
//
// ── THE DEFECT THIS WAS WRITTEN TO AVOID, WHICH IS IN THE PRODUCT ALREADY ───────────────────────
//
// The obvious way to style these controls was to copy the "assign" chip two tiles up: an
// `accentColor`-tinted fill with an `accentColor` label. `AppColor.cGreenFont` is
// `StoreSyriaBrand.cyan`, whose own docstring records **2.63:1 on white -- an accent and a
// dark-surface brand, never light-mode text**. So that pattern cannot pass SC 1.4.3 in light mode,
// and the new controls deliberately use the measured brand pair instead
// (`StoreSyriaBrand.blue` / `cyanOnDark`) with `AppButton.labelFor()` choosing the ink. The
// NEGATIVE CONTROL at the end of this file measures the copied pattern and asserts that it would
// have failed, so the choice is recorded as a measurement rather than a preference.
//
// The pre-existing "assign" chip is NOT repaired here: it is another slice's control and changing
// it would be an unrelated visual change inside a fulfilment-stage commit. It is named so the next
// person can find it.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/store_syria_brand.dart';
import 'package:store_go_app/view/screen/order_screen/order_detail_screen.dart';
import 'package:store_go_app/view/widget/app_dialog.dart';

import '../support/golden_harness.dart';
import '../support/nested_fixtures.dart';
import '../support/screen_harness.dart';

// Copied from test/a11y/status_pill_contrast_test.dart, as its siblings do.
double _lum(Color c) {
  double ch(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch((c.r * 255.0).round()) +
      0.7152 * ch((c.g * 255.0).round()) +
      0.0722 * ch((c.b * 255.0).round());
}

double _contrastOf(Color a, Color b) {
  final la = _lum(a) + 0.05;
  final lb = _lum(b) + 0.05;

  return la > lb ? la / lb : lb / la;
}

Color _flatten(Color fg, Color bg) {
  final a = fg.a;

  return Color.fromARGB(
    255,
    ((fg.r * a + bg.r * (1 - a)) * 255.0).round(),
    ((fg.g * a + bg.g * (1 - a)) * 255.0).round(),
    ((fg.b * a + bg.b * (1 - a)) * 255.0).round(),
  );
}

/// The measured text/background pair for one rendered label.
///
/// ── HOW EACH HALF IS OBTAINED, AND WHY THEY COME FROM DIFFERENT PLACES ─────────────────────────
///
/// THE BACKGROUND IS RASTERISED, because that is the half a declaration cannot answer. The tile's
/// fill is a 4.5% tint of the accent over the card, which sits inside a `Container` inside the
/// header card inside the page: nothing short of compositing says what colour is actually behind
/// the letters. CLAUDE.md records a quick probe reporting FAIL twice for exactly this -- "an
/// un-composited 15% tint".
///
/// THE INK IS THE DECLARED `TextStyle.color`, flattened over that background if it is translucent,
/// and that is a correction to this file's first draft rather than a shortcut. The draft took the
/// ink from the raster too: among colours with at least six pixels, the one furthest from the
/// background. MEASURED, that reads a 12sp label's ANTIALIASED RIM and not its ink -- the title
/// declared `#7B8190` came back as `#8E95A2`, 2.88:1 where the declared pair is 3.73:1 -- so the
/// gate was 0.85 stricter than the specification for no reason anybody could act on. WCAG 1.4.3 is
/// defined on the specified foreground and background colours, not on subpixel coverage.
///
/// THE RASTER STILL HAS A JOB, and it is the one that catches the worst defect in this class:
/// [textIsPainted] asserts the rectangle is not a single flat colour. Claude B's verification found
/// option names rendering at 1.00:1 white-on-white, which a declaration comparison alone reports as
/// a pass of nothing.
class _MeasuredPair {
  const _MeasuredPair(this.foreground, this.background, this.ratio, this.distinctColours);

  final Color foreground;
  final Color background;
  final double ratio;

  /// How many distinct opaque colours the label's rectangle rasterised to.
  final int distinctColours;

  /// Something other than the background was painted here.
  bool get textIsPainted => distinctColours > 1;

  @override
  String toString() => '${_hex(foreground)} on ${_hex(background)} = '
      '${ratio.toStringAsFixed(2)}:1 ($distinctColours distinct colours)';

  static String _hex(Color c) =>
      '#${((c.r * 255).round() << 16 | (c.g * 255).round() << 8 | (c.b * 255).round()).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

_MeasuredPair _measure(
  Uint8List bytes,
  int imageWidth,
  Rect rect,
  Color declaredInk,
) {
  final counts = <int, int>{};

  final left = rect.left.floor().clamp(0, imageWidth - 1);
  final right = rect.right.ceil().clamp(0, imageWidth);
  final top = rect.top.floor();
  final bottom = rect.bottom.ceil();

  for (var y = top; y < bottom; y++) {
    for (var x = left; x < right; x++) {
      final i = (y * imageWidth + x) * 4;
      if (i + 3 >= bytes.length) continue;
      if (bytes[i + 3] < 200) continue;

      final key = bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2];
      counts[key] = (counts[key] ?? 0) + 1;
    }
  }

  expect(counts, isNotEmpty, reason: 'the rectangle $rect rasterised to nothing');

  int background = counts.keys.first;
  var best = -1;
  counts.forEach((key, n) {
    if (n > best) {
      best = n;
      background = key;
    }
  });

  final bg = Color(0xFF000000 | background);
  final ink = _flatten(declaredInk, bg);

  return _MeasuredPair(ink, bg, _contrastOf(ink, bg), counts.length);
}

/// Mount the order detail screen, rasterise it, and hand back the bytes plus a rect resolver.
Future<_Shot> _shoot(
  WidgetTester tester, {
  required GoldenCombination combination,
  String stage = 'not_started',
  int orderStatus = 4,
}) async {
  final api = ApiStub()
    ..on(
      'vieworder',
      orderDetailResponse(fulfilmentStage: stage, orderStatus: orderStatus),
    );
  late final OrderController orders;

  await pumpScreen(
    tester,
    const OrderDetailScreen(orderId: '1042'),
    api: api,
    combination: combination,
    register: () {
      orders = Get.put(OrderController());
    },
  );

  await pumpUntil(tester, () => orders.orderDetail != null,
      reason: 'the order never loaded, so the picture would be of a shimmer. '
          'Recorded: ${api.calls}');
  await pumpFrames(tester, frames: 12);
  await drainToasts(tester);

  final boundary =
      kCaptureBoundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;

  late final int width;
  final Uint8List bytes = (await tester.runAsync(() async {
    // `runAsync`, because `toImage()` completes only when the REAL event loop turns and awaiting
    // it inside the fake one hangs until the test times out.
    final ui.Image image = await boundary.toImage(pixelRatio: 1.0);
    width = image.width;
    final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final out = data.buffer.asUint8List();
    image.dispose();

    return out;
  }))!;

  return _Shot(bytes, width, tester);
}

class _Shot {
  const _Shot(this.bytes, this.width, this.tester);

  final Uint8List bytes;
  final int width;
  final WidgetTester tester;

  _MeasuredPair at(Finder finder) => _measure(
        bytes,
        width,
        tester.getRect(finder),
        tester.widget<Text>(finder).style!.color!,
      );
}

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  // 4.5:1 is the bar and not 3:1: the tile's value is 11sp w700 and the control label 12sp w700,
  // both far below WCAG's large-text threshold (18.66px AND bold, or 24px).
  const double smallTextMinimum = 4.5;

  for (final combination in kFourCombinations) {
    testWidgets('the stage label and value are legible in ${combination.name}', (tester) async {
      final shot = await _shoot(tester, combination: combination);

      final bool rtl = combination.direction == TextDirection.rtl;

      final title = shot.at(find.text(rtl ? 'مرحلة التجهيز' : 'Fulfilment stage'));
      final value = shot.at(find.text(rtl ? 'لم يبدأ' : 'Not started'));

      // The TITLE is secondary text at 12sp regular -- still body text, still 4.5:1.
      expect(title.ratio, greaterThanOrEqualTo(smallTextMinimum),
          reason: 'the tile title measured $title in ${combination.name}');
      expect(value.ratio, greaterThanOrEqualTo(smallTextMinimum),
          reason: 'the stage value measured $value in ${combination.name}');

      // THE WHITE-ON-WHITE GUARD. A declaration comparison passes vacuously when the label is
      // painted in its own background, which is the 1.00:1 defect this project has already found
      // once on a real screen.
      expect(title.textIsPainted, isTrue,
          reason: 'the tile title rasterised to one flat colour in ${combination.name}');
      expect(value.textIsPainted, isTrue,
          reason: 'the stage value rasterised to one flat colour in ${combination.name}');
    });

    testWidgets('both controls are legible in ${combination.name}', (tester) async {
      final shot = await _shoot(tester, combination: combination, stage: 'picked');

      final bool rtl = combination.direction == TextDirection.rtl;

      final primary = shot.at(find.text(rtl ? 'تحديد كمُغلَّف' : 'Mark as packed'));
      final secondary = shot.at(find.text(rtl ? 'التراجع عن التجهيز' : 'Undo picking'));

      expect(primary.ratio, greaterThanOrEqualTo(smallTextMinimum),
          reason: 'the filled control measured $primary in ${combination.name}');
      expect(secondary.ratio, greaterThanOrEqualTo(smallTextMinimum),
          reason: 'the outlined control measured $secondary in ${combination.name}');
      expect(primary.textIsPainted, isTrue);
      expect(secondary.textIsPainted, isTrue);
    });
  }

  group('the colour choice is a measurement, not a preference', () {
    test('the accent-on-tint pattern the neighbouring chip uses would have failed', () {
      // THE NEGATIVE CONTROL. `AppColor.cGreenFont` is the brand cyan; the "assign" control two
      // tiles up paints its label in it on a 10% tint of itself over the white card. Measured here
      // so the decision to use the brand PAIR instead is recorded as a number.
      const white = Color(0xFFFFFFFF);
      final tint = _flatten(AppColor.cGreenFont.withValues(alpha: .10), white);
      final copied = _contrastOf(AppColor.cGreenFont, tint);

      expect(copied, lessThan(4.5),
          reason: 'the accent-on-its-own-tint pattern measured '
              '${copied.toStringAsFixed(2)}:1, which would mean it is now safe and this '
              'reasoning is stale -- re-read it before deleting');

      // AND THE PAIR ACTUALLY USED CLEARS IT, in both themes, by construction.
      final lightInk = AppButton.labelFor(StoreSyriaBrand.blue);
      final darkInk = AppButton.labelFor(StoreSyriaBrand.cyanOnDark);

      expect(_contrastOf(lightInk, StoreSyriaBrand.blue),
          greaterThanOrEqualTo(4.5));
      expect(_contrastOf(darkInk, StoreSyriaBrand.cyanOnDark),
          greaterThanOrEqualTo(4.5));
    });
  });
}

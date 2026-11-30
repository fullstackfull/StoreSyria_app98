// P02-K8 / parity gap G8 — the ORDER-SOURCE chip on the order card.
// =================================================================================================
//
// WHY A CONTRAST TEST SHIPS WITH A ONE-LINE CHIP. Every tinted chip this repository has had to
// repair failed the same way, and three of them are on record: `status_pill.dart` was repaired at
// 2.33:1 and 2.74:1, and `product_stock_pill_contrast_test.dart` measured 2.39:1 off a rendered
// PNG. The mechanism is always one saturated hue spent twice — as a 10 % translucent fill and as
// opaque ink on top of that same fill — so the label ends up painted in the colour of its own
// background. A new chip written without a measurement is the next entry in that list.
//
// WHAT THIS CHIP DOES INSTEAD. It introduces NO new colour pair. The ink is the card's own title
// ink and the fill is a 10 % tint of the card's SECONDARY ink, so both values are ones this
// surface was already measured with, and the hue of the label can never be the hue of the fill.
//
// THE CARD'S OWN SECONDARY INK WAS TRIED FIRST AND REJECTED ON THE NUMBER: `#66728C` over its own
// 10 % tint on white measures 4.27:1, which is under SC 1.4.3's 4.5:1 for small text. That is the
// whole reason the chip spends the TITLE ink rather than the secondary one, and it is the kind of
// near-miss that only a computed figure catches.
//
// 4.5:1 AND NOT 3:1. The label is `fontSize: 10.sp` at `FontWeight.w600`. On the 360 pt golden
// surface `.sp` is 1:1, so that is 10 logical pixels ≈ 7.5 pt — far below WCAG's 14 pt-bold
// large-text threshold, so SC 1.4.3 asks 4.5:1.
//
// NOTHING HERE TRUSTS THE TABLE IN `top_orders.dart`. The fill and the label are read off the
// pumped widget tree and composited over the real card colour, and the figures are recomputed on
// every run. If a future palette change moves either ink, this fails with both hex values and the
// measured ratio in the message.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/view/new_widgets/top_orders.dart';

import '../support/golden_harness.dart';

/// The two hosts the card is really painted on, read from `allOrdersListItemWidget`'s own
/// `cardColor` expression.
const _cardLight = Color(0xFFFFFFFF);
const _cardDark = Color(0xFF18263F);

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// [fg] composited onto [bg] — what a merchant's eye actually receives.
Color _flatten(Color fg, Color bg) => Color.fromARGB(
  255,
  ((fg.r * fg.a + bg.r * (1 - fg.a)) * 255.0).round(),
  ((fg.g * fg.a + bg.g * (1 - fg.a)) * 255.0).round(),
  ((fg.b * fg.a + bg.b * (1 - fg.a)) * 255.0).round(),
);

double _contrast(Color fg, Color bg) {
  final l1 = _lum(_flatten(fg, bg)), l2 = _lum(bg);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);

  return (hi + 0.05) / (lo + 0.05);
}

String _hex(Color c) =>
    '#'
    '${(c.r * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.g * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.b * 255).round().toRadixString(16).padLeft(2, '0')}';

/// One order card carrying [source], in the app's real shell.
///
/// `goldenHost` rather than a bare `MaterialApp`: the card reads
/// `Theme.of(context).brightness` AND the process-global `AppColor` that `ThemeController.theme`
/// reassigns, and the chip's label is a `.tr` lookup. A bare `ThemeData(brightness:)` would paint
/// colours the app never paints.
Future<void> _pumpCard(
  WidgetTester tester, {
  required bool dark,
  required TextDirection direction,
  String? source = 'pos',
}) async {
  pinGoldenSurface(tester);

  await tester.pumpWidget(
    goldenHost(
      dark: dark,
      direction: direction,
      child: Builder(
        builder: (context) => SizedBox(
          width: 340,
          child: allOrdersListItemWidget(
            context: context,
            orderId: '#1001',
            date: '12 Jan 2026',
            maskedName: 'Layla',
            price: '120.00',
            primaryBadgeLabel: 0,
            secondaryBadgeLabel: 'Paid',
            orderSource: source,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The chip is the only 10 %-translucent fill this card paints: `deliveryAssignChip` is not built
/// here (no `isAssigned` is passed), and nothing else in `allOrdersListItemWidget` carries a
/// translucent `BoxDecoration` colour at all. The `hasLength(1)` assertion is what keeps that
/// true — if another element ever adopts the same alpha, this fails rather than silently
/// measuring the wrong box.
Container _chip(WidgetTester tester) {
  final chips = tester
      .widgetList<Container>(find.byType(Container))
      .where(
        (c) =>
            c.decoration is BoxDecoration &&
            ((c.decoration! as BoxDecoration).color?.a ?? 1.0) > 0.09 &&
            ((c.decoration! as BoxDecoration).color?.a ?? 1.0) < 0.11,
      )
      .toList();

  expect(
    chips,
    hasLength(1),
    reason:
        'expected exactly one 10 %-translucent fill, the order-source chip. Found '
        '${chips.length} — either the chip changed its alpha or another element now shares it, '
        'and this test is measuring the wrong thing',
  );

  return chips.single;
}

Color _chipFill(WidgetTester tester) =>
    (_chip(tester).decoration! as BoxDecoration).color!;

Color _chipLabel(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byWidget(_chip(tester)),
          matching: find.byType(Text),
        ),
      )
      .toList();

  expect(
    texts,
    hasLength(1),
    reason: 'the order-source chip should hold exactly one label',
  );

  return texts.single.style!.color!;
}

void main() {
  setUpAll(loadAppFonts);
  setUp(resetThemeColours);
  tearDown(resetThemeColours);

  for (final dark in <bool>[false, true]) {
    final theme = dark ? 'dark' : 'light';
    final card = dark ? _cardDark : _cardLight;

    for (final direction in <TextDirection>[
      TextDirection.ltr,
      TextDirection.rtl,
    ]) {
      final dir = direction == TextDirection.rtl ? 'RTL' : 'LTR';

      testWidgets(
        'the order-source label reaches 4.5:1 on its own tint — $theme $dir',
        (tester) async {
          await _pumpCard(tester, dark: dark, direction: direction);

          final chip = _flatten(_chipFill(tester), card);
          final label = _chipLabel(tester);
          final ratio = _contrast(label, chip);

          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason:
                'the order-source label ${_hex(label)} measures '
                '${ratio.toStringAsFixed(2)}:1 against its own composited chip ${_hex(chip)} in '
                '$theme mode. The label is 10 sp w600 — 7.5 pt, small text — so SC 1.4.3 asks '
                '4.5:1. Darken (light) or lighten (dark) the LABEL rather than repainting the '
                'tint',
          );
        },
      );
    }

    /// AND NO CHIP AT ALL FOR AN ORDER THAT CARRIES NO SOURCE. Measured here rather than only in
    /// the widget test, because `_chip`'s `hasLength(1)` is the identification this whole file
    /// depends on: if an absent source ever started painting a chip, every ratio above would be
    /// measuring a box the web never draws.
    testWidgets('an unrecorded source paints no chip at all — $theme', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        dark: dark,
        direction: TextDirection.ltr,
        source: null,
      );

      final chips = tester
          .widgetList<Container>(find.byType(Container))
          .where(
            (c) =>
                c.decoration is BoxDecoration &&
                ((c.decoration! as BoxDecoration).color?.a ?? 1.0) > 0.09 &&
                ((c.decoration! as BoxDecoration).color?.a ?? 1.0) < 0.11,
          )
          .toList();

      expect(
        chips,
        isEmpty,
        reason:
            'an order older than the `order_source` column has no source, and the web draws '
            'nothing for it; a chip here would present an absence as a record',
      );
    });
  }
}

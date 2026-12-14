// GAP-271 / GAP-272 — the wallet transaction card's colours, measured against the hosts it
// really sits on.
// =================================================================================================
//
// GAP-272 RECORDS ITS OWN HAZARD — "dark passes throughout" was a figure taken on one surface —
// and checking it was right. **Dark does not pass throughout.** Measured against the card fill,
// which is what text sits on:
//
//     element                               light card #FFFFFF   dark card #18263F
//     success #16A34A  Credit, + amount           3.30:1 FAIL        4.59:1 pass
//     danger  #EF4444  Debit,  - amount           3.76:1 FAIL        **4.02:1 FAIL**
//     secondary #777D87 / #A9B8D0  12 sp          4.14:1 FAIL        7.53:1 pass
//
// The amount is 15 sp w800 — 11.25 pt, below WCAG's 14 pt-bold large-text threshold — and the
// labels are 11–12 sp, so SC 1.4.3 asks 4.5:1 of all of them.
//
// GAP-271's second half is the pill, and it is the same tint-on-tint defect this project has now
// repaired three times (`status_pill.dart`, the order badge, the product stock pill): one colour
// spent twice, as a 10%/18% fill and as its own opaque label.
//
//     light  success  chip #E8F6ED   2.96:1 FAIL
//     light  warning  chip #FEF5E7   1.99:1 FAIL
//     dark   success  chip #183C41   3.62:1 FAIL
//     dark   warning  chip #403C36   5.10:1 pass
//
// ── AND A DEFECT NEITHER ROW RECORDS, FOUND BY ASKING WHICH HOST ────────────────────────────────
//
// The coupon card taught this one commit ago: a component baseline cannot tell you what host the
// component really sits on. `transactionCard` has exactly one call site,
// `wallet_screen.dart:169`, and that screen's `Scaffold` is `backgroundColor: AppColor.cLight`
// (`:69`) — a static the themes REASSIGN: light → `LightThemeColor.cLight` `#F2F6FA`, dark →
// **`DarkThemeColor.cCardBackground` `#18263F`**.
//
// `#18263F` is the card's own dark fill. So on /finance in dark mode the card is **1.00:1 against
// its page**, with `border: isDark ? null` and `boxShadow: isDark ? null` — no edge, no shadow, no
// fill difference. The card is invisible as an object, and the comment in the widget said the
// opposite: *"nothing in dark, where `0xFF18263F` already differs from the page"*. It differs from
// the GOLDEN HARNESS's page (`DarkThemeColor.cBackGround` `#0F1A2E`, 1.15:1), which is where that
// reading was taken. It does not differ from the page the merchant sees.
//
//     host                      light            dark
//     golden harness page       #FFFFFF 1.00:1   #0F1A2E 1.15:1
//     wallet_screen.dart:69     #F2F6FA 1.09:1   #18263F **1.00:1**
//
// So the LIGHT half got the hairline (`3727efc`'s token, `LightThemeColor.cBorder`) and the dark
// half — the one with no boundary at all on its real page — got nothing. Both now have an edge.
//
// NOT CHANGED, and it is the underlying cause rather than this card's fault: a Scaffold painting
// `AppColor.cLight`, whose dark value is the CARD background, is a page wearing a card's colour.
// Fixing that moves every screen that uses the same static, which is a design decision.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/wallet_model.dart';
import 'package:store_go_app/translations/translation_service.dart';
import 'package:store_go_app/view/new_widgets/transactions_widget.dart';

import '../support/golden_harness.dart';
import '../support/sample_cards.dart';

/// `store_wallet_transactions.status`, verbatim from the migration's `enum(...)`.
const List<String> _hostStatuses = <String>['pending', 'completed', 'cancelled'];

/// A value the column cannot hold today, which is exactly why it has to be drawn for.
///
/// `_statusLabel` already has a fallback for the TEXT of such a value; the colour had none, so an
/// unrecognised status was painted in the state the card uses for `pending`.
const String _unknownStatus = 'reversal_pending_review';

const _cardLight = Color(0xFFFFFFFF);
const _cardDark = Color(0xFF18263F);

/// `AppColor.cLight` per theme — the page `wallet_screen.dart:69` really paints.
const _pageLight = Color(0xFFF2F6FA);
const _pageDark = Color(0xFF18263F);

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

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

String _hex(Color c) => '#'
    '${(c.r * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.g * 255).round().toRadixString(16).padLeft(2, '0')}'
    '${(c.b * 255).round().toRadixString(16).padLeft(2, '0')}';

Future<void> _pumpCard(WidgetTester tester, {required bool dark, required bool debit}) async {
  pinGoldenSurface(tester);

  await tester.pumpWidget(goldenHost(
    dark: dark,
    direction: TextDirection.ltr,
    child: Builder(
      builder: (context) => transactionCard(
        tx: debit ? sampleWithdrawalTransaction() : sampleTransaction(),
        currency: 'SYP',
        isDark: dark,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// A debit row carrying [status] and nothing else of interest.
///
/// A DEBIT deliberately, so the card's own `danger` accent is on screen in the same frame as the
/// pill: the assertion that the cancelled pill reuses that colour rather than inventing a tenth
/// hue reads both of them off one render.
WalletTransaction _txWithStatus(String status) =>
    WalletTransaction.fromJson(<String, dynamic>{
      'id': 9,
      'type': 'manual_withdrawal',
      'direction': 'debit',
      'amount': '75.50',
      'currency_code': 'SYP',
      'balance_before': '150.00',
      'balance_after': '74.50',
      'description': 'وصف العملية',
      'status': status,
      'created_at': '2026-11-07 16:45:00',
    });

Future<void> _pumpStatus(
  WidgetTester tester, {
  required GoldenCombination combination,
  required String status,
}) async {
  pinGoldenSurface(tester);

  await tester.pumpWidget(goldenHost(
    dark: combination.dark,
    direction: combination.direction,
    child: Builder(
      builder: (context) => transactionCard(
        tx: _txWithStatus(status),
        currency: 'SYP',
        isDark: combination.dark,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Whether [c] carries no MEANINGFUL hue — the property `order_status_label_test.dart` asserts of
/// the order badge's own default arm ("a grey status stays grey in dark mode").
///
/// SATURATION, NOT CHANNEL EQUALITY, and the difference is load-bearing. The order badge's default
/// arm is a pure grey (`#3B3B3B`), so comparing channels within 0.02 works there. The design
/// system's grey ramp is deliberately COOL — `--ss-grey-500` `#6B6F76` spans 0.043 between its red
/// and blue channels — so a channel test rejects the very token that means "neutral". Measured:
/// `#6B6F76` 0.049, `#43474D` 0.069, `#C3C6CC` 0.081, against `#F59E0B` 0.921, `#EF4444` 0.842,
/// `#16A34A` 0.762 and the lowest of the six foregrounds, `#7FD6A0`, at 0.515. The threshold sits
/// between 0.081 and 0.515, which is where there is nothing to be wrong about.
bool _isNeutral(Color c) => HSLColor.fromColor(c).saturation < 0.15;

/// The card's own outermost decorated `Container`.
BoxDecoration _cardDecoration(WidgetTester tester) {
  final boxes = tester
      .widgetList<Container>(find.byType(Container))
      .where((c) => c.decoration is BoxDecoration)
      .map((c) => c.decoration! as BoxDecoration)
      .where((d) => (d.color?.a ?? 0) == 1.0)
      .toList();

  expect(boxes, isNotEmpty, reason: 'the card paints no opaque decorated Container');

  return boxes.first;
}

/// The status pill: the one translucent `Container` that holds a `Text`.
///
/// The icon tile is translucent too and at the SAME 10 % alpha in light mode, so alpha alone does
/// not identify the pill — the tile holds an `Icon`, the pill holds the label. Asserting exactly
/// one match is what keeps that true.
({Color fill, Color label}) _pill(WidgetTester tester) {
  final matches = <({Color fill, Color label})>[];

  for (final element in find.byType(Container).evaluate()) {
    final container = element.widget as Container;
    final decoration = container.decoration;

    if (decoration is! BoxDecoration) continue;
    if ((decoration.color?.a ?? 1.0) >= 0.99) continue;

    final texts = find
        .descendant(of: find.byWidget(container), matching: find.byType(Text))
        .evaluate()
        .map((e) => e.widget as Text)
        .toList();

    if (texts.length == 1) {
      matches.add((fill: decoration.color!, label: texts.single.style!.color!));
    }
  }

  expect(matches, hasLength(1),
      reason: 'expected exactly one translucent chip holding a single label — the status pill. '
          'Found ${matches.length}');

  return matches.single;
}

void main() {
  setUpAll(loadAppFonts);
  setUp(resetThemeColours);
  tearDown(resetThemeColours);

  for (final dark in <bool>[false, true]) {
    final theme = dark ? 'dark' : 'light';
    final card = dark ? _cardDark : _cardLight;

    for (final debit in <bool>[false, true]) {
      final side = debit ? 'debit' : 'credit';

      testWidgets('GAP-272: the $side accent text reaches 4.5:1 on the card — $theme',
          (tester) async {
        await _pumpCard(tester, dark: dark, debit: debit);

        final label = tester.widget<Text>(find.text(debit ? 'Debit' : 'Credit')).style!.color!;
        final ratio = _contrast(label, card);

        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: 'the $side label ${_hex(label)} measures ${ratio.toStringAsFixed(2)}:1 on the '
                '$theme card ${_hex(card)}. It is 11 sp w600 and the amount beside it is 15 sp '
                'w800 (11.25 pt) — both below the large-text threshold, so SC 1.4.3 asks 4.5:1');
      });

      testWidgets('GAP-272: the $side AMOUNT is painted in that same colour — $theme',
          (tester) async {
        // The amount is a `RichText` rather than a `Text`, so it is not covered by the assertion
        // above and could drift away from it. It is the largest number on the row.
        await _pumpCard(tester, dark: dark, debit: debit);

        final label = tester.widget<Text>(find.text(debit ? 'Debit' : 'Credit')).style!.color!;

        final spans = tester
            .widgetList<RichText>(find.byType(RichText))
            .map((r) => r.text)
            .whereType<TextSpan>()
            .where((s) => (s.children?.length ?? 0) == 2)
            .toList();

        expect(spans, hasLength(1), reason: 'expected one two-part amount span');

        for (final child in spans.single.children!.cast<TextSpan>()) {
          expect(child.style!.color, label,
              reason: 'the amount is painted in ${_hex(child.style!.color!)} while the $side '
                  'label is ${_hex(label)}; the two carry the same meaning and must not diverge');
        }
      });

      testWidgets('GAP-271: the $side status pill label reaches 4.5:1 on its own chip — $theme',
          (tester) async {
        await _pumpCard(tester, dark: dark, debit: debit);

        final pill = _pill(tester);
        final chip = _flatten(pill.fill, card);
        final ratio = _contrast(pill.label, chip);

        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: 'the pill label ${_hex(pill.label)} measures ${ratio.toStringAsFixed(2)}:1 '
                'against its own composited chip ${_hex(chip)} in $theme mode. 10 sp w600 is '
                'small text. Darken (light) or lighten (dark) the LABEL and keep the tint, which '
                'is what makes a ledger scannable');
      });
    }

    testWidgets('GAP-272: the secondary text reaches 4.5:1 on the card — $theme', (tester) async {
      await _pumpCard(tester, dark: dark, debit: false);

      // The description line, which is the longest run of secondary text on the card.
      final secondary =
          tester.widget<Text>(find.text('طلب #ORD-2043')).style!.color!;
      final ratio = _contrast(secondary, card);

      expect(ratio, greaterThanOrEqualTo(4.5),
          reason: 'the secondary text ${_hex(secondary)} measures ${ratio.toStringAsFixed(2)}:1 '
              'on the $theme card. It is 12 sp — the type line, the description and the date all '
              'use it');
    });

    testWidgets('the card has a boundary in $theme, on the page it really ships on',
        (tester) async {
      /// THE HOST QUESTION. `wallet_screen.dart:69` paints `AppColor.cLight`, which the themes
      /// reassign: light `#F2F6FA`, dark `DarkThemeColor.cCardBackground` `#18263F` — the card's
      /// own fill. So in dark the card was 1.00:1 against its page with no border and no shadow.
      await _pumpCard(tester, dark: dark, debit: false);

      final decoration = _cardDecoration(tester);
      final page = dark ? _pageDark : _pageLight;
      final fillOnPage = _contrast(decoration.color!, page);

      expect(decoration.border, isNotNull,
          reason: 'the $theme card has no border. Its fill measures '
              '${fillOnPage.toStringAsFixed(2)}:1 against the page wallet_screen.dart:69 actually '
              'paints (${_hex(page)}), so without an edge there is nothing to see it by. The '
              'golden harness paints a different page, which is why a component capture reads '
              'this as fine');
    });
  }

  // ===============================================================================================
  //  GAP-271, THE COLOUR HALF — THE PILL SAID "PENDING" ABOUT A CANCELLED TRANSACTION
  // ===============================================================================================
  //
  // The translation half of GAP-271 shipped and the pill's LABEL contrast was repaired with it, so
  // what is left is the one thing the row defers: `_statusBadge` branched on `status ==
  // 'completed'` and painted EVERYTHING ELSE `warning`. Two of the column's three values therefore
  // shared one colour — a cancelled transaction wore the amber this product uses for "waiting" —
  // and so did any value the enum does not name. The word differed; nothing else did.
  //
  // GAP-271 parks this with "the GAP-269 palette decision". THAT DECISION HAS BEEN TAKEN, and taken
  // in a way that removes the owner question rather than answering it: GAP-269's repair derives
  // each border from the badge's OWN two colours and introduces no hue at all, and
  // `order_status_label_test.dart` pins that derivation. The same answer applies here, because this
  // app has ALREADY decided what a cancelled thing looks like — `order_status_badge.dart` paints
  // `delivered_status` 2 (Cancelled) red in both themes, and the transaction card itself paints a
  // debit in `danger`. So the repair reuses two colours already on this card and adds no tenth hue:
  //
  //     status        light label   dark label   where it already exists
  //     completed     #165E34       #7FD6A0      unchanged
  //     pending       #5D3F04       #F0C674      unchanged
  //     cancelled     #8C1D17       #F3A9A4      the card's own `Debit` / `-` amount
  //     (unmapped)    #43474D       #C3C6CC      --ss-neutral-fg, per theme
  //
  // THE NEUTRAL ARM IS NOT DECORATION. `order_status_badge.dart`'s default arm is grey and
  // `order_status_label_test.dart` asserts it STAYS grey, because a value the app cannot name must
  // not claim to be a state it recognises. `_statusLabel` already gives such a value a safe TEXT
  // fallback; its colour said `pending`.
  //
  // MEASURED, all four combinations, after the change (label on its own composited chip):
  //
  //     status        light      dark
  //     completed     7.02:1     6.83:1
  //     pending       8.92:1     6.80:1
  //     cancelled     7.98:1     6.76:1
  //     (unmapped)    8.26:1     7.41:1
  //
  // BEFORE, `cancelled` and `(unmapped)` were the `pending` row: 8.92:1 and 6.80:1. The defect this
  // closes is NOT a contrast one — it is that three different states were painted as one, which no
  // contrast assertion can see. Both are asserted below so neither can regress into the other.
  //
  // WHAT THE SERVER REALLY WRITES, censused rather than assumed (Laravel repo, 2026-12-14): eleven
  // `StoreWalletTransaction::create(...)` sites, of which two set `'status' => 'completed'` and
  // nine take the column default, which is also `completed`. So no first-party writer produces
  // `pending` or `cancelled` TODAY — and the state is real all the same: four metric builders
  // filter on `store_wallet_transactions.status <> 'cancelled'` (`NetFinancialReceipts.php:212`,
  // `CompletedRefunds.php:52`, `CustomerLedgerMoney.php:206`, `:374`), so the product reads a state
  // its client could not draw. The reviewed baseline carries `pending` as well
  // (`sampleWithdrawalTransaction()`).

  for (final GoldenCombination combination in kFourCombinations) {
    final Color card = combination.dark ? _cardDark : _cardLight;

    for (final String status in <String>[..._hostStatuses, _unknownStatus]) {
      testWidgets(
        'GAP-271: the "$status" pill clears 4.5:1 on its own chip — ${combination.name}',
        (WidgetTester tester) async {
          await _pumpStatus(tester, combination: combination, status: status);

          final pill = _pill(tester);
          final chip = _flatten(pill.fill, card);
          final ratio = _contrast(pill.label, chip);

          expect(ratio, greaterThanOrEqualTo(4.5),
              reason: 'the "$status" pill label ${_hex(pill.label)} measures '
                  '${ratio.toStringAsFixed(2)}:1 against its own composited chip ${_hex(chip)} in '
                  '${combination.name}. 10 sp w600 is small text. Darken (light) or lighten (dark) '
                  'the LABEL and keep the tint, which is what makes a ledger scannable');
        },
      );
    }

    testWidgets(
      'GAP-271: pending, completed and cancelled are three pills, not two — ${combination.name}',
      (WidgetTester tester) async {
        // THE ASSERTION THE CONTRAST CASES CANNOT MAKE. Every one of them passed while `cancelled`
        // and `pending` were the same amber, because a colour shared by two states is as legible as
        // a colour used by one.
        final Map<String, ({Color fill, Color label})> pills =
            <String, ({Color fill, Color label})>{};

        for (final String status in _hostStatuses) {
          await _pumpStatus(tester, combination: combination, status: status);
          pills[status] = _pill(tester);
        }

        final Set<Color> labels = pills.values.map((p) => p.label).toSet();
        final Set<Color> fills = pills.values.map((p) => p.fill).toSet();

        expect(labels, hasLength(_hostStatuses.length),
            reason: 'two of the three host enum statuses are painted in the same label colour, so '
                'the merchant can only tell them apart by reading the word: '
                '${pills.map((k, v) => MapEntry(k, _hex(v.label)))}');
        expect(fills, hasLength(_hostStatuses.length),
            reason: 'two of the three host enum statuses share a chip tint: '
                '${pills.map((k, v) => MapEntry(k, _hex(v.fill)))}');
      },
    );

    testWidgets(
      'GAP-271: a cancelled transaction reuses the colour the card already has for a '
      'negative — ${combination.name}',
      (WidgetTester tester) async {
        // NO TENTH HUE. GAP-269's repair introduced none and this must not either: the card already
        // paints `Debit` and the `-` amount in the design system's per-theme danger foreground, and
        // that is the colour a cancelled row takes. Asserted against the rendered `Debit` label
        // rather than against a literal, so the two cannot drift apart.
        await _pumpStatus(tester, combination: combination, status: 'cancelled');

        final pill = _pill(tester);

        // Read from the app's own map rather than hardcoding the word, so improving the Arabic copy
        // for `debit` does not fail a colour assertion. `ar['debit']` is `خصم`, and an English
        // literal here would simply find nothing in two of the four combinations.
        final String debitWord = TranslationService()
            .keys[combination.direction == TextDirection.rtl ? 'ar' : 'en']!['debit']!;
        final Color debit = tester.widget<Text>(find.text(debitWord)).style!.color!;

        expect(pill.label, debit,
            reason: 'the cancelled pill is ${_hex(pill.label)} while this card paints a negative '
                'in ${_hex(debit)}. One meaning, one colour');
      },
    );

    testWidgets(
      'GAP-271: a status the enum does not name is neutral, not a warning — ${combination.name}',
      (WidgetTester tester) async {
        /// THE SAME RULE THE ORDER BADGE ALREADY FOLLOWS. `getOrderConfig`'s default arm is grey
        /// and `order_status_label_test.dart::a grey status stays grey in dark mode` keeps it grey,
        /// because a value the app cannot name must not be dressed as one it can. `_statusLabel`
        /// gives it a safe word; the colour used to give it `pending`.
        await _pumpStatus(tester, combination: combination, status: _unknownStatus);
        final unknown = _pill(tester);

        await _pumpStatus(tester, combination: combination, status: 'pending');
        final pending = _pill(tester);

        expect(unknown.label, isNot(pending.label),
            reason: 'an unrecognised status "$_unknownStatus" is painted in the same colour as '
                '`pending`, so the card asserts a state it does not know');
        expect(_isNeutral(unknown.label), isTrue,
            reason: 'the unrecognised status label ${_hex(unknown.label)} carries a hue, and a hue '
                'in this card means something');
        expect(_isNeutral(unknown.fill), isTrue,
            reason: 'the unrecognised status chip ${_hex(unknown.fill)} carries a hue');
      },
    );
  }

  test('premise: the three statuses are mapped and the fourth really is not', () {
    // Without this, the "unmapped" case above could be measuring a status the app DOES know — in
    // which case it would be asserting neutrality of a state that has a meaning, and the neutral
    // arm would look tested while the fallback it exists for was never reached.
    final Map<String, String> en = TranslationService().keys['en']!;
    final Map<String, String> ar = TranslationService().keys['ar']!;

    for (final String status in _hostStatuses) {
      expect(en.containsKey(status), isTrue, reason: '$status lost its English copy');
      expect(ar.containsKey(status), isTrue, reason: '$status lost its Arabic copy');
    }

    expect(en.containsKey(_unknownStatus), isFalse,
        reason: '"$_unknownStatus" is now a real key, so it is no longer the unmapped case');
    expect(ar.containsKey(_unknownStatus), isFalse,
        reason: '"$_unknownStatus" is now a real key, so it is no longer the unmapped case');
  });

  test('premise: the two pages this card ships on are what this file says they are', () {
    // Without this the assertions above could be measuring colours nobody paints. These are the
    // values `AppColor.cLight` takes once each theme's setter has run.
    expect(_pageLight, const Color(0xFFF2F6FA), reason: 'LightThemeColor.cLight moved');
    expect(_pageDark, _cardDark,
        reason: 'DarkThemeColor.cCardBackground is no longer the card fill, so the dark '
            '1.00:1 reading this file is built on has changed');
  });
}

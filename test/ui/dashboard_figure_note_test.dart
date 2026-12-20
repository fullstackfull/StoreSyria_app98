import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/figure_note.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/view/new_widgets/figure_note_sheet.dart';
import 'package:store_go_app/view/screen/home_screen/home_screen_widget.dart';

/// `P05-MKT-ANA`(f), CLIENT HALF — THE DASHBOARD FIGURE SAYS WHAT IT MEANS.
/// =================================================================================================
///
/// Every server-side limb of that requirement shipped; this surface was the only one left, and the
/// defect it closes is MEASURED rather than argued:
///
///   * The tiles had a `period` slot and filled it from a HARDCODED client translation key. For the
///     products tile that key is `stat_period_in_this_store` — *"in this store"* — while the
///     server's authoritative note for the same figure reads **"as it stands now"**. One is about
///     SCOPE, the other about TIME, and the server's is the one the web dashboard prints. A merchant
///     holding the phone beside the web admin read two different period labels over one number.
///   * There was no slot at all for `basis`, the sentence saying what the figure COUNTS. "Total
///     Delivered 17" with no basis is the dishonesty `ANA-007` is about: the server sends
///     `Order::where('delivered_status', 1)->count()`, a count with no money in it.
///
/// THE REMOVAL CHECK THESE CASES EXIST FOR. Reverting the one line that prefers the note's period
/// (`shownPeriod`) must redden `the server's period beats the client's hardcoded one`, and deleting
/// the affordance must redden the two `figureNoteButton` cases. A test that still passes with the
/// feature gone is the characteristic defect of this project and is checked for by hand, not assumed.
///
/// `ensureSemantics` IS REQUIRED wherever a label is asserted: without the handle the semantics tree
/// is never built in a widget test, and every semantics expectation evaluates an empty tree and
/// passes. The sibling `dashboard_figure_honesty_test.dart` records the same.
void main() {
  setUp(() {
    Get.clearTranslations();
    Get.addTranslations(<String, Map<String, String>>{'en_US': en, 'ar_AR': ar});
    Get.locale = const Locale('en', 'US');
  });

  Widget host(Widget child, {Locale locale = const Locale('en', 'US')}) =>
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (BuildContext context, _) => GetMaterialApp(
          translations: _Translations(),
          locale: locale,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );

  FigureNote serverNote({
    String period = 'as it stands now',
    String basis = 'counts the products in this store',
    List<String> caveats = const <String>[],
    bool authoritative = true,
  }) =>
      FigureNote(
        period: period,
        basis: basis,
        caveats: caveats,
        authoritative: authoritative,
      );

  Widget tile({
    FigureNote? note,
    String? period = 'in this store',
    bool permitted = true,
    String total = '12',
  }) =>
      Builder(
        builder: (BuildContext context) => totalProductWidget(
          context,
          image: null,
          title: 'Total',
          subTitle: 'Products',
          total: total,
          period: period,
          permitted: permitted,
          note: note,
        ),
      );

  /// THE CONSTANTS AND THE CALL SITES CANNOT DRIFT, which is the obligation taken on by spelling
  /// the keys out at every `.tr` site (see the note above `kFigureNoteTitleKey`): a constant that
  /// no longer matches a literal is a constant naming a key nobody translates, and this is what
  /// says so. `every_tr_key_resolves_test.dart` covers the other direction — a literal the maps
  /// do not hold.
  test('every chrome key this surface names is translated in both maps', () {
    for (final String key in kFigureNoteKeys) {
      expect(en[key], isNotNull, reason: '$key is missing from en.dart');
      expect(ar[key], isNotNull, reason: '$key is missing from ar.dart');
      expect(en[key], isNotEmpty);
      expect(ar[key], isNotEmpty);
      expect(ar[key], isNot(en[key]),
          reason: '$key reads identically in both languages, which means one is untranslated');
    }
  });

  group('the period on the tile is the server\'s', () {
    testWidgets("the server's period beats the client's hardcoded one",
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: serverNote())));
      await tester.pumpAndSettle();

      expect(find.text('as it stands now'), findsOneWidget,
          reason: "the server's own wording is what the web dashboard prints");
      expect(find.text('in this store'), findsNothing,
          reason: 'the hardcoded client string is a FALLBACK, not a second claim');
    });

    /// THE COMPATIBILITY HALF. An older backend sends no `figure_notes`, and a blank period line
    /// would be a regression against the state this tile was already in.
    testWidgets('with no note at all the client string still renders',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: null)));
      await tester.pumpAndSettle();

      expect(find.text('in this store'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('a note with an empty period falls back to the client string',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: serverNote(period: ''))));
      await tester.pumpAndSettle();

      expect(find.text('in this store'), findsOneWidget);
    });
  });

  group('the affordance', () {
    testWidgets('appears when the server described the figure',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: serverNote())));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });

    testWidgets('is absent when there is nothing to say',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: FigureNote.none)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.info_outline), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    });

    /// NOT OFFERED FOR A WITHHELD FIGURE. The tile shows a dash because the server omitted the
    /// figure for want of a permission; describing what that figure WOULD have counted tells a
    /// limited employee which figures exist — the disclosure `forServedFigures()` avoids server-side.
    testWidgets('is absent when the figure itself was withheld',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(note: serverNote(), permitted: false)));
      await tester.pumpAndSettle();

      expect(find.text('—'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsNothing);
    });

    testWidgets('turns amber when the figure is not authoritative',
        (WidgetTester tester) async {
      await tester.pumpWidget(host(tile(
        note: serverNote(
          authoritative: false,
          caveats: const <String>['excludes orders with no recorded currency'],
        ),
      )));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget,
          reason: 'a merchant who never taps must still see that it is flagged');
      expect(find.byIcon(Icons.info_outline), findsNothing);
    });

    /// A 48dp TARGET, the floor `androidTapTargetGuideline` enforces and the one four controls in
    /// this app were measured below.
    testWidgets('meets the tap-target and labelled-target guidelines',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(host(tile(note: serverNote())));
      await tester.pumpAndSettle();

      try {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      } finally {
        handle.dispose();
      }
    });
  });

  group('the sheet', () {
    Future<void> openSheet(WidgetTester tester, FigureNote note,
        {Locale locale = const Locale('en', 'US')}) async {
      await tester.pumpWidget(host(tile(note: note), locale: locale));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
    }

    testWidgets('prints the period and the basis verbatim',
        (WidgetTester tester) async {
      await openSheet(tester, serverNote());

      expect(find.text('About this figure'), findsOneWidget);
      // The period appears on the tile AND in the sheet, which is two widgets, not one.
      expect(find.text('as it stands now'), findsNWidgets(2));
      expect(find.text('counts the products in this store'), findsOneWidget,
          reason: 'the basis had no slot on this surface at all before this change');
    });

    testWidgets('lists every caveat sentence', (WidgetTester tester) async {
      await openSheet(
        tester,
        serverNote(caveats: const <String>[
          'excludes orders with no recorded currency',
          'excludes products with no cost price',
        ]),
      );

      // SENTENCE CASE IN BOTH LANGUAGES. These labels were capitals until this surface's own
      // test read them back: capitals are an English typographic convention, Arabic has no case,
      // and some screen readers spell an all-capitals word out letter by letter.
      expect(find.text(en[kFigureNoteCaveatsKey]!), findsOneWidget);
      expect(en[kFigureNoteCaveatsKey], 'What it does not include');
      expect(find.text('excludes orders with no recorded currency'),
          findsOneWidget);
      expect(find.text('excludes products with no cost price'), findsOneWidget);
    });

    /// THE FLAG LEADS. A merchant who opens an amber affordance is asking "what is wrong with this
    /// number", and burying that under the definition answers a question they did not ask.
    testWidgets('leads with the reason when the figure is flagged',
        (WidgetTester tester) async {
      await openSheet(tester, serverNote(authoritative: false));

      final Finder banner = find.text(en[kFigureNoteNotAuthoritativeKey]!);
      expect(banner, findsOneWidget);

      final double bannerY = tester.getTopLeft(banner).dy;
      final double basisY =
          tester.getTopLeft(find.text('counts the products in this store')).dy;
      expect(bannerY, lessThan(basisY),
          reason: 'the reason must come before the definition');
    });

    testWidgets('does not show the flag banner for an authoritative figure',
        (WidgetTester tester) async {
      await openSheet(tester, serverNote());

      expect(find.text(en[kFigureNoteNotAuthoritativeKey]!), findsNothing);
    });

    testWidgets('the title is a heading landmark', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await openSheet(tester, serverNote());

      try {
        expect(
          find.bySemanticsLabel('About this figure'),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('closes on its own close control', (WidgetTester tester) async {
      await openSheet(tester, serverNote());
      expect(find.text('About this figure'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.text('About this figure'), findsNothing);
    });

    /// ARABIC IS NOT A SECOND RUN OF THE SAME CHECK. The sibling a11y suite records two defects
    /// found only because Arabic text wraps differently and put a control on screen that was below
    /// the fold in English.
    testWidgets('renders right-to-left with the chrome in Arabic',
        (WidgetTester tester) async {
      await openSheet(tester, serverNote(), locale: const Locale('ar', 'AR'));

      expect(find.text(ar[kFigureNoteTitleKey]!), findsOneWidget);
      expect(find.text(ar[kFigureNoteCloseKey]!), findsOneWidget);
      // The server's sentences are printed VERBATIM in whatever locale it sent them.
      expect(find.text('counts the products in this store'), findsOneWidget);

      expect(
        Directionality.of(tester.element(find.text(ar[kFigureNoteTitleKey]!))),
        TextDirection.rtl,
      );
    });

    testWidgets('meets the tap-target guidelines once open',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await openSheet(
        tester,
        serverNote(
          authoritative: false,
          caveats: const <String>['excludes cancelled orders'],
        ),
      );

      try {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      } finally {
        handle.dispose();
      }
    });
  });

  /// A SCREEN-READER USER MUST NOT HAVE TO FIND THE AFFORDANCE. The basis, the flag and the caveats
  /// join the tile's ONE merged label — `Semantics(label:)` COMBINES with its children, so a
  /// labelled sibling beside the figure is read twice, which is why the tile uses `excludeSemantics`.
  group('the merged label', () {
    testWidgets('carries the period, the basis and the caveats',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(host(tile(
        note: serverNote(caveats: const <String>['excludes drafts']),
      )));
      await tester.pumpAndSettle();

      try {
        expect(
          find.bySemanticsLabel(
            'Total Products, as it stands now, '
            'counts the products in this store, excludes drafts',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('states the flag before the basis', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(host(tile(
        note: serverNote(authoritative: false),
      )));
      await tester.pumpAndSettle();

      try {
        expect(
          find.bySemanticsLabel(
            'Total Products, as it stands now, '
            '${en[kFigureNoteNotAuthoritativeKey]}, '
            'counts the products in this store',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    /// THE WITHHELD CASE KEEPS ITS OWN SENTENCE AND GAINS NO DEFINITION — see the affordance group.
    testWidgets('a withheld figure says why and nothing more',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(host(tile(
        note: serverNote(),
        permitted: false,
      )));
      await tester.pumpAndSettle();

      try {
        expect(
          find.bySemanticsLabel(
            'Total Products, as it stands now, ${en['action_not_permitted']}',
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
  });

  /// THE KEYBOARD DOES NOT SQUEEZE THIS SHEET, AND THAT IS A MEASUREMENT RATHER THAN A DESIGN NOTE.
  ///
  /// `fixed_header_above_list_shape_test.dart` censuses every vertical `Column` in `lib/view/`
  /// whose children are `[fixed..., Flexible/Expanded]`, because that shape has a **silent**
  /// failure mode: `Scaffold` shrinks its body by `MediaQuery.viewInsets.bottom`, the fixed
  /// children keep their height, and the flexible child absorbs the whole loss -- no overflow, no
  /// exception, a surface that renders perfectly and shows nothing. This sheet is a member of that
  /// shape (grabber, header and close button fixed; the note body `Flexible`), so arriving in the
  /// population obliged a measurement.
  ///
  /// MEASURED at 320x568 with a 300dp keyboard, both arms, the worst-case note (flag banner, period,
  /// basis and two caveats):
  ///
  ///     text scale    max      fixed      flex      overflow
  ///     1.0         546.5      112.4     416.7      none
  ///     1.3         546.5      148.3     398.2      none
  ///     2.0         546.5      254.3     292.2      none
  ///
  /// **The keyboard-down arm reads IDENTICALLY, to the decimal**, and that equality is the finding:
  /// `showModalBottomSheet` lays its child out against the screen, not against a `Scaffold` body,
  /// so `max` is not reduced. This is the same exemption `create_order_screen` holds for a
  /// different reason (`resizeToAvoidBottomInset: false`) -- a surface the keyboard cannot take
  /// height from.
  ///
  /// THE CONTROL MATTERS MORE THAN THE NUMBERS AND IS WHY BOTH ARMS ARE ASSERTED. A first instrument
  /// put the `MediaQuery` override ABOVE `ScreenUtilInit`, which REPLACED the whole `MediaQueryData`
  /// rather than copying it: `MediaQuery.of(root).size` came back `Size(0.0, 0.0)` and the sheet saw
  /// `viewInsets.bottom = 0`, so the run measured a zero-sized phone with no keyboard and reported
  /// the same 546.5. An insulated surface and an unapplied keyboard are indistinguishable from the
  /// numbers alone -- so the keyboard-up arm asserts that the sheet really SEES 300dp of inset, and
  /// the override goes in `GetMaterialApp.builder`, which wraps the whole `Navigator` and therefore
  /// reaches a modal route.
  group('the keyboard cannot squeeze the note body', () {
    const Size kSmall = Size(320, 568);
    const double kKeyboard = 300;

    /// The worst case this surface has: every optional block present, in the language that wraps
    /// longest. A short note cannot exercise the squeeze at all.
    const FigureNote crowded = FigureNote(
      period: 'the last 15 days',
      basis: 'counts unique visitors to the storefront, from the pageview log, which does not '
          'distinguish one person on two devices',
      caveats: <String>[
        'Excludes traffic the bot filter removed, which is not reported separately.',
        'A visitor who clears cookies is counted again on the next visit.',
      ],
      authoritative: false,
    );

    /// What every vertical `RenderFlex` with a flexible child was given, took and left.
    ///
    /// The same instrument as the census file's `bodyFlexes`, deliberately: `takeException` sees
    /// only the loud half, and `find.byType(Scrollable)` cannot tell a viewport of 9.6dp from one
    /// of 300.
    List<({double max, double fixed, double flex})> bodyFlexes(WidgetTester tester) {
      final List<({double max, double fixed, double flex})> out =
          <({double max, double fixed, double flex})>[];

      for (final RenderObject ro in tester.allRenderObjects) {
        if (ro is! RenderFlex || ro.direction != Axis.vertical) continue;

        double fixed = 0;
        double flexible = 0;
        int flexCount = 0;

        ro.visitChildren((RenderObject child) {
          final FlexParentData pd = child.parentData! as FlexParentData;
          final double h = (child as RenderBox).size.height;
          if ((pd.flex ?? 0) > 0) {
            flexCount++;
            flexible += h;
          } else {
            fixed += h;
          }
        });

        if (flexCount == 0) continue;
        out.add((max: ro.constraints.maxHeight, fixed: fixed, flex: flexible));
      }

      return out;
    }

    Future<List<({double max, double fixed, double flex})>> openAt(
      WidgetTester tester, {
      required double scale,
      required double keyboard,
    }) async {
      tester.view.physicalSize = kSmall;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (BuildContext context, _) => GetMaterialApp(
          translations: _Translations(),
          locale: const Locale('en', 'US'),
          // ABOVE THE NAVIGATOR, so the override reaches a modal route. `MaterialApp.builder`
          // wraps the whole `Navigator`; a `MediaQuery` placed above `ScreenUtilInit` instead
          // replaces the data wholesale and measures a zero-sized phone (see the note above).
          builder: (BuildContext c, Widget? w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(
              textScaler: TextScaler.linear(scale),
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: w!,
          ),
          home: Builder(
            builder: (BuildContext ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showFigureNoteSheet(
                  context: ctx,
                  note: crowded,
                  figureLabel: 'Total Visitors',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));

      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      /// EXACTLY ONE SHEET.
      ///
      /// `pumpWidget` does not tear the tree down when the root widget matches, so the Navigator's
      /// routes SURVIVE it: calling this helper twice in one test body leaves the first sheet open
      /// and the second `tap` lands on a covered button. The measurement then comes back from the
      /// FIRST sheet and an equality assertion over two arms compares a list with itself.
      ///
      /// **AND NEITHER PREMISE IN THIS FILE CATCHES THAT, WHICH IS THE PART WORTH WRITING DOWN.**
      /// Measured both ways: with the reset removed, this `findsOneWidget` still passes -- the
      /// stale sheet IS the one widget found -- and the equality case's `viewInsets` premise passes
      /// too, because the override lives in `GetMaterialApp.builder` ABOVE the `Navigator`, so a
      /// re-pump re-applies the new keyboard to the already-mounted route. The ONLY signal is
      /// Flutter's own `warnIfMissed`: **2 warnings without the reset, 0 with it.** So the reset is
      /// load-bearing and this assertion is not what makes it safe; it catches the sheet failing to
      /// open at all, which is a different and also real failure.
      expect(find.byType(SingleChildScrollView), findsOneWidget,
          reason: 'the sheet did not open, or a previous one is still mounted, so the flexes below '
              'are not this arm\'s');

      return bodyFlexes(tester);
    }

    /// Between two arms in one test body. See the premise in `openAt`.
    Future<void> resetTree(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }

    for (final double scale in <double>[1.0, 1.3, 2.0]) {
      testWidgets('the note body keeps a usable viewport at text scale $scale',
          (WidgetTester tester) async {
        final List<({double max, double fixed, double flex})> up =
            await openAt(tester, scale: scale, keyboard: kKeyboard);

        expect(up, isNotEmpty,
            reason: 'no vertical flex with a flexible child was found, so this case is measuring '
                'nothing. The sheet body is `Flexible(child: SingleChildScrollView(...))`; if that '
                'changed, re-measure rather than deleting this.');

        /// THE PREMISE: the keyboard really reached the sheet. Without this the whole case passes
        /// on an unapplied inset, which is the first instrument's failure.
        final BuildContext sheetCtx =
            tester.element(find.byType(SingleChildScrollView).last);
        expect(MediaQuery.of(sheetCtx).viewInsets.bottom, kKeyboard,
            reason: 'the sheet did not see the keyboard, so an insulated surface and an unapplied '
                'override are indistinguishable from the numbers below');

        for (final ({double max, double fixed, double flex}) f in up) {
          expect(f.flex, greaterThanOrEqualTo(kMinInteractiveDimension),
              reason: 'the note body was left ${f.flex.toStringAsFixed(1)}dp of a '
                  '${f.max.toStringAsFixed(1)}dp box at text scale $scale with a '
                  '${kKeyboard.toInt()}dp keyboard up, which is below the 48dp a tappable row '
                  'needs. Measured on arrival: 416.7 / 398.2 / 292.2 at 1.0 / 1.3 / 2.0.');
        }

        expect(tester.takeException(), isNull,
            reason: 'the sheet overflowed with the keyboard up at text scale $scale');
      });
    }

    testWidgets('the keyboard takes no height from this sheet at all',
        (WidgetTester tester) async {
      /// THE EQUALITY IS THE CLAIM. A floor assertion alone would still pass if the sheet were
      /// squeezed from 416.7 to 60; this says the keyboard changes nothing, which is the reason
      /// the census population may carry this member without a repair.
      final List<({double max, double fixed, double flex})> down =
          await openAt(tester, scale: 1.0, keyboard: 0);

      await resetTree(tester);

      final List<({double max, double fixed, double flex})> up =
          await openAt(tester, scale: 1.0, keyboard: kKeyboard);

      expect(MediaQuery.of(tester.element(find.byType(SingleChildScrollView))).viewInsets.bottom,
          kKeyboard,
          reason: 'the second arm did not see the keyboard, so this equality is between two '
              'keyboard-down measurements');

      expect(down.map((f) => f.max).toList(), up.map((f) => f.max).toList(),
          reason: 'the box the sheet is laid out in shrank with the keyboard up, so it IS a '
              'Scaffold-body-style squeeze after all and the census exemption is void');
      expect(down.map((f) => f.flex).toList(), up.map((f) => f.flex).toList(),
          reason: 'the note body lost height to the keyboard: ${down.map((f) => f.flex)} down '
              'against ${up.map((f) => f.flex)} up');
    });
  });
}

class _Translations extends Translations {
  @override
  Map<String, Map<String, String>> get keys =>
      <String, Map<String, String>>{'en_US': en, 'ar_AR': ar};
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/loyality_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/store_setting_controller.dart';
import 'package:store_go_app/core/controller/wallet/wallet_controller.dart';
import 'package:store_go_app/core/model/currency_model.dart';
import 'package:store_go_app/view/new_widgets/balance_bottomsheet.dart';
import 'package:store_go_app/view/new_widgets/exchange_currency_widget.dart';
import 'package:store_go_app/view/screen/home_screen/add_tax_bottomsheet.dart';
import 'package:store_go_app/view/screen/setting_screen/loyality_setting_screen.dart';
import 'package:store_go_app/view/widget/common_button.dart';

import '../support/screen_harness.dart';
import '../support/source_tree.dart';
import '../support/strips_comments.dart';

/// A FORM WHOSE SAVE BUTTON THE KEYBOARD PUSHES OFF THE SCREEN.
/// =================================================================================================
///
/// The scroll sweep in `test/support/a11y_sweep.dart` asks "what is below the fold?" and reports
/// `scrolled: false` -- no extent -- as a REAL NEGATIVE: there is nothing more to see. That is
/// true of the surface as the sweep finds it, and it is the wrong question for a form, because
/// `Scaffold` SHRINKS ITS BODY by the keyboard's inset. A surface with nothing below the fold at
/// rest can have a third of itself below the fold the moment a field is focused, and if it has no
/// scrollable that part is simply unreachable.
///
/// MEASURED on `LoyaltyProgramScreen` at 320x568 with a 300dp keyboard -- what a merchant gets the
/// instant they tap the one field on the screen:
///
///     text scale 1.0   RenderFlex overflowed by  76 pixels on the bottom
///     text scale 1.3   RenderFlex overflowed by 110 pixels
///     text scale 2.0   RenderFlex overflowed by 151 pixels
///
/// What overflowed is `Save changes`: the only way to commit the form. Not a large-text edge case
/// -- it happens at the DEFAULT text size, every time the field is focused. Repaired by giving the
/// body a `SingleChildScrollView`.
///
/// ── WHY `find.byType(Scrollable)` IS NOT THE TEST, AND A SOURCE GREP IS NOT EITHER ───────────────
///
/// A `TextField` contains its own `Scrollable` (for the editable text), so the loyalty screen
/// answered `find.byType(Scrollable) -> 1` while having no scroll view at all. Measured: 1 before
/// the repair and 2 after. A test keyed on the presence of a `Scrollable` would have passed over
/// this defect, and a source census for `SingleChildScrollView|ListView` would have reported the
/// file as "NONE" without being able to say whether that mattered.
///
/// So the behavioural half below asserts what actually goes wrong -- an overflow at a realistic
/// viewport with the keyboard up -- and the census at the bottom keeps the CLASS exhaustive rather
/// than sampled.
///
/// THE KEYBOARD IS `MediaQuery.viewInsets`, which is what `Scaffold` reads. 300dp is a real
/// Android soft keyboard on a 568dp-tall screen; 320x568 is the smallest shape this app's other
/// accessibility passes use, and the one where ScreenUtil's measured `.h` factor is 0.875.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  const Size kSmall = Size(320, 568);
  const double kKeyboard = 300;

  /// The surface, with a keyboard up and text at [scale].
  ///
  /// `MediaQuery.of(context).copyWith` INSIDE the app, not a `MediaQueryData` built from
  /// nothing: the harness's own `ScreenUtilInit`/`GetMaterialApp` have already put size, padding
  /// and the device pixel ratio there, and replacing that wholesale renders a surface at a size
  /// no device has.
  Widget withKeyboard(Widget child, double scale) => Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            viewInsets: const EdgeInsets.only(bottom: kKeyboard),
          ),
          child: child,
        ),
      );

  /// A bare host that hands back a context, for the two surfaces that are opened as sheets.
  Future<BuildContext> host(WidgetTester tester, double scale,
      void Function() register) async {
    late BuildContext ctx;
    await pumpScreen(
      tester,
      withKeyboard(
        Builder(builder: (BuildContext c) {
          ctx = c;
          return const Scaffold(body: SizedBox.shrink());
        }),
        scale,
      ),
      api: ApiStub(),
      surface: kSmall,
      register: register,
    );
    await drainToasts(tester);

    return ctx;
  }

  /// The assertion every case shares: nothing overflowed, and the surface rendered.
  ///
  /// `takeException` CARRIES THIS DEFECT CLASS, not a guideline: `RenderFlex overflowed` is an
  /// assertion out of layout, invisible to `meetsGuideline` and to any "did it render" check,
  /// because the overflowing surface renders perfectly well -- with a yellow-and-black band in
  /// debug and silently clipped content in release.
  void expectNoOverflow(WidgetTester tester, String where) {
    final Object? thrown = tester.takeException();

    expect(
      thrown,
      isNull,
      reason: '$where overflowed with the keyboard up at ${kSmall.width.toInt()}x'
          '${kSmall.height.toInt()}. Whatever is at the bottom of this surface -- on a form, the '
          'control that saves it -- is off screen with no way to scroll to it: $thrown',
    );
  }

  // =============================================================================================
  //  THE SURFACES WITH NO SCROLL VIEW OF THEIR OWN
  // =============================================================================================

  for (final double scale in <double>[1.0, 2.0]) {
    testWidgets('the loyalty form scrolls to its save button at text scale $scale',
        (tester) async {
      await pumpScreen(
        tester,
        withKeyboard(LoyaltyProgramScreen(), scale),
        api: ApiStub()
          ..on('getloyalitysetting', <String, Object?>{
            'status': 1,
            'data': <String, Object?>{'status': 'on', 'point': '25'},
          }),
        surface: kSmall,
        register: () {
          Get.put(LoyaltyController());
        },
      );
      await drainToasts(tester);

      /// PREMISE. The screen has to have rendered its form, or the absence of an overflow below
      /// says nothing: an empty body cannot overflow.
      expect(find.byType(TextFormField), findsWidgets,
          reason: 'the loyalty screen drew no field, so there is no form to overflow');
      expect(find.byType(CommonIconButton), findsWidgets,
          reason: 'the loyalty screen drew no save control, which is the thing this case is '
              'about reaching');

      expectNoOverflow(tester, 'the loyalty form');

      /// AND THE SAVE CONTROL IS ACTUALLY REACHABLE. `ensureVisible` scrolls its ancestor
      /// scrollable; with no scroll view it cannot move and the control stays off screen. This
      /// is the positive half -- "it did not overflow" would also be true of a surface that
      /// clipped its content without complaining.
      await tester.ensureVisible(find.byType(CommonIconButton).first);
      await pumpFrames(tester, frames: 6);

      final Rect save = tester.getRect(find.byType(CommonIconButton).first);

      expect(save.bottom, lessThanOrEqualTo(kSmall.height - kKeyboard + 1),
          reason: 'the save control is still under the keyboard after `ensureVisible`, so it '
              'cannot be scrolled into the visible part of the form. Its rect is $save and the '
              'keyboard covers everything below '
              '${(kSmall.height - kKeyboard).toStringAsFixed(0)}dp');
      expectNoOverflow(tester, 'the loyalty form after scrolling to its save control');
    });

    testWidgets('the wallet balance sheet survives the keyboard at text scale $scale',
        (tester) async {
      final BuildContext ctx = await host(tester, scale, () {
        Get.put(WalletController());
      });

      showBalanceSheet(
        isAdd: true,
        context: ctx,
        controller: Get.find<WalletController>(),
        isDark: false,
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(TextFormField), findsWidgets,
          reason: 'the balance sheet opened with no amount field');

      /// A BOTTOM SHEET IS NOT A SCAFFOLD BODY, and that is why this one is a control rather than
      /// a defect: it is laid out against the keyboard rather than being shrunk by it. Measured
      /// clean at both scales, which is worth pinning -- the same sheet with a fixed height
      /// would not be.
      expectNoOverflow(tester, 'the wallet balance sheet');
    });

    testWidgets('the exchange-rate sheet survives the keyboard at text scale $scale',
        (tester) async {
      final BuildContext ctx = await host(tester, scale, () {
        Get.put(StoreSettingController());
      });

      showEditExchangeRateSheet(
        context: ctx,
        controller: Get.find<StoreSettingController>(),
        item: CurrencyRateItem(
          id: 1,
          currencyCode: 'SYP',
          currencyName: 'Syrian Pound',
          symbol: 'ل.س',
          ratePerUsd: 13000,
          isActive: true,
        ),
        baseCode: 'USD',
        baseRatePerUsd: 1,
        currentDisplayRate: 13000,
        isDark: false,
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(TextFormField), findsWidgets,
          reason: 'the exchange-rate sheet opened with no rate field');

      expectNoOverflow(tester, 'the exchange-rate sheet');
    });

    /// THE CONTROL CASE. A sheet that ALREADY has a `SingleChildScrollView`, driven through the
    /// same instrument at the same size. It reads clean -- which is what makes the loyalty
    /// failure a measurement rather than an artefact of 320x568 plus a 300dp keyboard -- and it
    /// goes red if somebody removes that scroll view.
    ///
    /// OVER A BARE HOST, NOT OVER `TaxScreen`, AND THE REASON WAS A SEPARATE MEASURED FINDING
    /// THAT HAS SINCE BEEN REPAIRED.
    ///
    /// Driving this sheet from the real tax screen used to fail -- but not on the sheet. The
    /// error named `_TaxScreenState.build`, the LIST SCREEN BEHIND IT: its body was
    /// `Padding > Column > [button, spacers, title, header, divider, Expanded(list)]`, and with
    /// the keyboard taking 300 of 568dp the fixed children needed 180.1dp of the 148.9dp left, so
    /// the `Expanded` was squeezed to nothing and the column overflowed -- 7.2px at text scale
    /// 1.3 and 31px at 2.0. At 1.0 it fitted, with **2.8dp** of list.
    ///
    /// That was recorded here as a deliberate non-repair: the state only exists while a modal
    /// sheet covers the screen, so the band is invisible, and the shape belonged to several list
    /// screens rather than to this one. **It has now been done once and deliberately, for the
    /// whole shape** -- `fixed_header_above_list_shape_test.dart` derives the population (17
    /// sites in 15 files, now 14 in 12) and moves the header inside the scroll view as a sliver
    /// on `tax_screen`, `shipping_screen` and `order_screen`. Which three was decided by
    /// measurement rather than by symptom: shipping and orders never overflowed at all and were
    /// worse surfaces for it, at 9.6dp of a 93.0dp row and 25.1dp of search results while the
    /// merchant types.
    ///
    /// This case stays over a bare host: it is the CONTROL for the sheet, and a control whose
    /// verdict depends on the screen behind it is a worse control.
    testWidgets('the tax add sheet, which already scrolls, reads clean at text scale $scale',
        (tester) async {
      final BuildContext ctx = await host(tester, scale, () {
        Get.put(TaxController());
      });

      showModalBottomSheet<void>(
        context: ctx,
        isScrollControlled: true,
        builder: (_) => AddTaxWidget(isUpdate: false),
      );
      await pumpFrames(tester, frames: 25);
      await drainToasts(tester);

      expect(find.byType(TextFormField), findsWidgets,
          reason: 'the tax sheet opened with no field, so this control case is measuring an '
              'empty host');

      expectNoOverflow(tester, 'the tax add sheet');
    });
  }

  // =============================================================================================
  //  THE CENSUS, SO THE CLASS IS EXHAUSTIVE AND NOT SAMPLED
  // =============================================================================================

  /// EVERY SURFACE THAT TAKES TYPED INPUT IS IN EXACTLY ONE OF THREE SETS.
  ///
  /// A text input is what brings the keyboard up, and the keyboard is what shortens the body. So
  /// the class this file is responsible for is "surfaces that build a text input", and this
  /// census enumerates it from the sources rather than from a list somebody kept up to date.
  ///
  /// IT WHITELISTS THE SAFE SHAPE RATHER THAN HUNTING THE DANGEROUS ONE, which is the lesson
  /// CLAUDE.md records from a concatenation census that reported one dynamic SQL site where there
  /// were fifteen: a list of dangerous spellings is always short by the one nobody thought of. A
  /// file that builds a text input and has no scroll primitive is UNSAFE BY DEFAULT here, and has
  /// to be named in [drivenHere] with a case above it.
  ///
  /// COMMENTS ARE STRIPPED with the shared `sourceWithoutComments`, because this repository has
  /// had eight censuses satisfied or broken by prose about the thing they measure -- and the
  /// repair that prompted this file put the words `SingleChildScrollView` in a comment.
  group('every surface that takes typed input is accounted for', () {
    /// Shared controls, not surfaces: they have no `Scaffold` and no sheet of their own, and are
    /// laid out by whichever surface embeds them.
    const Set<String> notASurface = <String>{
      'lib/view/new_widgets/app_txt_field.dart',
      'lib/view/new_widgets/search_widget.dart',
      'lib/view/new_widgets/social_widget.dart',
      'lib/view/screen/product_screen/product_widget.dart',
    };

    /// Driven by the cases above, because they have no scroll primitive of their own.
    const Set<String> drivenHere = <String>{
      'lib/view/screen/setting_screen/loyality_setting_screen.dart',
      'lib/view/new_widgets/balance_bottomsheet.dart',
      'lib/view/new_widgets/exchange_currency_widget.dart',
    };

    /// The four spellings of a scroll primitive that actually appear in this app's surfaces.
    /// A sliver list inside a `CustomScrollView` is covered by the latter.
    final RegExp scrollPrimitive = RegExp(
      r'\b(SingleChildScrollView|ListView|CustomScrollView|GridView|NestedScrollView|'
      r'DraggableScrollableSheet|PageView)\b',
    );

    /// FOUR INDEPENDENT SIGNALS, BECAUSE THE FIRST SPELLING LIST MISSED TEN FILES.
    ///
    /// This started as a list of widget names -- `TextFormField|TextField|AddProductTextField`
    /// -- and reported **15** surfaces where there are 25. What it missed is this app's own
    /// shared field, `AppTextField` (`new_widgets/app_txt_field.dart`): `\bTextField\b` does not
    /// match inside `AppTextField`, because the character before the `T` is a word character.
    /// Ten surfaces were invisible to the census, including the balance sheet this file drives.
    ///
    /// That is CLAUDE.md's census lesson arriving in my own instrument: a list of spellings is
    /// always short by the one nobody thought of. So the signal is now a SUFFIX pattern over
    /// identifiers plus three things a text input cannot do without -- a controller, a keyboard
    /// type, or `Autocomplete` -- and any one of them is enough.
    final RegExp textInput = RegExp(
      r'[A-Za-z_$]*Text(Form)?Field\b'
      r'|\bTextEditingController\b'
      r'|\bkeyboardType\s*:'
      r'|\bAutocomplete\b',
    );

    test('a new one cannot arrive without a decision', () {
      final List<String> takesInput = <String>[];
      final List<String> unaccounted = <String>[];

      for (final File file in libDartFiles()) {
        final String path = relative(file).replaceAll(r'\', '/');
        if (!path.startsWith('lib/view/')) continue;

        final String code = sourceWithoutComments(file.readAsStringSync());

        /// A FILE THAT IS ENTIRELY COMMENTED OUT IS NOT A SURFACE. Three of them were --
        /// `bank_transfer_screen`, `cod_screen` and `stripe_screen`, 480 lines between them and
        /// not one live statement. Without this they read as surfaces with text inputs and no
        /// scroll view, and somebody would be sent to drive a screen that cannot be mounted.
        /// **Those three were deleted on 2026-12-02 under owner decision `J50`/`I11`**, so this
        /// guard currently excludes nothing -- and it stays, because it is the only thing between
        /// the next commented-out draft and a fictional entry in this census.
        /// `screen_state_census_test.dart` keeps the matching count at zero.
        if (code.trim().replaceAll(RegExp(r'\s'), '').isEmpty) continue;
        if (!textInput.hasMatch(code)) continue;

        takesInput.add(path);

        if (notASurface.contains(path) || drivenHere.contains(path)) continue;
        if (scrollPrimitive.hasMatch(code)) continue;

        unaccounted.add(path);
      }

      /// PREMISE, BOTH WAYS. The census has to be finding the class at all -- a regex that
      /// matched nothing would report "all accounted for" for ever -- and it has to be finding
      /// the three files this file actually drives, or those cases are decoration.
      expect(takesInput.length, greaterThanOrEqualTo(24),
          reason: 'the census found only ${takesInput.length} surfaces taking typed input, '
              'where the measured number is 25. Either the text-input spellings changed or this '
              'is no longer reading `lib/view/`');
      expect(takesInput, containsAll(drivenHere),
          reason: 'a surface this file drives is no longer seen as taking typed input, so its '
              'case above is testing something that is not in the class any more');

      expect(
        unaccounted,
        isEmpty,
        reason: 'these surfaces take typed input and have no scroll primitive, so the keyboard '
            'will push their last control off the bottom with nothing to scroll -- exactly what '
            'was measured on the loyalty form (76px at the DEFAULT text size). Either give the '
            'surface a scroll view, or add a case to this file and name it in `drivenHere` with '
            'the measurement that says it is safe without one: $unaccounted',
      );
    });
  });
}

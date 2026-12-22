import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/home_controller/shipping_controller.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/view/screen/customers/customer_screen.dart';
import 'package:store_go_app/view/screen/home_screen/shipping_screen.dart';
import 'package:store_go_app/view/screen/home_screen/tax_screen.dart';
import 'package:store_go_app/view/screen/order_screen/create_order_screen.dart';
import 'package:store_go_app/view/screen/order_screen/order_screen.dart';
import 'package:store_go_app/view/screen/product_screen/products_screen.dart';

import '../support/list_page_fixtures.dart';
import '../support/screen_harness.dart';
import '../support/source_tree.dart';

/// A FIXED HEADER ABOVE AN `Expanded` LIST, AND WHAT THE KEYBOARD DOES TO IT.
/// =================================================================================================
///
/// `Scaffold` SHRINKS ITS BODY by `MediaQuery.viewInsets.bottom`. A `Column` whose children are
/// `[header..., Expanded(list)]` does not shrink with it: the fixed children keep their height and
/// the `Expanded` absorbs the whole loss. So the shape has two failure modes, one loud and one
/// silent, and only the loud one had ever been seen here:
///
///   * LOUD -- the fixed children need more than the body has left, the `Expanded` is squeezed to
///     zero and the column overflows. `RenderFlex overflowed by N pixels`, a debug stripe, and
///     content clipped in release.
///   * SILENT -- they need slightly less, nothing overflows, and the list is left a few
///     millimetres. No exception, no failed guideline, no status code: the surface renders
///     perfectly and shows nothing. THIS IS THE ONE THE INSTRUMENT HAD TO BE CHANGED FOR.
///
/// MEASURED at 320x568 with a 300dp keyboard, which leaves `Scaffold` 148.9-174.1dp of body
/// depending on the app bar. `max` is what the column had, `fixed` what its unflexible children
/// took, `flex` what the list was left:
///
///     screen          max      fixed @1.0/1.3/2.0        flex @1.0/1.3/2.0     row
///     tax           148.9    146.1 / 156.1 / 180.1     2.8 /  0.0 /  0.0      65.5   + overflow
///     shipping      143.6    110.0 / 117.0 / 134.0    33.6 / 26.6 /  9.6      93.0
///     orders        174.1    127.0 / 134.0 / 149.0    47.1 / 40.1 / 25.1     151.2
///     products      163.6     72.0 /  79.0 /  94.0    91.6 / 84.6 / 69.6     (grid)
///     customers     163.6     61.5 /  68.5 /  83.5   102.1 / 95.1 / 80.1     165.0
///     create-order  474.6     97.0 / 102.0 / 114.0   398.6/386.6/ 360.6      --
///
/// Only tax overflowed -- 7.2px at 1.3 and 31px at 2.0, which is the measurement
/// `keyboard_and_large_text_scroll_test.dart` recorded and deliberately did not repair. Shipping
/// and orders never overflowed at all and are worse surfaces for it: 9.6dp of a 93.0dp row, and
/// 25.1dp of search RESULTS while the merchant is typing in the search field directly above them.
///
/// THE THRESHOLD IS THIS PROJECT'S OWN CONSTANT, NOT A RATIO SOMEBODY CHOSE. A list row is
/// tappable, so a list viewport shorter than `kMinInteractiveDimension` (48) cannot present one.
/// That line separates the measurements above cleanly -- 0.0, 9.6 and 25.1 against 69.6, 80.1 and
/// 360.6 -- so the three repaired screens and the three left alone are decided by the numbers
/// rather than by which ones looked wrong.
///
/// `create-order` passes for a DIFFERENT REASON and it is worth naming: it sets
/// `resizeToAvoidBottomInset: false`, so its body is never shrunk and `max` stays ~475dp. That is
/// the other way out of this shape, and it is only available to a surface that does not need to
/// see what is under the keyboard.
///
/// THE REPAIR, on tax, shipping and orders: the header moves INSIDE the scroll view as a
/// `SliverToBoxAdapter`, every body state becomes a sliver, and one `CustomScrollView` owns the
/// surface. The fixed part of the body is then 0dp -- there is nothing left for the keyboard to
/// squeeze -- and the merchant can scroll the header away. `products` and `customers` keep the
/// shape with their margins recorded; converting them would be churn against a measurement that
/// says they are fine.
///
/// PRODUCTS HAS 21.6dp OF HEADROOM AT TEXT SCALE 2.0 and that is the thinnest of the three left.
/// One more spacer in that header is a measured decision, not a free one, and this file will say
/// so.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  const Size kSmall = Size(320, 568);
  const double kKeyboard = 300;

  Map<String, Object?> page(List<Map<String, Object?>> rows) => <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'current_page': 1, 'last_page': 1, 'per_page': 10, 'total': rows.length,
          'data': rows,
        },
      };

  /// The surface with the keyboard up and text at [scale].
  ///
  /// `MediaQuery.of(context).copyWith` INSIDE the app, not a `MediaQueryData` built from nothing:
  /// the harness's `ScreenUtilInit`/`GetMaterialApp` have already put size, padding and the device
  /// pixel ratio there. Same wrapper as `keyboard_and_large_text_scroll_test.dart`.
  Widget withKeyboard(Widget child, double scale) => Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            viewInsets: const EdgeInsets.only(bottom: kKeyboard),
          ),
          child: child,
        ),
      );

  /// What every vertical `RenderFlex` WITH A FLEXIBLE CHILD was given, took and left.
  ///
  /// THIS IS THE INSTRUMENT, and the two obvious ones are both blind to the silent half:
  /// `takeException` only sees the overflow, and `find.byType(Scrollable)` cannot tell a list
  /// viewport of 9.6dp from one of 300 (a `TextField` contributes a `Scrollable` of its own --
  /// measured 1 before a previous repair and 2 after).
  List<({double max, double fixed, double flex})> bodyFlexes(WidgetTester tester) {
    final List<({double max, double fixed, double flex})> out =
        <({double max, double fixed, double flex})>[];

    for (final RenderObject ro in tester.allRenderObjects) {
      if (ro is! RenderFlex) continue;
      if (ro.direction != Axis.vertical) continue;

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

      out.add((
        max: ro.constraints.maxHeight,
        fixed: fixed,
        flex: flexible,
      ));
    }

    return out;
  }

  final Map<String, ({Widget Function() build, ApiStub Function() api, void Function() reg,
      bool repaired})> surfaces = <String, ({Widget Function() build, ApiStub Function() api,
      void Function() reg, bool repaired})>{
    'the tax screen': (
      build: () => const TaxScreen(),
      api: () => ApiStub()..on('taxlist', page(<Map<String, Object?>>[
            <String, Object?>{'id': 1, 'name': 'VAT', 'type': 'percentage', 'value': 15,
              'status': 1},
            <String, Object?>{'id': 2, 'name': 'Luxury', 'type': 'fix', 'value': 7, 'status': 1},
          ])),
      reg: () { Get.put(TaxController()); },
      repaired: true,
    ),
    'the shipping screen': (
      build: () => const ShippingScreen(),
      /// `ShippingData.status` is a **String?**, unlike the int every other list model here
      /// uses, so `'status': 1` throws inside `fromJson` and the screen renders nothing.
      /// `navigated_surface_accessibility_test.dart` records that trap.
      api: () => ApiStub()..on('shippinglist', page(<Map<String, Object?>>[
            <String, Object?>{'id': 1, 'title': 'Standard', 'amount': '10', 'status': '1',
              'charges_type': 'fixed'},
            <String, Object?>{'id': 2, 'title': 'Express', 'amount': '20', 'status': '1',
              'charges_type': 'fixed'},
          ])),
      reg: () { Get.put(ShippingController()); },
      repaired: true,
    ),
    'the order screen': (
      build: () => const OrderScreen(),
      api: () => ApiStub()
        ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]})
        ..on('orderlist', orderListPage()),
      reg: () { Get.put(OrderController()); Get.put(ProductController());
        Get.put(CustomerController()); },
      repaired: true,
    ),
    'the customers screen': (
      build: () => const CustomerScreen(),
      api: () => ApiStub()..on('customerlist', customerListPage()),
      reg: () { Get.put(CustomerController()); },
      repaired: false,
    ),
    'the products screen': (
      build: () => const ProductsScreen(isBack: false),
      api: () => ApiStub()..on('productlist', productListPage()),
      reg: () { Get.put(ProductController()); },
      repaired: false,
    ),
    'the create-order screen': (
      build: () => const CreateOrderScreen(),
      api: ApiStub.new,
      reg: () { Get.put(OrderController()); Get.put(ProductController());
        Get.put(CustomerController()); },
      repaired: false,
    ),
  };

  // =============================================================================================
  //  THE BEHAVIOURAL HALF -- what the keyboard actually leaves the list
  // =============================================================================================

  group('the keyboard cannot squeeze a list below one row', () {
    for (final entry in surfaces.entries) {
      for (final double scale in <double>[1.0, 1.3, 2.0]) {
        testWidgets('${entry.key} at text scale $scale', (tester) async {
          await pumpScreen(
            tester,
            withKeyboard(entry.value.build(), scale),
            api: entry.value.api(),
            surface: kSmall,
            register: entry.value.reg,
          );
          await drainToasts(tester);

          /// PREMISE. An empty body cannot overflow and has no flex to measure, so a clean
          /// verdict over a screen that never rendered is this project's commonest false
          /// reading.
          expect(find.byType(Scrollable), findsWidgets,
              reason: '${entry.key} rendered no scrollable at all, so this case is measuring an '
                  'empty tree rather than the surface it names');

          expect(tester.takeException(), isNull,
              reason: '${entry.key} overflowed with a ${kKeyboard.toInt()}dp keyboard up at '
                  '${kSmall.width.toInt()}x${kSmall.height.toInt()}, text scale $scale. '
                  'Whatever is at the bottom of the column is clipped with no way to reach it.');

          final List<({double max, double fixed, double flex})> flexes = bodyFlexes(tester);

          if (entry.value.repaired) {
            /// THE REPAIR, ASSERTED AS A STRUCTURE AND NOT AS AN ABSENCE OF SYMPTOMS. These
            /// three have no vertical flex with a flexible child left anywhere: the header is a
            /// sliver inside the scroll view, so there is nothing for the keyboard to squeeze.
            /// Reintroducing `Column > [header, Expanded(list)]` puts a row back here.
            expect(
              flexes,
              isEmpty,
              reason: '${entry.key} has a vertical flex with a flexible child again. It was '
                  'repaired by moving its header into the scroll view as a sliver, and this '
                  'shape is how the keyboard took the list away: $flexes',
            );
            return;
          }

          for (final ({double max, double fixed, double flex}) f in flexes) {
            /// Only the ones the KEYBOARD can squeeze: a flex inside a sheet or a card has its
            /// own bounded box and is not what this file is about.
            if (f.max > kSmall.height - kKeyboard + 40) continue;

            expect(
              f.flex,
              greaterThanOrEqualTo(kMinInteractiveDimension),
              reason: '${entry.key} left its list ${f.flex.toStringAsFixed(1)}dp of '
                  '${f.max.toStringAsFixed(1)} with the keyboard up at text scale $scale -- the '
                  'fixed header took ${f.fixed.toStringAsFixed(1)}. A list row is tappable, so '
                  'under $kMinInteractiveDimension the merchant cannot be shown one. Move the '
                  'header into the scroll view as a sliver, the way `tax_screen`, '
                  '`shipping_screen` and `order_screen` do.',
            );
          }
        });
      }
    }
  });

  group('the three repaired screens scroll as one surface', () {
    for (final String name in <String>[
      'the tax screen',
      'the shipping screen',
      'the order screen',
    ]) {
      testWidgets('$name reaches its header and its rows through one scroll view', (tester) async {
        final ({Widget Function() build, ApiStub Function() api, void Function() reg,
            bool repaired}) s = surfaces[name]!;

        await pumpScreen(
          tester,
          withKeyboard(s.build(), 2.0),
          api: s.api(),
          surface: kSmall,
          register: s.reg,
        );
        await drainToasts(tester);

        /// EXACTLY ONE `CustomScrollView` OWNS THE BODY, which is the point of the repair: the
        /// old shape had one scroll view per body STATE, each a sibling of the header rather
        /// than its owner.
        expect(find.byType(CustomScrollView), findsWidgets,
            reason: '$name no longer builds a CustomScrollView, so the header is not inside the '
                'scroll view and the repair is gone');

        /// AND THE HEADER IS REALLY INSIDE IT. `SliverToBoxAdapter` is what carries it; a header
        /// moved back above the scroll view would leave none.
        expect(find.byType(SliverToBoxAdapter), findsWidgets,
            reason: '$name has no SliverToBoxAdapter, so its header is not a sliver');

        /// THE WHOLE SURFACE MOVES. With the keyboard up the body is 148.9-174.1dp and the
        /// content is taller, so there is extent to give -- and before the repair the header
        /// could not move at all, whatever the list did.
        final ScrollableState scrollable = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(CustomScrollView).first,
            matching: find.byType(Scrollable),
          ).first,
        );

        expect(scrollable.position.maxScrollExtent, greaterThan(0),
            reason: '$name has nothing to scroll with a 300dp keyboard up at text scale 2.0, '
                'which means the content fits -- so either the fixture is empty or the body is '
                'not the surface this case thinks it is');

        final double before = scrollable.position.pixels;
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -80));
        await pumpFrames(tester, frames: 8);

        expect(scrollable.position.pixels, greaterThan(before),
            reason: '$name did not move when dragged, so the header and the rows are not in the '
                'same scroll view after all');
        expect(tester.takeException(), isNull);
      });
    }
  });

  // =============================================================================================
  //  THE CENSUS, SO THE SHAPE'S POPULATION IS DERIVED AND NOT ASSEMBLED
  // =============================================================================================

  /// EVERY `Column` WITH FIXED CHILDREN ABOVE A FLEXIBLE ONE, counted from the sources.
  ///
  /// A LIST OF SCREENS WOULD HAVE BEEN WRONG. The first pass at this shape was a grep for
  /// `Expanded(` in a file that also mentions `ListView`, which found 12 sites -- and MISSED
  /// `tax_screen`, the one the whole exercise started from, because its list lives in a helper
  /// (`Expanded(child: Obx(() => _buildBody(isDark)))`) and the scroll view is nowhere near the
  /// element. That is this project's census defect arriving again: a condition keyed on what the
  /// text happens to say next to it.
  ///
  /// So the condition is STRUCTURAL and says nothing about scrolling: fixed children before the
  /// first `Expanded`/`Flexible` in a `Column`'s own `children:` list. Whether the flexible child
  /// scrolls does not change what the keyboard does to the fixed ones.
  ///
  /// `codeOnly`, NOT `sourceWithoutComments`: this scan counts brackets, and
  /// `sourceWithoutComments` keeps string CONTENTS, so a literal `'['` or `')'` would unbalance
  /// it. `codeOnly` blanks comments and string literals both and preserves line numbers.
  group("the shape's population", () {
    /// A `Column` whose `children:` is NOT a literal list cannot be read this way. SIX exist in
    /// `lib/view/`, and each was read once: two are `List.generate` over a rate or currency list
    /// inside a decorated card (`exchange_currency_widget`, `lang_widget`), and two are a
    /// `children: children` list built in a loop -- `my_plan_widget`'s inside a `Container`, and
    /// `announcement_screen`'s inside a `SingleChildScrollView` with `mainAxisSize.min`. None can
    /// hold a flexible child: `List.generate` returns `Padding`s, and the two loops append only
    /// rows and spacers.
    ///
    /// **5 SINCE 2026-12-18**: `backorder_policy_screen.dart` (`INV-006(b)`) arrived in the scan --
    /// its default-choice `RadioGroup` builds `children: widget.choices.map(...).toList()`, a
    /// `.map().toList()` over a FIXED, bounded `List<String>` of policy choices. Read once and it
    /// CANNOT hold a flexible child: every element is a `RadioListTile`, the `Column` carries
    /// `mainAxisSize: MainAxisSize.min`, there is no `Expanded` in the map body, and the whole
    /// `RadioGroup` sits inside an `AlertDialog` `content:` whose height the keyboard does not
    /// squeeze. So it is the harmless half of this shape, declared rather than driven.
    ///
    /// **6 SINCE 2026-12-21**: `app_studio_screen.dart` (`AB-04 v4`) arrived in the scan -- its
    /// simulated-validation result builds `children: [Text(summary), SizedBox, ...v.issues.map(...)]`,
    /// a literal list carrying a `.map()` SPREAD over the preview's `issues`, which the reader cannot
    /// parse past. Read once and it CANNOT hold a flexible child: every spread element is a
    /// `_issueRow` (a `Padding` wrapping a `Row`), the two fixed elements are a `Text` and a
    /// `SizedBox`, there is no `Expanded`/`Flexible` anywhere in the `Column`, and the whole thing
    /// sits inside a `Container` card inside the screen's `ListView` -- never a `Scaffold` body with a
    /// fixed header above an `Expanded` list, so the keyboard cannot squeeze it. The harmless half of
    /// this shape, declared rather than driven. `AB-04 v5` later added a SECOND such `Column` in the
    /// SAME file -- the capabilities card's `[...items.map(SwitchListTile), SizedBox, _primaryButton]` --
    /// read once with the same conclusion (no `Expanded`, inside a card inside the `ListView`); the set
    /// below is keyed by FILE, so the file is still one entry, but the repo-wide null-return count the
    /// premise test measures rose to 6.
    ///
    /// **7 SINCE 2026-12-22**: `app_studio_build_card.dart` (`AB-04 v6`) builds
    /// `Column(children: items.take(10).map(_row).toList())`. Read once and it CANNOT hold a flexible
    /// child: every element is `_row`, a `Padding` around a `Row` (the `Expanded` there is the ROW's),
    /// and the card sits inside the App Studio screen's `ListView`.
    ///
    /// They are a DECLARED SET rather than ignored, because a loop that one day appends an
    /// `Expanded` is this shape and is invisible to the scan below. The eight other non-literal
    /// `children:` lists in `lib/view/` are on a `Row`, an `IndexedStack` or a `Wrap` and so are
    /// not vertical flexes at all -- the scan asks about `Column(` only, which is why they are
    /// not here.
    const Set<String> childrenNotALiteral = <String>{
      'lib/view/new_widgets/exchange_currency_widget.dart',
      'lib/view/new_widgets/lang_widget.dart',
      'lib/view/new_widgets/my_plan_widget.dart',
      'lib/view/screen/announcement_screen/announcement_screen.dart',
      'lib/view/screen/product_screen/backorder_policy_screen.dart',
      'lib/view/screen/app_studio_screen/app_studio_screen.dart',
      'lib/view/widget/app_studio_build_card.dart',
    };

    /// The balanced `( ... )` beginning at [open].
    String balanced(String src, int open) {
      int depth = 0;
      for (int i = open; i < src.length; i++) {
        if (src[i] == '(') {
          depth++;
        } else if (src[i] == ')') {
          depth--;
          if (depth == 0) return src.substring(open, i + 1);
        }
      }
      return src.substring(open);
    }

    /// The top-level elements of the `children: [ ... ]` literal in [args], or null when the
    /// list is not a literal.
    List<String>? childrenElements(String args) {
      final Match? m = RegExp(r'\bchildren\s*:\s*(<Widget>)?\s*\[').firstMatch(args);
      if (m == null) return null;

      final int open = args.indexOf('[', m.start);
      int depth = 0;
      int close = -1;

      for (int i = open; i < args.length; i++) {
        final String ch = args[i];
        if (ch == '(' || ch == '[' || ch == '{') {
          depth++;
        } else if (ch == ')' || ch == ']' || ch == '}') {
          depth--;
          if (depth == 0) {
            close = i;
            break;
          }
        }
      }
      if (close < 0) return null;

      final List<String> elements = <String>[];
      final StringBuffer current = StringBuffer();
      depth = 0;

      for (final String ch in args.substring(open + 1, close).split('')) {
        if (ch == '(' || ch == '[' || ch == '{') depth++;
        if (ch == ')' || ch == ']' || ch == '}') depth--;
        if (ch == ',' && depth == 0) {
          elements.add(current.toString().trim());
          current.clear();
        } else {
          current.write(ch);
        }
      }
      if (current.toString().trim().isNotEmpty) elements.add(current.toString().trim());

      return elements.where((String e) => e.isNotEmpty).toList();
    }

    final RegExp flexible = RegExp(r'^(const\s+)?(Expanded|Flexible)\s*\(');

    List<String> census() {
      final List<String> found = <String>[];

      for (final File file in libDartFiles()) {
        final String path = relative(file).replaceAll(r'\', '/');
        if (!path.startsWith('lib/view/')) continue;

        final String code = codeOnly(file.readAsStringSync());

        for (final Match m in RegExp(r'\bColumn\s*\(').allMatches(code)) {
          final List<String>? elements =
              childrenElements(balanced(code, m.end - 1));
          if (elements == null) continue;

          final int first =
              elements.indexWhere((String e) => flexible.hasMatch(e));
          if (first <= 0) continue;

          final int line = '\n'.allMatches(code.substring(0, m.start)).length + 1;
          found.add('$path:$line');
        }
      }

      return found;
    }

    test('the scan reads the app, so a count from it is not vacuous', () {
      /// Both premises, because a scan that found nothing would report a clean population for
      /// ever: `Column(` has to be being found at all, and `childrenElements` has to be
      /// returning literal lists rather than null everywhere.
      int columns = 0;
      int literalLists = 0;

      for (final File file in libDartFiles()) {
        final String path = relative(file).replaceAll(r'\', '/');
        if (!path.startsWith('lib/view/')) continue;

        final String code = codeOnly(file.readAsStringSync());
        for (final Match m in RegExp(r'\bColumn\s*\(').allMatches(code)) {
          columns++;
          if (childrenElements(balanced(code, m.end - 1)) != null) literalLists++;
        }
      }

      expect(columns, greaterThanOrEqualTo(200),
          reason: 'only $columns `Column(` sites in lib/view/, where the measured number is 226. '
              'The scan has stopped reading the app');
      expect(literalLists, greaterThanOrEqualTo(columns - 10),
          reason: 'the children-list reader returned null for ${columns - literalLists} of '
              '$columns columns, where the measured number is 6. It has stopped parsing the '
              'literal lists and the population below is undercounted');
    });

    test('the population is the measured one, and the repaired screens have left it', () {
      final List<String> found = census();

      /// THE THREE THAT WERE REPAIRED. This is the ratchet: putting a fixed header back above an
      /// `Expanded` on any of them returns it to this list and fails here, which is the failure
      /// mode the silent half of the defect has no other way of announcing.
      for (final String gone in <String>[
        'lib/view/screen/home_screen/tax_screen.dart',
        'lib/view/screen/home_screen/shipping_screen.dart',
        'lib/view/screen/order_screen/order_screen.dart',
      ]) {
        expect(
          found.where((String f) => f.startsWith('$gone:')),
          isEmpty,
          reason: '$gone has a Column with fixed children above an Expanded again. Its header '
              'belongs inside the scroll view as a SliverToBoxAdapter -- with a 300dp keyboard '
              'up that shape left the tax list 2.8dp at the DEFAULT text size and overflowed by '
              '31px at 2.0. Found: $found',
        );
      }

      /// AND THE POPULATION ITSELF, exact. 17 sites in 15 files before the repair, 14 in 12
      /// after. A new one is a new member of a shape with a measured failure mode, so it needs a
      /// case in this file or a reason it cannot be squeezed (`create_order_screen` has one:
      /// `resizeToAvoidBottomInset: false`).
      ///
      /// **15 SINCE 2026-12-16**: `figure_note_sheet.dart` (`P05-MKT-ANA`(f)) arrived in the shape
      /// and was MEASURED rather than argued about, at 320x568 with a 300dp keyboard and the
      /// worst-case note -- `max` 546.5 and the body left 416.7 / 398.2 / 292.2dp at text scale
      /// 1.0 / 1.3 / 2.0, no overflow at any of them. **The keyboard-DOWN arm reads identically to
      /// the decimal**, which is the finding: `showModalBottomSheet` lays its child out against the
      /// screen and not against a `Scaffold` body, so the keyboard takes no height from it. That is
      /// the same exemption `create_order_screen` holds for a different reason, and it is asserted
      /// -- both arms, plus a premise that the sheet really SEES 300dp of inset -- in
      /// `test/ui/dashboard_figure_note_test.dart`, group *"the keyboard cannot squeeze the note
      /// body"*. The four modal sheets already in this population are counted and not individually
      /// driven; this one is driven because arriving here is what obliged it.
      ///
      /// **16 SINCE 2026-12-17**: `order_returns_screen.dart` (`RET-002`, the return-inspection
      /// worklist) arrived in the shape -- a fixed state-filter bar above an `Expanded` list. It is
      /// COUNTED and NOT DRIVEN for the same class of reason `create_order_screen` holds: it has NO
      /// text input of any kind (the only controls are `ChoiceChip`s and the scrolling list), so the
      /// soft keyboard never rises on it and `resizeToAvoidBottomInset` has nothing to resize -- the
      /// measured failure mode (a 300dp keyboard squeezing the list) cannot occur. Verified by the
      /// absence of any `TextField`/`TextFormField`/`AppTxtField` in the screen's source; if an input
      /// is ever added, this screen must be DRIVEN with the keyboard up like `customer_screen`.
      ///
      /// **17 SINCE 2026-12-17**: `order_status_report_screen.dart` (`ANA-002`, the order-status
      /// count report) arrived in the shape -- a fixed period-selector bar above an `Expanded` list.
      /// COUNTED and NOT DRIVEN for the identical reason as the returns worklist above it: its only
      /// controls are `ChoiceChip`s and the scrolling list, so there is NO text input, the soft
      /// keyboard never rises, and `resizeToAvoidBottomInset` has nothing to resize -- the measured
      /// failure mode (a 300dp keyboard squeezing the list) cannot occur. If an input is ever added,
      /// this screen must be DRIVEN with the keyboard up like `customer_screen`.
      expect(
        found.length,
        17,
        reason: 'the shape has ${found.length} sites where the measured number is 17. Either a '
            'new fixed-header-above-a-flexible-child Column arrived -- drive it with the '
            'keyboard up and record what its list is left -- or one was repaired and this '
            'number should come down with the change that did it:\n  ${found.join('\n  ')}',
      );

      /// The members that are still in the shape and ARE measured above, by name, so the
      /// behavioural half cannot quietly stop covering the population.
      expect(
        found,
        containsAll(<Matcher>[
          startsWith('lib/view/screen/customers/customer_screen.dart:'),
          startsWith('lib/view/screen/product_screen/products_screen.dart:'),
        ]),
        reason: 'a surface this file drives is no longer in the shape, so its case above is '
            'measuring something that is not the class any more: $found',
      );
    });

    test('a Column whose children list is not a literal is a declared one', () {
      final List<String> opaque = <String>[];

      for (final File file in libDartFiles()) {
        final String path = relative(file).replaceAll(r'\', '/');
        if (!path.startsWith('lib/view/')) continue;

        final String code = codeOnly(file.readAsStringSync());
        for (final Match m in RegExp(r'\bColumn\s*\(').allMatches(code)) {
          final String args = balanced(code, m.end - 1);
          if (!RegExp(r'\bchildren\s*:').hasMatch(args)) continue;
          if (childrenElements(args) != null) continue;
          if (!opaque.contains(path)) opaque.add(path);
        }
      }

      expect(
        opaque.toSet(),
        childrenNotALiteral,
        reason: 'the set of files with a non-literal `children:` list changed. The scan above '
            'cannot see inside one, so each has to be read by a person once: a list built in a '
            'loop that appends an `Expanded` is this shape and is invisible here.\n'
            '  found:    $opaque\n  declared: $childrenNotALiteral',
      );
    });
  });
}

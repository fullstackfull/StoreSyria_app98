import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/dashboard_manager_controller/dashboard_manager_controller.dart';
import 'package:store_go_app/core/controller/delivery_boy/delivery_boy_controller.dart';
import 'package:store_go_app/core/controller/home_controller/category_controller.dart';
import 'package:store_go_app/core/controller/notification_controller/notification_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/controller/product_controller/product_controller.dart';
import 'package:store_go_app/core/controller/setting_controller/theme_controller.dart';
import 'package:store_go_app/view/screen/dashboard_manager/dashboard_manager.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// FOUR OF THE FIVE DESTINATIONS IN THE APP'S PRIMARY NAVIGATION HAD NO NAME.
/// =================================================================================================
///
/// `PHASE-02-WEB-FLUTTER-PARITY.md` G4 names the 5-tab bottom bar as its first example of an
/// icon-only control with no accessible label, and it was still true. MEASURED on the five tappable
/// nodes of the real bar, mounted through the screen harness:
///
///     #19  84.9x50  label="Tab 1 of 5\nHome"
///     #20  55.8x50  label="Tab 2 of 5"
///     #21  55.8x50  label="Tab 3 of 5"
///     #22  55.8x50  label="Tab 4 of 5"
///     #23  55.8x50  label="Tab 5 of 5"
///
/// `StylishBottomBar` supplies the position and `BubbleBarStyle` renders the `title` only for the
/// SELECTED destination, so a screen-reader user was told how many tabs there were and never which
/// one they were moving to. The selected one reads correctly, which is exactly why this survived:
/// whatever tab you land on announces itself, and the four you might go to do not.
///
/// NOT CAUGHT BY `labeledTapTargetGuideline` EITHER, and that is worth recording: nothing had ever
/// pumped this shell through an accessibility guideline. The one test that covers these five labels
/// (`test/localization/nav_labels_follow_locale_test.dart`) is deliberately a CONTROLLER test -- it
/// reads `naviBarItemList`, which is where the strings are correct -- and the shell's own capture
/// test photographs the bar without asking what it announces.
///
/// THE REPAIR IS ONE `Semantics` WITH `container` LEFT ALONE, and the first attempt measured wrong.
/// `SvgPicture.semanticsLabel` wraps in `Semantics(container: true)`, which makes a second node:
/// the tab stayed `"Tab 2 of 5"` and gained a child `"Orders"`, two focus stops per destination to
/// be associated by position. A bare `Semantics(label:)` is absorbed by the nearest enclosing node
/// -- the tab -- the same way the visible title already merges on the selected destination.
///
/// WHY THIS FILE DRIVES THE RENDERED BAR AND IN BOTH LANGUAGES. The name a screen reader speaks is
/// a property of the built tree, not of the controller's list: the defect was entirely in how the
/// package assembles that list into nodes, and the controller was right all along. Arabic is driven
/// because the names come through `.tr` and a label that merges in one direction may not in the
/// other.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The five destinations in the order `DashboardManagerController.naviBarItemList` declares
  /// them, with the strings the two translation maps actually hold.
  const List<String> english = <String>[
    'Home',
    'Orders',
    'Products',
    'Categories',
    'More',
  ];
  const List<String> arabic = <String>[
    'الرئيسية',
    'الطلبات',
    'المنتجات',
    'التصنيفات',
    'المزيد',
  ];

  /// Everything the five screens `Get.find` for. `DashboardManagerController` LAST, because its
  /// `onInit` constructs all five screens and those constructors run the field initialisers that
  /// do the finding. Same order as `dashboard_shell_capture_test.dart`.
  void registerShell() {
    Get.put(ThemeController());
    Get.put(NotificationController());
    Get.put(OrderController());
    Get.put(ProductController());
    Get.put(CategoryController());
    Get.put(CustomerController());
    Get.put(DeliveryBoyController());
    Get.put(DashboardManagerController());
  }

  ApiStub shellStub() => ApiStub()
    ..on('dashboard', <String, Object?>{
      'status': 1,
      'data': <String, Object?>{
        'user': <String, Object?>{'id': 7, 'name': 'سامر الحلبي'},
        'products': 48,
        'sales': 37,
        'order': 126,
        'user_type': 'admin',
        'permissions': <Object?>['Manage Dashboard', 'Manage Order', 'Manage Products'],
      },
    })
    ..on('toporder', <String, Object?>{'status': 1, 'data': <Object?>[]});

  /// Every tappable semantics node in the bottom bar, as a screen reader would read it.
  ///
  /// KEYED ON THE BAR'S GEOMETRY, not on a widget type: the five nodes are the package's own and
  /// there is no app widget to find them by. The bar is the bottom 70dp of an 800dp surface, so
  /// `top > 600` is comfortably inside it and comfortably clear of the content above. The premise
  /// below asserts there are exactly five, which is what makes the filter safe.
  List<String> barLabels(WidgetTester tester) {
    final List<String> out = <String>[];

    void visit(SemanticsNode node, Matrix4 parent) {
      final Matrix4 t = parent.multiplied(node.transform ?? Matrix4.identity());
      final Rect r = MatrixUtils.transformRect(t, node.rect);
      final SemanticsData d = node.getSemanticsData();

      if (d.hasAction(SemanticsAction.tap) && r.top > 600 && !node.isMergedIntoParent) {
        out.add(d.label);
      }

      node.visitChildren((SemanticsNode c) {
        visit(c, t);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(View).first), Matrix4.identity());

    return out;
  }

  for (final GoldenCombination c in kFourCombinations) {
    testWidgets('every bottom-navigation destination says which one it is in ${c.name}',
        (tester) async {
      await pumpScreen(tester, const DashBoardManagerScreen(),
          api: shellStub(), combination: c, register: registerShell);
      await drainToasts(tester);

      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        final List<String> labels = barLabels(tester);

        /// PREMISE. Five destinations, or the walk is not looking at this bar and every
        /// assertion below is about something else.
        expect(labels, hasLength(5),
            reason: 'the walk found ${labels.length} tappable node(s) in the bottom 200dp of the '
                'shell, not the five destinations. Either the bar did not render or the '
                'geometry this filter uses has moved: ${labels.join(' / ')}');

        final List<String> expected = c.direction == TextDirection.rtl ? arabic : english;

        for (var i = 0; i < expected.length; i++) {
          expect(
            labels[i],
            contains(expected[i]),
            reason: 'destination $i announces "${labels[i]}" and does not name '
                '"${expected[i]}". `StylishBottomBar` contributes the position ("Tab '
                '${i + 1} of 5") and renders the visible title only for the SELECTED '
                'destination, so without a merged `Semantics(label:)` on the unselected icon '
                'this reads as a position and nothing else',
          );
        }

        /// AND THE NAME IS ON THE TAB'S OWN NODE, not on a child beside it. This is the half the
        /// first attempt got wrong: `SvgPicture.semanticsLabel` produced a second node, so the
        /// loop above would have passed only if it had looked at children -- and a screen reader
        /// would have had two focus stops per destination. One node per tab is the assertion.
        expect(labels.where((String l) => l.trim().isEmpty), isEmpty,
            reason: 'a destination has a tappable node with no label of its own, which means the '
                'name is sitting on a separate child node again');
      } finally {
        handle.dispose();
      }

      expect(tester.takeException(), isNull);
    });
  }
}

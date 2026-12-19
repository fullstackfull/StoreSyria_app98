import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';

simpleAppBar({
  bool isBack = false,
  bool isBold = false,
  required String title,
  required String? label,
  required VoidCallback onNewLabelTap,
  // Optional trailing actions, rendered after the label pill. Default null, so every existing
  // caller renders exactly as before — this is purely additive (RET-002 adds the returns-worklist
  // entry through it).
  List<Widget>? actions,
}) {

  return PreferredSize(
    // Scaffold CAPS this slot rather than taking it as a hint: it wraps the
    // appBar in ConstrainedBox(maxHeight: preferredSize.height + topPadding)
    // (material/scaffold.dart). A declared 70 with `top: Get.height * 0.05`
    // spending 40 of it leaves the back control 30dp and clamps its 48dp
    // minimum DOWN -- silently, with no overflow error. So this is derived from
    // the SAME expression as the padding below: a literal 88 would be correct
    // at exactly one device height.
    preferredSize: Size.fromHeight(Get.height * 0.05 + kMinInteractiveDimension),
    /* P2.5 -- THE THEME IS READ FROM THIS WIDGET'S OWN CONTEXT, NOT FROM `Get.context`.
       =============================================================================================

       It used to open with

           final isDark = Theme.of(Get.context!).brightness == Brightness.dark;

       at the top of the FUNCTION, and both halves of that were wrong.

       `Get.context` is the root navigator's context, not this app bar's. Reading an
       InheritedWidget through a foreign context registers NO DEPENDENCY, so when the theme
       changes nothing marks this subtree dirty -- and when it is rebuilt for some other reason it
       reads a Theme resolved somewhere else in the tree, which during a rebuild pass can still be
       the OLD one. `simpleAppBar` is also a plain function rather than a widget, so its body runs
       while its caller builds and there is no element of its own to depend on anything.

       MEASURED, after driving the real toggle through `ThemeController.changeTheme`: switching
       dark -> light left the title at `AppColor.cWhite` ON A WHITE BAR. The back control beside
       it rendered normally, because its colour is not conditioned on `isDark` at all -- so the
       screen looked fine and the title was simply gone. Found in a capture of the theme-switch
       reveal: 7,770 pixels of pure #FFFFFF where the title should be, in both light-destination
       combinations. 28 screens use this app bar.

       A `Builder` gives the subtree an element of its own, so `Theme.of(context)` here both reads
       the right value and subscribes: a theme change now rebuilds the app bar by itself.

       Guarded by `test/a11y/appbar_title_follows_theme_test.dart`, which drives the real toggle
       in both directions and measures the title's CONTRAST against the bar rather than merely
       asserting the colour changed. */
    child: Builder(builder: (context) {
      final isDark = Theme.of(context).brightness == Brightness.dark;

      final borderColor = isDark ? DarkThemeColor.cBorder : AppColor.cBorder;

      final textColor = isDark ? AppColor.cWhite : AppColor.themeNavyBlueColor;

      final accent = AppColor.themeNavyBlueColor;

      return Padding(
      padding: EdgeInsets.only(
        top: Get.height * 0.05,
        left: 15.w,
        right: 15.w,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Title section
          Expanded(
            child: Row(
              children: [
                if (isBack)
                  // The painted box stays 30x40; the HIT AREA grows to 48.
                  // Enlarging what a merchant sees would overturn a visual
                  // decision on 23 screens; enlarging the target fixes the
                  // accessibility defect and changes nothing but the press
                  // ripple. `tooltip:` is the sighted hint and what iOS folds
                  // into accessibilityLabel; `semanticLabel:` on the Icon is
                  // what gives ANDROID a name at all, because the engine's
                  // AccessibilityBridge composes its content description from
                  // value+label+hint and never reads a tooltip. Both, or
                  // TalkBack says "button" and nothing else.
                  IconButton(
                    tooltip: 'back'.tr,
                    onPressed: () {
                      Get.back();
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: kMinInteractiveDimension,
                      minHeight: kMinInteractiveDimension,
                    ),
                    icon: Container(
                      height: 30.h,
                      width: 40.w,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: borderColor,
                        ),
                        borderRadius:
                        BorderRadius.circular(15.r),
                      ),
                      child: Icon(
                        Icons.arrow_back,
                        semanticLabel: 'back'.tr,
                        color: AppColor.themeNavyBlueColor,
                      ),
                    ),
                  ),

                if (isBack)
                  horizontalSpace(10),

                // THE SCREEN'S NAME IS A HEADING, AND THAT IS WHAT MAKES IT REACHABLE.
                // TalkBack's and VoiceOver's "next heading" gesture is how a screen-reader
                // user skips the chrome and finds out where they are; with no heading on the
                // surface the only way to that sentence is to swipe through every node before
                // it. `header: true` paints nothing and changes no layout -- it sets one flag
                // on the node the `Text` already produces. 28 screens use this bar, so this
                // single site gives all of them a landmark.
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: isBold
                        ? pBold18.copyWith(
                      color: textColor,
                      fontSize: 20.sp,
                    )
                        : pMedium18.copyWith(
                      color: textColor,
                    ),
                  ),
                  ),
                ),
              ],
            ),
          ),

          // New label button
          if (label != null) ...[
            SizedBox(width: 8.w),

            /// P2.5-A11Y -- THE PRIMARY ACTION OF EVERY SCREEN THAT USES THIS BAR, measured at
            /// **35.6dp tall** against a mounted screen by `androidTapTargetGuideline`: below
            /// Material's 48 and below Apple HIG's 44. It is the "New Product", "New Order",
            /// "Add Customer" and "Add Coupon" control, so the defect was on four merchant
            /// screens at once and on every other screen this bar serves.
            ///
            /// IT WAS NEVER UNLABELLED -- the pill carries its own text, so it passed
            /// `labeledTapTargetGuideline` all along. Only the target was short, which is exactly
            /// the defect no widget test can see: `tester.tap` hits a 35.6dp target perfectly,
            /// and a thumb does not.
            ///
            /// THE PILL KEEPS ITS SIZE AND GAINS ITS TAP TARGET -- `SmallCommonIconButton`'s
            /// decision, its reasoning and its mechanism, reused rather than re-argued:
            /// `HitTestBehavior.opaque` makes the transparent margin tappable, and without it the
            /// gesture fires only over the painted child while looking identical on screen.
            ///
            /// THE BAR HAS ROOM BY CONSTRUCTION: `preferredSize` above is already
            /// `Get.height * 0.05 + kMinInteractiveDimension`, so a 48dp action is the height
            /// this bar was measured for.
            ///
            /// FLEXIBLE ON WIDTH, THOUGH, IS NOT BY CONSTRUCTION, and the order screen is where
            /// that bit. It is the first caller to carry BOTH a label pill AND `actions` -- three
            /// 48dp icons (`ORD-009`, `RET-002`, `ANA-002`) -- and at text scale 2.0 on a 320dp
            /// surface the pill plus those icons were 3.4dp wider than the row, so a merchant who
            /// enlarges their text saw an overflow stripe across their own primary action. The
            /// pill is `Flexible` so it yields width as a LAST resort (the title `Expanded` above
            /// still ellipsizes first), and its own label ellipsizes inside the shrunk pill
            /// rather than overflowing it. At every ordinary width and scale the loose fit leaves
            /// the pill at its natural size, so no other screen changes. Measured against
            /// `fixed_header_above_list_shape_test`'s order-screen cases at 320x568, scale 2.0.
            Flexible(
              child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onNewLabelTap,
              child: SizedBox(
                height: kMinInteractiveDimension,
                child: Center(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 8.w,
                  vertical: 7.h,
                ),
                decoration: BoxDecoration(
                  borderRadius:
                  BorderRadius.circular(30.r),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.4),
                    width: 1.3,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add,
                      size: 18.sp,
                      color: accent,
                    ),
                    SizedBox(width: 4.w),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
                ),
              ),
            ),
            ),
          ],
          if (actions != null) ...actions,
        ],
      ),
    );
    }),
  );
}

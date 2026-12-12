import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

enum StatusBadgeType {
  order,
  payment,
}

class StatusBadgeConfig {
  final Color backgroundColor;
  final Color textColor;
  final Color borderColor;
  final IconData icon;

  const StatusBadgeConfig({
    required this.backgroundColor,
    required this.textColor,
    required this.borderColor,
    required this.icon,
  });
}

class StatusBadgeHelper {
  // =========================================================
  // ORDER STATUS CONFIG
  // =========================================================

  /// CONTRAST-CHECKED, every pair, by `test/widgets/order_status_label_test.dart`.
  ///
  /// These are hardcoded colour pairs rather than theme tokens, so nothing
  /// else was ever going to check them -- and MEASURED, three of the original
  /// seven were below WCAG AA for small text:
  ///
  ///     status 0  Pending     #EF6C00 on #FFF3E0  2.81:1
  ///     status 5  Picked Up   #00838F on #E0F7FA  4.06:1
  ///     status 6  Shipped     #F9A825 on #FFF8E1  1.85:1
  ///
  /// Status 6 at 1.85:1 was effectively unreadable: a pale amber word on a
  /// pale amber chip. THE HUE IS KEPT AND ONLY THE TEXT DARKENS -- the tinted
  /// backgrounds are what make a status column scannable and they are
  /// unchanged, so the badges look like themselves, just legible. The new
  /// values are the darkest step that clears 4.5:1 with margin (5.75, 6.60 and
  /// 5.86 respectively) rather than the first one that scrapes past it.
  /// P2.5-WAVE-5. `isDark` is OPTIONAL and defaults to the light set, so every existing
  /// call site compiles unchanged -- the directive requires the shipped app's contracts
  /// stay intact, and a required parameter here would have broken six of them.
  /// GAP-269 -- THE LIGHT BORDERS, AND THE ASYMMETRY WAS IN THE TESTS.
  ///
  /// Wave 2 measured these ten at **1.29-1.65:1** against the white list row while the dark set
  /// sits at 3.00-3.16:1. The reason the gap survived is three tests in
  /// `order_status_label_test.dart`: the dark set has `every dark badge border reaches 3:1` and
  /// `every dark badge fill is visible`, and the light set had only a TEXT assertion. Nothing ever
  /// looked at the light boundary, so what read as a palette decision was a missing test. Both
  /// light assertions now exist, and they failed on all ten before this change.
  ///
  /// SC 1.4.11 APPLIES BECAUSE THE CHIP IS A CONTROL: `order_detail_screen.dart:535` and `:1172`
  /// give the detail-shape badge an `onTap` and a chevron that opens the status sheet.
  ///
  /// NO HUE IS INTRODUCED. Each border is that badge's OWN text colour blended **75% over its own
  /// fill** -- the outline is the colour the label already is, only lighter. The fraction is
  /// measured, not chosen: 0.687 is the smallest that clears 3:1 on the worst chip (status 1), and
  /// 0.70 would leave it at 3.06:1, the kind of zero-margin pass this project has been bitten by.
  /// 0.75 puts the set at 3.33-5.71:1.
  ///
  ///     status  before            after
  ///       0     #FFCC80 1.48:1    #BC6C38 3.93:1
  ///       1     #C8E6C9 1.34:1    #5C9B60 3.33:1   <- the worst, and the one that sets 0.75
  ///       2     #FFCDD2 1.41:1    #D4595A 3.91:1
  ///       3     #E1BEE7 1.65:1    #9950B7 5.02:1
  ///       4     #BBDEFB 1.40:1    #4888CF 3.69:1
  ///       5     #B2EBF2 1.31:1    #38868A 4.25:1
  ///       6     #FFE082 1.29:1    #AB7C38 3.70:1
  ///       7     #C5CAE9 1.62:1    #5862AC 5.59:1
  ///       8     #D7CCC8 1.57:1    #76625D 5.71:1
  ///    default  #E0E0E0 1.32:1    #868686 3.64:1
  ///
  /// THE FILLS ARE UNTOUCHED, deliberately. `every dark badge fill is visible as a surface` has no
  /// light twin and must not get one: in light these are near-white tints by design -- status 6 is
  /// 1.06:1 on the white row -- and darkening them repaints every order list for something 1.4.11
  /// does not ask of a fill when the border carries the boundary. A test now records that too, and
  /// fails if a later change darkens them.
  static StatusBadgeConfig getOrderConfig(int status, {bool isDark = false}) {
    if (isDark) {
      return _darkOrderConfig(status);
    }

    switch (status) {
      case 0:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFFFF3E0),
          textColor: Color(0xFFA63F00),   // was #EF6C00 -- 2.81:1
          borderColor: Color(0xFFBC6C38),
          icon: Icons.access_time_rounded,
        );

      case 1:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFE8F5E9),
          textColor: Color(0xFF2E7D32),
          borderColor: Color(0xFF5C9B60),
          icon: Icons.check_circle_outline,
        );

      case 2:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFFFEBEE),
          textColor: Color(0xFFC62828),
          borderColor: Color(0xFFD4595A),
          icon: Icons.cancel_outlined,
        );

      case 3:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFF3E5F5),
          textColor: Color(0xFF7B1FA2),
          borderColor: Color(0xFF9950B7),
          icon: Icons.undo,
        );

      case 4:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFE3F2FD),
          textColor: Color(0xFF1565C0),
          borderColor: Color(0xFF4888CF),
          icon: Icons.verified_outlined,
        );

      case 5:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFE0F7FA),
          textColor: Color(0xFF006064),   // was #00838F -- 4.06:1
          borderColor: Color(0xFF38868A),
          icon: Icons.inventory_2_outlined,
        );

      case 6:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFFFF8E1),
          textColor: Color(0xFF8F5200),   // was #F9A825 -- 1.85:1, unreadable
          borderColor: Color(0xFFAB7C38),
          icon: Icons.local_shipping_outlined,
        );

      /*
       * 7 AND 8 ARE NOT FULFILMENT STATES, and their colours say so.
       *
       * 7 is Partially Paid -- a PAYMENT state -- and 8 is Pre Order, an order
       * TYPE. Both live in the same integer column as the seven above (host
       * ledger F0). They were falling through to the grey default, which is
       * also what a corrupt value gets, so a real Pre Order looked like an
       * error. Indigo and brown: deliberately outside the warm-to-green
       * progression the fulfilment states use, so they do not read as a stage
       * of delivery.
       */
      case 7:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFE8EAF6),
          textColor: Color(0xFF283593),   // 8.68:1
          borderColor: Color(0xFF5862AC),
          icon: Icons.payments_outlined,
        );

      case 8:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFEFEBE9),
          textColor: Color(0xFF4E342E),   // 9.56:1
          borderColor: Color(0xFF76625D),
          icon: Icons.event_available_outlined,
        );

      default:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFFF5F5F5),
          textColor: Color(0xFF616161),
          borderColor: Color(0xFF868686),
          icon: Icons.info_outline,
        );
    }
  }

  // =========================================================
  // ORDER STATUS LABEL
  // =========================================================

  /// NINE VALUES, NOT SEVEN. `orders.delivered_status` carries 0..8, and the
  /// two this used to miss are the awkward ones: **7 is Partially Paid, a
  /// PAYMENT state, and 8 is Pre Order, an order TYPE** -- both recorded in
  /// the same integer column as the seven fulfilment states. That is a schema
  /// problem (host ledger F0) and splitting the column is Phase 04; naming
  /// them is not, and saying "unknown" about a value the database knows is
  /// worse than saying nothing.
  ///
  /// `'cancelled'`, NOT `'cancel'`. Both keys exist in en.dart and ar.dart and
  /// they mean different things: `'cancelled'` is "Cancelled" / "ملغى", the
  /// state of an order, and `'cancel'` is "Cancel" / "إلغاء", the word on a
  /// button. This asked for the button.
  static String getOrderLabel(int status) {
    switch (status) {
      case 0:
        return 'pending'.tr;
      case 1:
        return 'delivered'.tr;
      case 2:
        return 'cancelled'.tr;
      case 3:
        return 'return'.tr;
      case 4:
        return 'confirmed'.tr;
      case 5:
        return 'picked_up'.tr;
      case 6:
        return 'shipped'.tr;
      case 7:
        return 'partially_paid'.tr;
      case 8:
        return 'pre_order'.tr;
      default:
        // `'unknown'` HAS NO KEY in either translation file, and GetX returns
        // the key when a lookup misses -- so this branch used to render the
        // literal lowercase word `unknown` in both languages.
        return 'status_unrecognised'.tr;
    }
  }

  // =========================================================
  // ORDER STATUS -- THE SERVER'S OWN SPELLING
  // =========================================================

  /// The host's English spelling of a status.
  ///
  /// THIS IS NOT AN "API NAME", despite what the heading said for a long time:
  /// nothing sends it anywhere. Its one caller writes the result into
  /// `model.orderStatusText`, a DISPLAY field -- so after a merchant changed a
  /// status, the order detail screen's status line flipped from the Arabic the
  /// server had sent to a hardcoded English word. Two of the three call sites
  /// discard the value entirely.
  ///
  /// The display call site now uses [getOrderLabel] instead. This is kept for
  /// anything that genuinely needs the server's spelling, extended to 7 and 8
  /// so it no longer answers "Unknown" either.
  static String getOrderName(int status) {
    switch (status) {
      case 0:
        return 'Pending';
      case 1:
        return 'Delivered';
      case 2:
        return 'Cancel';
      case 3:
        return 'Return';
      case 4:
        return 'Confirmed';
      case 5:
        return 'Picked Up';
      case 6:
        return 'Shipped';
      case 7:
        return 'Partially Paid';
      case 8:
        return 'Pre Order';
      default:
        return 'Unknown';
    }
  }

  // =========================================================
  // ORDER STATUS DESCRIPTION
  // =========================================================

  /// TRANSLATED, not hardcoded Arabic.
  ///
  /// Every one of these was an Arabic string literal with no `.tr` at all, in
  /// a bilingual app -- so an English-locale merchant read the status
  /// descriptions in Arabic on the status sheet. The reverse of the host's own
  /// "has variant" defect, found the same week.
  static String getOrderDescription(int status) {
    switch (status) {
      case 0:
        return 'order_desc_pending'.tr;
      case 1:
        return 'order_desc_delivered'.tr;
      case 2:
        return 'order_desc_cancelled'.tr;
      case 3:
        return 'order_desc_return'.tr;
      case 4:
        return 'order_desc_confirmed'.tr;
      case 5:
        return 'order_desc_picked_up'.tr;
      case 6:
        return 'order_desc_shipped'.tr;
      case 7:
        return 'order_desc_partially_paid'.tr;
      case 8:
        return 'order_desc_pre_order'.tr;
      default:
        return 'order_desc_unrecognised'.tr;
    }
  }

  // =========================================================
  // PAYMENT CONFIG
  // =========================================================

  /// THE DARK SET.  P2.5-WAVE-5
  ///
  /// MEASURED before writing a line of it: every light badge background sits between
  /// **12.49:1 and 14.24:1 against the dark card** `#18263F`. They are near-white tiles on a
  /// dark page -- the same defect the web side found in its `#E9D5E7` toolbar chips, here on
  /// every order list, order detail, notification, top-orders and payment surface in the
  /// shipped app. `order_status_badge.dart` contained no `Theme.of(context)`, no `isDark` and
  /// no `Brightness` reference at all, so the light pairs rendered unchanged in dark mode.
  ///
  /// THE HUE IS KEPT AND THE SURFACE INVERTS. The light set's own note says the tinted
  /// backgrounds "are what make a status column scannable", so this does not flatten them to
  /// grey: each status keeps its hue and gets a dark tinted surface with light text.
  ///
  /// THREE CONSTRAINTS, ALL CHECKED BY `order_status_label_test.dart`:
  ///   * text on its own background >= 4.5:1  (WCAG AA, small text)
  ///   * BORDER against the dark card >= 3:1  (SC 1.4.11 -- the border is what identifies the
  ///     chip, because a fill that reads as a chip on a dark page glares)
  ///   * fill against the card >= 1.35:1      (visible as a surface, not a glowing tile)
  ///
  /// TWO OF THESE WERE DERIVED WRONG FIRST. Statuses 8 and the default come from near-grey
  /// sources (`#EFEBE9`, `#F5F5F5`); their hue is meaningless, and a naive derivation gave
  /// them a saturation floor and turned them BROWN and RED. The default is neutral here
  /// because its source is neutral.
  static StatusBadgeConfig _darkOrderConfig(int status) {
    switch (status) {
      case 0:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF4F3917),
          textColor: Color(0xFFFFA61A),
          borderColor: Color(0xFF926A2A),
          icon: Icons.access_time_rounded,
        );

      case 1:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF1D4420),
          textColor: Color(0xFF59C061),
          borderColor: Color(0xFF38803D),
          icon: Icons.check_circle_outline,
        );

      case 2:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF6F202C),
          textColor: Color(0xFFFF8093),
          borderColor: Color(0xFFC73D52),
          icon: Icons.cancel_outlined,
        );

      case 3:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF5C2663),
          textColor: Color(0xFFCE94D6),
          borderColor: Color(0xFFAA47B8),
          icon: Icons.undo,
        );

      case 4:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF1A405B),
          textColor: Color(0xFF54AFF3),
          borderColor: Color(0xFF3074A6),
          icon: Icons.verified_outlined,
        );

      case 5:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF154147),
          textColor: Color(0xFF39CCDF),
          borderColor: Color(0xFF277B86),
          icon: Icons.inventory_2_outlined,
        );

      case 6:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF473B15),
          textColor: Color(0xFFFFC91A),
          borderColor: Color(0xFF826D26),
          icon: Icons.local_shipping_outlined,
        );

      // 7 and 8 are real `delivered_status` values and not fulfilment states; they keep the
      // same identity in dark as the light set gives them.
      case 7:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF2C3672),
          textColor: Color(0xFF9BA4D9),
          borderColor: Color(0xFF5E6CC0),
          icon: Icons.payments_outlined,
        );

      case 8:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF50372B),
          textColor: Color(0xFFCF9B81),
          borderColor: Color(0xFF92654F),
          icon: Icons.event_available_outlined,
        );

      default:
        return const StatusBadgeConfig(
          backgroundColor: Color(0xFF3B3B3B),
          textColor: Color(0xFFA6A6A6),
          borderColor: Color(0xFF707070),
          icon: Icons.info_outline,
        );
    }
  }

  /// `isDark` is optional for the same reason as `getOrderConfig`: the existing call sites
  /// must keep compiling. Paid reuses status 1's pair and unpaid reuses status 2's, in both
  /// themes -- they are the same two states wearing different names, and giving them separate
  /// values would be two more pairs nobody re-measures.
  static StatusBadgeConfig getPaymentConfig(
      String? paymentStatus, {
        bool isDark = false,
      }) {
    final isPaid =
        (paymentStatus ?? 'Unpaid').toLowerCase().trim() == 'paid';

    if (isPaid) {
      return isDark
          ? _darkOrderConfig(1)
          : const StatusBadgeConfig(
              backgroundColor: Color(0xFFE8F5E9),
              textColor: Color(0xFF2E7D32),
              borderColor: Color(0xFF5C9B60),
              icon: Icons.check_circle_outline,
            );
    }

    return isDark
        ? _darkOrderConfig(2)
        : const StatusBadgeConfig(
            backgroundColor: Color(0xFFFFEBEE),
            textColor: Color(0xFFC62828),
            // GAP-269, the payment half: 1.41:1 before, 3.91:1 now, by the same rule as the order
            // table above -- 75% of this badge's own text over its own fill. The paid branch's
            // border moved with it (1.34:1 -> 3.33:1).
            borderColor: Color(0xFFD4595A),
            icon: Icons.cancel_outlined,
          );
  }

  // =========================================================
  // PAYMENT LABEL
  // =========================================================

  static String getPaymentLabel(String? paymentStatus) {
    final isPaid =
        (paymentStatus ?? 'Unpaid').toLowerCase().trim() == 'paid';

    return isPaid ? 'paid'.tr : 'unpaid'.tr;
  }
}

// =============================================================
// COMMON STATUS BADGE
// =============================================================

class CommonStatusBadge extends StatelessWidget {
  final StatusBadgeType type;

  final int? orderStatus;
  final String? paymentStatus;

  final String? customLabel;
  final String? paymentMethod;

  final VoidCallback? onTap;

  final bool showArrow;

  final bool isCard;

  const CommonStatusBadge({
    super.key,
    required this.type,
    this.orderStatus,
    this.paymentStatus,
    this.paymentMethod,
    this.customLabel,
    this.onTap,
    this.showArrow = false,
    this.isCard = false,
  });

  StatusBadgeConfig _getConfig(bool isDark) {
    if (type == StatusBadgeType.payment) {
      return StatusBadgeHelper.getPaymentConfig(
        paymentStatus,
        isDark: isDark,
      );
    }

    return StatusBadgeHelper.getOrderConfig(
      orderStatus ?? 0,
      isDark: isDark,
    );
  }

  String _getLabel() {
    if (customLabel != null &&
        customLabel!.trim().isNotEmpty) {
      return customLabel!;
    }

    if (type == StatusBadgeType.payment) {
      final isPaid =
          (paymentStatus ?? 'Unpaid').toLowerCase().trim() == 'paid';

      if (isPaid) {
        if (paymentMethod != null &&
            paymentMethod!.trim().isNotEmpty) {
          return 'paid_by2'.trParams({
            'method': paymentMethod!.trim(),
          });
        }

        return 'paid'.tr;
      }

      return 'unpaid'.tr;
    }

    return StatusBadgeHelper.getOrderLabel(
      orderStatus ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = _getConfig(
      Theme.of(context).brightness == Brightness.dark,
    );
    final label = _getLabel();

    // =========================
    // SIZE - نفس التصميم القديم
    // =========================

    final double horizontalPadding =
    isCard ? 7.w : 10.w;

    final double verticalPadding =
    isCard ? 4.h : 6.h;

    final double borderRadius =
    isCard ? 8.r : 10.r;

    final double iconSize =
    isCard ? 12.sp : 15.sp;

    final double textSize =
    isCard ? 10.sp : 12.sp;

    final double arrowSize =
    isCard ? 13.sp : 16.sp;

    final double iconTextSpacing =
    isCard ? 3.w : 5.w;

    final badge = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      decoration: BoxDecoration(
        color: config.backgroundColor,
        borderRadius:
        BorderRadius.circular(borderRadius),
        border: Border.all(
          color: config.borderColor,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            config.icon,
            size: iconSize,
            color: config.textColor,
          ),

          SizedBox(
            width: iconTextSpacing,
          ),

          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: textSize,
                fontWeight: FontWeight.w600,
                color: config.textColor,
              ),
            ),
          ),

          if (showArrow) ...[
            SizedBox(
              width: isCard ? 2.w : 4.w,
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: arrowSize,
              color: config.textColor,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return badge;
    }

    /// P2.5-A11Y -- THE INTERACTIVE SHAPE OF THIS BADGE WAS A 31dp TARGET. It is the control
    /// that opens the order-status sheet from the detail screen, so SC 2.5.8 governs it as a
    /// CONTROL rather than as content -- which is exactly the distinction `GAP-269` draws about
    /// this same widget's border contrast.
    ///
    /// THE TARGET IS ADDED ONLY ON THIS BRANCH, and that is the whole point of putting it here:
    /// the badge with no `onTap` is content, it is the shape the order LIST draws many times per
    /// screen, and padding every row's badge to 48dp would change a layout nobody asked to
    /// change. The pill keeps its 31 either way.
    // THE NAME COMES FROM `badge`, which paints the status word -- so this control was
    // named all along and was still not announced as a control. Only this branch gets
    // `button`, for the same reason only this branch gets the 48dp target: the badge
    // without an `onTap` is content, drawn many times per screen in the order list.
    return Semantics(
      button: true,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Center(child: badge),
      ),
      ),
    );
  }
}
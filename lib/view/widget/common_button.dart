// ignore_for_file: prefer_const_constructors_in_immutables, prefer_const_constructors

import 'package:get/get.dart';
import '../../utils/colors.dart';
import '../../utils/text_style.dart';
import 'package:flutter/material.dart';
import 'package:store_go_app/view/widget/icon_and_image.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/widget/app_dialog.dart' show AppButton;

/// The caller's height, never below Material's minimum tap target.
///
/// A caller may ask for a TALLER button; it may no longer ask for one the merchant cannot
/// reliably hit. See the note at the first use below for what this replaced.
double _atLeastTappable(double? height) {
  final double resolved = height ?? kMinInteractiveDimension;

  return resolved < kMinInteractiveDimension ? kMinInteractiveDimension : resolved;
}

class CommonButton extends StatelessWidget {
  final String? title;
  final double? height;
  final double? width;
  final double? fontSize;
  final bool isLoading; // هذا المتغير هو المفتاح
  final Function()? onPressed;
  final Color? bColor;
  final Color? btnColor;
  final Color? textColor;

  CommonButton({
    Key? key,
    this.title,
    this.height,
    this.width,
    this.onPressed,
    this.bColor,
    this.btnColor,
    this.textColor,
    this.fontSize,
    this.isLoading = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {

    // P2.5-FLUTTER-BTN-DISABLED. TWO THINGS THIS BUTTON DID NOT SAY.
    //
    // 1. A `CommonButton` with `onPressed: null` painted the full brand blue, showed its white
    //    label, and silently did nothing when tapped -- indistinguishable from one that works.
    //    `onPressed` is nullable BY DESIGN, so that state is reachable the moment any call site
    //    disables a button during validation or a permission check. Found by rendering the
    //    component gallery: the "disabled (no handler)" specimen matched the "idle" one exactly.
    //    LATENT, not live -- all six call sites in lib/ pass a handler today.
    //
    // 2. It was a `GestureDetector` wrapping a `Container`, which carries NO button semantics at
    //    all. A screen reader announced the label as plain text, in BOTH states, so "this is a
    //    button" and "this button is unavailable" were equally unsaid. Dimming alone would have
    //    fixed only the half a sighted merchant can see.
    //
    // `isLoading` is deliberately not folded into `isInert` for the OPACITY: it already has its
    // own clear state, a spinner in place of the label, and its own 0.7 fade below. It does
    // suppress the tap, so it counts as not-enabled for semantics.
    final bool isInert = onPressed == null;
    final bool isTappable = !isLoading && !isInert;

    // P06-WS8-A11Y-02. THE LABEL IS CHOSEN AGAINST THE FILL, AND THE REPAIR ALREADY EXISTED.
    //
    // This button defaulted its label to `AppColor.cWhite` and its fill to
    // `AppColor.themeNavyBlueColor` -- and that fill is not a constant. `light_theme.dart:26`
    // sets it to `LightThemeColor.cPrimary` (#335DA8) and `dark_theme.dart:28` to
    // `DarkThemeColor.cPrimary` (#2AC3E5, the bright cyan). So the same white label measured:
    //
    //     white on #335DA8   6.42:1   light
    //     white on #2AC3E5   2.09:1   dark   -- 14sp w700 is ~10.5pt, so SC 1.4.3 asks 4.5:1
    //
    // `AppButton.labelFor()` (app_dialog.dart:421) takes whichever of white and the near-black
    // ink reads better on the fill, and its docstring explains why it cannot make anything worse:
    // a label that already passes keeps what it had. Measured on these two fills exactly that
    // happens -- light stays white (6.42:1, unchanged), dark becomes #14161B at 8.65:1.
    //
    // AN EXPLICIT `textColor:` FROM THE CALLER STILL WINS; this only decides the DEFAULT. Both
    // live call sites used to pass white by hand, which is why repairing the default alone would
    // have gone green while the merchant still saw 2.09:1 -- see
    // test/a11y/common_button_label_contrast_test.dart, whose third case guards the call sites.
    final Color btnFill = btnColor ?? AppColor.themeNavyBlueColor;
    final Color labelColor = textColor ?? AppButton.labelFor(btnFill);

    return Semantics(
      button: true,
      enabled: isTappable,
      label: title,
      child: AnimatedOpacity(
        // 0.5 is the upper end of the 0.38-0.5 disabled range: dim enough to read as unavailable,
        // light enough that the label stays legible, which a disabled control still needs.
        //
        // P06-WS8-A11Y-02. LOADING NO LONGER FADES, and the disabled fade is untouched.
        // `AnimatedOpacity` wraps the WHOLE button, so a fade composites the fill AND the spinner
        // toward the page behind them and the distance between the two shrinks with it. Measured
        // in dark mode over `cBackGround` #0F1A2E: at full strength the spinner reads 2.09:1
        // inside its own button, at the 0.7 this used to apply it reads **1.90:1**. A disabled
        // control is MEANT to read as unavailable and keeps its 0.5 (pinned to the 0.38-0.5 band
        // by test/a11y/disabled_button_affordance_test.dart, whose own header already says
        // `isLoading` is not the same thing). Loading is not a disabled state -- it is the signal
        // that a save is in flight, and the one moment the merchant is watching the button.
        opacity: isInert ? 0.5 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: GestureDetector(
          // تعطيل الضغط تماماً إذا كان يحمل
          onTap: isTappable ? onPressed : null,
          child: Container(
          width: width ?? Get.width,
          // P2.5-D-01. 48 is Material's kMinInteractiveDimension. MEASURED by rendering
          // this widget: it was 42.0dp -- below Material's 48, and below Apple HIG's 44.
          // All SIX shared buttons in this file were under the minimum; the newer AppButton
          // (app_dialog.dart) already uses 48, so this was an internal inconsistency as much
          // as an accessibility gap. Guarded by test/a11y/tap_target_size_test.dart.
        // 48dp FLOOR, NOT A 48dp DEFAULT, AND THE DIFFERENCE WAS LIVE. `height ?? 48` fixes the
        // button a caller does not size and leaves the override path wide open -- and six call
        // sites took it: the Close and Create/Update/Send buttons of the shipping, tax and
        // e-mail sheets all passed `height: 35`. `tap_target_size_test.dart` pinned the DEFAULT,
        // so it read clean. The same shape was found and fixed in `AppButton` on the pushed
        // screens; this is the second of the two shared button families.
          height: _atLeastTappable(height),
          decoration: BoxDecoration(
            color: btnFill,
            borderRadius: BorderRadius.circular(35),
            border: Border.all(color: bColor ?? AppColor.cTransparent),
          ),
          padding: EdgeInsets.symmetric(horizontal: Get.width * 0.1),
          child: Center(
            child: isLoading
                ? SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(labelColor),
              ),
            )
                : Text(
              title ?? '',
              style: pBold14.copyWith(
                  color: labelColor,
                  fontSize: fontSize ?? 14
              ),
              textAlign: TextAlign.center,
            ),
          ),
          ),
        ),
      ),
    );
  }
}
class CommonIconButton extends StatelessWidget {
  final String? title;
  final double? height;
  final double? width;
  final double? radius;
  final String? iconData;
  final Function()? onPressed;
  final Color? bColor;
  final Color? btnColor;
  final Color? textColor;

  CommonIconButton({
    Key? key,
    this.title,
    this.height,
    this.width,
    this.onPressed,
    this.bColor,
    this.btnColor,
    this.iconData,
    this.radius,
    this.textColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: width ?? Get.width,
        // height: height ?? Get.height * 0.07,
        // P2.5-D-01. 48 is Material's kMinInteractiveDimension. MEASURED by rendering
        // this widget: it was 43.0dp -- below Material's 48, and below Apple HIG's 44.
        // All SIX shared buttons in this file were under the minimum; the newer AppButton
        // (app_dialog.dart) already uses 48, so this was an internal inconsistency as much
        // as an accessibility gap. Guarded by test/a11y/tap_target_size_test.dart.
        height: _atLeastTappable(height),
        decoration: BoxDecoration(
            color: btnColor ?? AppColor.themeNavyBlueColor,
            borderRadius: BorderRadius.circular(radius ?? 35),
            border: Border.all(color: bColor ?? AppColor.cTransparent, width: 1)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // P2.5-R-04. `iconData` is declared `String?` and was dereferenced `iconData!`, so a
            // caller who took the signature at its word got "Null check operator used on a null
            // value" at build time. The icon and the gap it needs are now conditional together --
            // a button with no icon must not keep the icon's spacing. When an icon IS passed the
            // tree is byte-for-byte what it was, which is what makes this safe for all 145
            // existing call sites.
            if (iconData != null) ...[
              assetSvdImageWidget(
                image: iconData!,
              ),
              horizontalSpace(10),
            ],
            Text(
              title ?? '',
              style: pBold12.copyWith(color: textColor ?? AppColor.cWhite),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class SmallCommonIconButton extends StatelessWidget {
  final String? title;
  final double? height;
  final double? width;
  final double? radius;
  final String? iconData;
  final Function()? onPressed;
  final Color? bColor;
  final Color? btnColor;
  final Color? textColor;
  final Color? circleColor;

  SmallCommonIconButton({
    Key? key,
    this.title,
    this.height,
    this.width,
    this.onPressed,
    this.bColor,
    this.btnColor,
    this.iconData,
    this.radius,
    this.textColor,
    this.circleColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // P2.5-D-01. THIS ONE KEEPS ITS SIZE AND GAINS ITS TAP TARGET, which is the opposite
    // decision from the five buttons around it and is deliberate. It is called "Small" and it
    // is small on purpose: measured at 35.0dp, below all three thresholds (Material 48,
    // Apple HIG 44, and WCAG 2.2 AA 2.5.8's 24 floor). Enlarging the painted box would overturn
    // a visual decision somebody made; enlarging the HIT AREA fixes the accessibility defect and
    // changes nothing a merchant sees.
    //
    // `HitTestBehavior.opaque` is what makes the transparent margin tappable. Without it the
    // gesture only fires over the painted child and the SizedBox is decoration -- which is the
    // way this fix is usually written wrong, and it looks identical on screen.
    // Guarded by test/a11y/tap_target_size_test.dart.
    final double paintedHeight = height ?? 35;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: SizedBox(
        height: paintedHeight > kMinInteractiveDimension
            ? paintedHeight
            : kMinInteractiveDimension,
        child: Center(
          child: Container(
        // width: width ?? 180,
        height: paintedHeight,
        decoration: BoxDecoration(
            color: btnColor ?? AppColor.themeNavyBlueColor,
            borderRadius: BorderRadius.circular(radius ?? 35),
            border: Border.all(color: bColor ?? AppColor.cTransparent, width: 1)),
        // Directional: the Row is mainAxisAlignment.start with an icon circle then a label, so
        // in Arabic the content runs right-to-left and this trailing padding belongs on the END.
        // Physical `right` put it on the icon's side in RTL.
        padding: EdgeInsetsDirectional.only(top: 3, bottom: 3, end: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            // P2.5-R-04 -- see CommonIconButton above. The circular plate goes with the icon:
            // an empty 35dp circle beside a label would be a worse answer than no icon at all.
            if (iconData != null) ...[
              Container(
                height: 35,
                width: 35,
                decoration: BoxDecoration(color: circleColor ?? AppColor.cWhite, shape: BoxShape.circle),
                padding: EdgeInsets.all(3),
                child: assetSvdImageWidget(
                  image: iconData!,
                ),
              ),
              horizontalSpace(10),
            ],
            Text(
              title ?? '',
              style: pMedium12.copyWith(color: textColor ?? AppColor.cWhiteFont),
              textAlign: TextAlign.center,
            ),
          ],
        ),
          ),
        ),
      ),
    );
  }
}

class CommonBorderButton extends StatelessWidget {
  final String? title;
  final double? height;
  final double? width;
  final double? radius;
  final Function()? onPressed;
  final Color? bColor;
  final Color? btnColor;
  final Color? textColor;

  CommonBorderButton({
    Key? key,
    this.title,
    this.height,
    this.width,
    this.onPressed,
    this.bColor,
    this.btnColor,
    this.radius,
    this.textColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: width ?? Get.width,
        // height: height ?? Get.height * 0.07,
        // P2.5-D-01. 48 is Material's kMinInteractiveDimension. MEASURED by rendering
        // this widget: it was 43.0dp -- below Material's 48, and below Apple HIG's 44.
        // All SIX shared buttons in this file were under the minimum; the newer AppButton
        // (app_dialog.dart) already uses 48, so this was an internal inconsistency as much
        // as an accessibility gap. Guarded by test/a11y/tap_target_size_test.dart.
        height: _atLeastTappable(height),
        decoration: BoxDecoration(
            color: btnColor ?? AppColor.cWhite,
            borderRadius: BorderRadius.circular(radius ?? 10),
            border: Border.all(color: bColor ?? AppColor.themeGreenColor, width: 1)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title ?? '',
              style: pBold14.copyWith(color: textColor ?? AppColor.cText),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class CommonIconBorderButton extends StatelessWidget {
  final String? title;
  final double? height;
  final double? width;
  final double? radius;
  final String? iconData;
  final Function()? onPressed;
  final Color? bColor;
  final Color? btnColor;
  final Color? textColor;

  CommonIconBorderButton({
    Key? key,
    this.title,
    this.height,
    this.width,
    this.onPressed,
    this.bColor,
    this.btnColor,
    this.iconData,
    this.radius,
    this.textColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: width ?? Get.width,
        // height: height ?? Get.height * 0.07,
        // P2.5-D-01. 48 is Material's kMinInteractiveDimension. MEASURED by rendering
        // this widget: it was 43.0dp -- below Material's 48, and below Apple HIG's 44.
        // All SIX shared buttons in this file were under the minimum; the newer AppButton
        // (app_dialog.dart) already uses 48, so this was an internal inconsistency as much
        // as an accessibility gap. Guarded by test/a11y/tap_target_size_test.dart.
        height: _atLeastTappable(height),
        decoration: BoxDecoration(
            color: btnColor ?? AppColor.cWhite,
            borderRadius: BorderRadius.circular(radius ?? 10),
            border: Border.all(color: bColor ?? AppColor.themeGreenColor, width: 1)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title ?? '',
              style: pBold14.copyWith(color: textColor ?? AppColor.cText),
              textAlign: TextAlign.center,
            ),
            // P2.5-R-04 -- the icon trails the label here, so the gap leads it.
            if (iconData != null) ...[
              horizontalSpace(10),
              assetSvdImageWidget(
                image: iconData!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class CommonSocialButton extends StatelessWidget {
  final String? title;
  final String? icon;
  final double? height;
  final double? width;
  final double? radius;
  final Color? btnColor;
  final Color? circleColor;
  final Color? iconColor;
  final Color? textColor;
  final Color? borderColor;
  final Function()? onPressed;

  CommonSocialButton(
      {Key? key,
      this.title,
      this.icon,
      this.height,
      this.width,
      this.onPressed,
      this.btnColor,
      this.radius,
      this.borderColor,
      this.iconColor,
      this.textColor,
      this.circleColor})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        // P2.5-D-01. 48 is Material's kMinInteractiveDimension. MEASURED by rendering
        // this widget: it was 45.0dp -- below Material's 48, and below Apple HIG's 44.
        // All SIX shared buttons in this file were under the minimum; the newer AppButton
        // (app_dialog.dart) already uses 48, so this was an internal inconsistency as much
        // as an accessibility gap. Guarded by test/a11y/tap_target_size_test.dart.
        height: _atLeastTappable(height),
        width: width ?? 272,
        decoration: BoxDecoration(
            color: btnColor ?? AppColor.themeGreenColor,
            borderRadius: BorderRadius.circular(radius ?? 64),
            border: Border.all(color: borderColor ?? AppColor.cTransparent)),
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
                height: 35,
                width: 35,
                decoration: BoxDecoration(
                    color: circleColor ?? AppColor.themeNavyBlueColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColor.cBorder, width: 1)),
                padding: const EdgeInsets.all(3),
                child: Center(
                  // P2.5-R-04 -- `icon` is `String?` here rather than `iconData`, and was
                  // force-unwrapped the same way. SizedBox.shrink() keeps the Expanded's flex
                  // slot, so an icon-less social button stays the same width as its siblings.
                  child: icon != null
                      ? assetSvdImageWidget(
                          image: icon!,
                        )
                      : const SizedBox.shrink(),
                )),
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  title ?? '',
                  style: pMedium10.copyWith(color: textColor ?? AppColor.cFont),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            Expanded(
              flex: 1,
              child: SizedBox(width: 0, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}

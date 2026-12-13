import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/membership_tier_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';

/// `MKT-005` / `GAP-191` — WHAT ONE TIER SHOWS A SHOPPER, as `customer-segments/{id}/tier` answers.
///
/// A SHEET RATHER THAN A SECOND SCREEN, and the reason is the content rather than taste: this is four
/// facts and one authored paragraph about a record the merchant is already looking at. A full page
/// would duplicate the list row's heading and give a merchant a back-stack for a paragraph.
///
/// -----------------------------------------------------------------------------------------------
/// THE TWO NAMES ARE PRINTED SIDE BY SIDE, WHICH IS THE WHOLE POINT OF THE WEB SCREEN THIS MIRRORS
/// -----------------------------------------------------------------------------------------------
///
/// `customer_segments.name` is the merchant's internal label ("Whales") and `tier_public_name` is the
/// only string a shopper reads ("Gold members"). A merchant has to be able to check which is which —
/// and `ProgrammeTier::publicPayload()` exists precisely because showing the internal one to a shopper
/// would disclose a segment definition, which the owner's ruling forbids. Two fields, two rows.
///
/// -----------------------------------------------------------------------------------------------
/// READ ONLY. NO CONTROL THAT WOULD PUBLISH, REWORD OR WITHDRAW A TIER
/// -----------------------------------------------------------------------------------------------
///
/// The web's write door is a POST whose handler records why a blank field may mean *"clear this"*
/// there (that form is rendered with the current values in it). A sheet that posted a subset of the
/// four columns would reproduce the very defect `updateTier()` exists to correct — a merchant
/// re-saving one field and silently taking a storefront label down. A test asserts there is no
/// submit control here, so the decision cannot be reversed by accident.
///
/// [error] carries the SERVER'S own refusal sentence when the detail read failed. The sheet still
/// opens, carrying what the list already knew, because a merchant who tapped a row is owed an answer
/// rather than a screen that does nothing.
Future<void> showMembershipTierSheet({
  required BuildContext context,
  required MembershipSegment segment,
  String? error,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
    ),
    builder: (BuildContext sheetContext) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 16.h),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    'what_shoppers_see'.tr,
                    style: pSemiBold16.copyWith(
                      color: isDark ? DarkThemeColor.cText : AppColor.cText,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                if ((error ?? '').isNotEmpty) ...<Widget>[
                  _sheetNotice(
                    isDark: isDark,
                    icon: Icons.error_outline,
                    tone: AppColor.cRed,
                    text: error!,
                  ),
                  SizedBox(height: 12.h),
                ],
                _sheetRow('segment_internal_name'.tr, segment.name, isDark),
                _sheetRow('segment_kind'.tr, segment.kindLabel, isDark),
                _sheetRow(
                  'customers_in_segment'.tr,
                  segment.customersCount.toString(),
                  isDark,
                ),
                _sheetRow(
                  'tier_public_name'.tr,
                  segment.tier.publicName ?? 'tier_no_public_name'.tr,
                  isDark,
                ),
                _sheetRow(
                  'tier_rank'.tr,
                  segment.tier.rank.toString(),
                  isDark,
                ),
                // **THE ONE FLAG A SCREEN MAY TREAT AS "LIVE".** `published` alone is not: a row can
                // be switched on with a blank public name and `ProgrammeTier` treats it as
                // unpublished, so an app that printed the switch would tell a merchant a label is on
                // their storefront that no shopper can see.
                _sheetRow(
                  'shown_to_shoppers'.tr,
                  segment.tier.shownToShoppers ? 'yes'.tr : 'no'.tr,
                  isDark,
                  tone: segment.tier.shownToShoppers ? null : AppColor.cRed,
                ),
                if (segment.tier.publishedButInvisible) ...<Widget>[
                  SizedBox(height: 8.h),
                  _sheetNotice(
                    isDark: isDark,
                    icon: Icons.report_problem_outlined,
                    tone: AppColor.cRed,
                    text: 'tier_published_but_invisible_explained'.tr,
                  ),
                ],
                if ((segment.tier.benefit ?? '').isNotEmpty) ...<Widget>[
                  SizedBox(height: 16.h),
                  Semantics(
                    header: true,
                    child: Text(
                      'tier_benefit'.tr,
                      style: pSemiBold14.copyWith(
                        color: isDark ? DarkThemeColor.cText : AppColor.cText,
                      ),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  // THE MERCHANT'S OWN SENTENCE, NEVER DERIVED FROM A PRICE LIST. Deriving it would
                  // disclose the segment's pricing arrangement, which the owner's ruling forbids —
                  // so there is nothing here to compose and nothing to translate.
                  Text(
                    segment.tier.benefit!,
                    style: pRegular14.copyWith(
                      color: isDark ? DarkThemeColor.cText : AppColor.cText,
                    ),
                  ),
                ],
                SizedBox(height: 16.h),
                _sheetNotice(
                  isDark: isDark,
                  icon: Icons.open_in_browser_outlined,
                  text: 'tier_change_in_browser'.tr,
                ),
                SizedBox(height: 8.h),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: Size(44.w, 44.h),
                    ),
                    child: Text('close'.tr, style: pSemiBold14),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Widget _sheetNotice({
  required bool isDark,
  required IconData icon,
  required String text,
  Color? tone,
}) {
  final Color accent =
      tone ?? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor);

  return Container(
    padding: EdgeInsets.all(12.r),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10.r),
      border: Border.all(color: accent.withValues(alpha: 0.4)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18.r, color: accent),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            text,
            style: pRegular12.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _sheetRow(String label, String value, bool isDark, {Color? tone}) {
  return Padding(
    padding: EdgeInsetsDirectional.only(bottom: 6.h),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: pRegular12.copyWith(
              color: isDark
                  ? DarkThemeColor.cSecondaryText
                  : AppColor.cDarkGreyFont,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Flexible(
          child: Text(
            value,
            style: pSemiBold12.copyWith(
              color: tone ?? (isDark ? DarkThemeColor.cText : AppColor.cText),
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}

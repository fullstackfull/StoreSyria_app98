import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/support_controller/feature_availability_controller.dart';
import 'package:store_go_app/core/model/merchant_feature_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `GAP-1045` / ruling `J47` -- WHAT THIS ACCOUNT HAS, ON THE PHONE.
///
/// > `J47` -- Keep internal pilot membership details private unless explicitly
/// > intended for merchant disclosure. Merchants should receive accurate
/// > explanations of their available features without exposing internal
/// > operational targeting.
///
/// The web screen shipped and `api/admin` was left untouched, so a merchant who
/// only uses this app notices their panel differs from a neighbour's and has
/// nothing at all to read about why. The ruling says *merchants* should receive
/// accurate explanations -- not merchants who use a browser -- so this screen is
/// the second half of that sentence.
///
/// -----------------------------------------------------------------------------
/// THIS SCREEN DECIDES NOTHING ABOUT WHAT MAY BE SAID. THE SERVER DOES.
///
/// It prints `name`, `description`, a two-state badge and the server's own
/// `sentence`. There is no internal key, no label, no bucket, no percentage, no
/// axis and no group in the payload to print -- repo A removed the operator's
/// flag `key` from the merchant payload rather than guarding it at its view,
/// naming this app as the sink it would otherwise have travelled to next.
///
/// AND THE FOUR REASONS A FEATURE CAN BE UNAVAILABLE ARE INDISTINGUISHABLE HERE
/// BY DESIGN -- a kill switch, a deny target, no allow target, or falling outside
/// a staged rollout all arrive as the same `explanation` and the same sentence.
/// A screen that tried to be more helpful would have nothing true to be helpful
/// with, and telling them apart is the leak `J47` is about.
///
/// -----------------------------------------------------------------------------
/// THE EMPTY STATE DOES NOT GUESS WHY IT IS EMPTY.
///
/// Three situations produce no rows: the operator has disclosed no feature at
/// all, this store has no merchant-visible feature governed, or no store
/// resolved. Two of the three are internal facts, so the server sends no
/// discriminator and this screen shows ONE empty state in the merchant's own
/// terms. Inferring one would reintroduce exactly the distinction the payload was
/// shaped not to draw.
///
/// -----------------------------------------------------------------------------
/// READ ONLY. A merchant cannot opt into or out of a feature here: availability
/// is the operator's decision, and a control implying otherwise would be a worse
/// answer than none. There is no write door on the server either.
///
/// NOTHING HERE PINS A DIRECTION -- see `release_notes_screen.dart`; `test/rtl/`
/// asserts that family over this file by name.
class MyFeaturesScreen extends StatefulWidget {
  const MyFeaturesScreen({super.key});

  @override
  State<MyFeaturesScreen> createState() => _MyFeaturesScreenState();
}

class _MyFeaturesScreenState extends State<MyFeaturesScreen> {
  final FeatureAvailabilityController controller =
      Get.put(FeatureAvailabilityController());

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: _appBar(isDark),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          // ERROR BEFORE EMPTY, and on this screen the two are easiest to
          // confuse: an empty list is a REAL and common answer here, so without
          // a separate error state a merchant whose network dropped would read
          // it as "my account has nothing".
          if (controller.errorMessage.value.isNotEmpty &&
              controller.features.isEmpty) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.getMyFeatures,
            );
          }

          if (controller.features.isEmpty) {
            return EmptyState(
              message: 'no_features_listed'.tr,
              icon: Icons.toggle_on_outlined,
            );
          }

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.getMyFeatures,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 14.h, 16.w, 24.h),
              // The summary line is item 0 so it scrolls with the list rather
              // than pinning a second header above it.
              itemCount: controller.features.length + 1,
              separatorBuilder: (_, __) => SizedBox(height: 12.h),
              itemBuilder: (context, index) => index == 0
                  ? _summary(isDark)
                  : _card(controller.features[index - 1], isDark),
            ),
          );
        }),
      ),
    );
  }

  PreferredSizeWidget _appBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Semantics(
        header: true,
        child: Text(
          'my_features'.tr,
          style: pSemiBold18.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  /// HOW MANY OF THE LISTED FEATURES THIS ACCOUNT HAS.
  ///
  /// A COUNT OF THIS ACCOUNT'S OWN ROWS AND OF NOTHING ELSE, which is the
  /// difference between it and the inference `GAP-1300` closed on the
  /// announcement door: there, a caller-supplied limit let `N` minus the rows
  /// served reveal how many of the platform's newest notices belonged to
  /// somebody else. Here both numbers are the merchant's own and neither is
  /// asked of the server.
  Widget _summary(bool isDark) {
    return Semantics(
      liveRegion: true,
      child: Text(
        'features_available_count'.trParams({
          'available': controller.availableCount.value.toString(),
          'total': controller.features.length.toString(),
        }),
        style: pRegular14.copyWith(
          color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont,
        ),
      ),
    );
  }

  Widget _card(MerchantFeature feature, bool isDark) {
    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(14.w, 14.h, 14.w, 14.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // THE BADGE CARRIES A WORD, NOT ONLY A HUE (WCAG 1.4.1), and the tones
          // are existing palette entries rather than new ones -- the
          // announcements screen records why adding semantic colour names is a
          // design-system change with its own two-theme contrast verification.
          _chip(
            feature.available ? 'feature_on'.tr : 'feature_off'.tr,
            feature.available ? AppColor.cGreenFont : AppColor.cFont,
            isDark,
          ),
          SizedBox(height: 10.h),
          Text(
            feature.name,
            style: pSemiBold16.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          if (feature.description.isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              feature.description,
              style: pRegular14.copyWith(
                color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont,
              ),
            ),
          ],
          if (feature.sentence.isNotEmpty) ...[
            SizedBox(height: 8.h),
            // THE SERVER'S OWN SENTENCE, PRINTED AS SENT. Not `.tr` and not
            // rebuilt from `explanation`: it already arrives in the language
            // this app asked for, and a copy of this app on a phone cannot be
            // told the platform reworded it.
            Text(
              feature.sentence,
              style: pRegular12.copyWith(
                color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String label, Color tone, bool isDark) {
    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(8.w, 3.h, 8.w, 3.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        label,
        style: pMedium12.copyWith(
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
      ),
    );
  }
}

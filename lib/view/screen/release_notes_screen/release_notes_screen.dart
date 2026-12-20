import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/support_controller/release_notes_controller.dart';
import 'package:store_go_app/core/model/release_note_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `GAP-1045` / ruling `J46` -- WHAT THE PRODUCT NOW DOES, ON THE PHONE.
///
/// > `J46` -- Preserve an operator audit-oriented change record and provide a
/// > separate merchant-readable release-notes surface where required by the
/// > original plan.
///
/// The merchant-readable surface shipped on the WEB only. `GAP-1045` recorded
/// the consequence: repo A's `admin` route group was untouched by that work, so
/// an operator could publish what the product now does and every app-only
/// merchant would read nothing at all. This screen is the other client.
///
/// -----------------------------------------------------------------------------
/// IT IS NOT THE ANNOUNCEMENTS SCREEN AGAIN, AND THE DISTINCTION IS WHY IT IS A
/// SECOND SCREEN RATHER THAN A TAB.
///
/// An ANNOUNCEMENT says what is HAPPENING to the platform: an outage tonight, a
/// window, a severity, and since `J45` possibly an audience. A RELEASE NOTE says
/// what the PRODUCT now does: platform-wide, dated by release rather than by
/// window, with no severity and no audience at all. Folding them would put rows
/// answering to two different publication rules on one list -- the same reason
/// the web panel keeps `merchant-announcements` and `merchant-release-notes`
/// apart.
///
/// SO THERE IS NO SEVERITY BADGE AND NO LIVE/ENDED BADGE HERE. A release note has
/// neither, and inventing one would be this screen claiming to know something the
/// payload does not carry.
///
/// -----------------------------------------------------------------------------
/// READ ONLY. A merchant cannot dismiss, acknowledge or hide a release note:
/// what the platform told its merchants, and when, is the record somebody asks
/// for afterwards. There is no write door on the server either.
///
/// -----------------------------------------------------------------------------
/// NOTHING HERE PINS A DIRECTION.
///
/// No `EdgeInsets.only(left:)`, no `TextAlign.left`, no `Alignment.centerLeft`,
/// no `Row` whose order means "label then value". `EdgeInsetsDirectional` and
/// `CrossAxisAlignment.start` resolve against the ambient direction, which
/// `GetMaterialApp` sets from the locale. `test/rtl/` asserts this family over
/// this file by name.
class ReleaseNotesScreen extends StatefulWidget {
  const ReleaseNotesScreen({super.key});

  @override
  State<ReleaseNotesScreen> createState() => _ReleaseNotesScreenState();
}

class _ReleaseNotesScreenState extends State<ReleaseNotesScreen> {
  final ReleaseNotesController controller = Get.put(ReleaseNotesController());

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

          // ERROR BEFORE EMPTY. A failed fetch also leaves the list empty, and
          // "the product has not changed" is a statement a merchant would
          // believe and act on -- so it must never be what a dropped network
          // looks like.
          if (controller.errorMessage.value.isNotEmpty &&
              controller.notes.isEmpty) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.getReleaseNotes,
            );
          }

          if (controller.notes.isEmpty) {
            return EmptyState(
              message: 'no_release_notes'.tr,
              icon: Icons.history_outlined,
            );
          }

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.getReleaseNotes,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 14.h, 16.w, 24.h),
              itemCount: controller.notes.length,
              separatorBuilder: (_, __) => SizedBox(height: 12.h),
              itemBuilder: (context, index) =>
                  _card(controller.notes[index], isDark),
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
      // THE SCREEN'S OWN NAME, as a header, for the reason the announcements
      // screen records: this screen rolls its own `AppBar` and so does not
      // inherit `simpleAppBar`'s heading semantics.
      title: Semantics(
        header: true,
        child: Text(
          'release_notes'.tr,
          style: pSemiBold18.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _card(ReleaseNote note, bool isDark) {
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
          // THE VERSION LABEL AND THE DATE SHARE A `Wrap`, so a long label and a
          // date do not collide at 320dp or at a large text scale -- they move
          // to a second line instead of clipping.
          if (note.versionLabel.isNotEmpty || note.releasedOn.isNotEmpty)
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: [
                if (note.versionLabel.isNotEmpty)
                  _chip(
                    'release_version'.trParams({'version': note.versionLabel}),
                    AppColor.blueColor,
                    isDark,
                  ),
                if (note.releasedOn.isNotEmpty)
                  Padding(
                    padding: EdgeInsetsDirectional.only(top: 3.h),
                    child: Text(
                      'released_on'.trParams({'date': note.releasedOn}),
                      style: pRegular12.copyWith(
                        color: isDark
                            ? DarkThemeColor.cSecondaryText
                            : AppColor.cFont,
                      ),
                    ),
                  ),
              ],
            ),
          if (note.versionLabel.isNotEmpty || note.releasedOn.isNotEmpty)
            SizedBox(height: 10.h),
          Text(
            note.title,
            style: pSemiBold16.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          if (note.body.isNotEmpty) ...[
            SizedBox(height: 6.h),
            Text(
              note.body,
              style: pRegular14.copyWith(
                color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// A 12% wash rather than the tone itself: the label sits on top of this, and
  /// the tone at full strength would put coloured text on a coloured ground in
  /// both themes. The announcements screen's chip makes the same trade.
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

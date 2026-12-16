import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:store_go_app/core/model/figure_note.dart';
import 'package:store_go_app/view/new_widgets/figure_note_sheet.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/utils/helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/screen/profile_screen/profile_screen.dart';
import 'package:store_go_app/view/widget/icon_and_image.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/core/controller/notification_controller/notification_controller.dart';
import 'package:store_go_app/view/screen/notification_screen/notification_screen.dart';

import 'package:store_go_app/utils/app_log.dart';

Widget buildAppTitleRow(String date,BuildContext context) {
  final NotificationController notificationController = Get.find<NotificationController>();
      final isDark = Theme.of(context).brightness == Brightness.dark;;

  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      // THE DASHBOARD'S NAME. `home_screen.dart` draws no app bar -- it is the first tab of
      // the shell -- so this row is the screen's title and it is the only candidate for its
      // heading.
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
          "Dashboard".tr,
          style: pBold24.copyWith(
            fontSize: 24.sp,
            height: 1.2,
            color: isDark ? Colors.white : AppColor.themeNavyBlueColor,
          ),
          ),
        ),
      ),
      Obx(() => GestureDetector(
        onTap: () {
          Get.to(() => NotificationScreen(isBack: true));
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 48.w,
              height: 48.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(
                  color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder.withValues(alpha: 0.5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColor.cShadow,
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 24.sp,
                color: isDark ? Colors.white : AppColor.themeNavyBlueColor,
              ),
            ),
            if (notificationController.unreadCount.value > 0)
              PositionedDirectional(
                end: -4,
                top: -4,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                  decoration: BoxDecoration(
                    color: AppColor.cRed,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? DarkThemeColor.cBackGround : AppColor.cLight,
                      width: 2,
                    ),
                  ),
                  constraints: BoxConstraints(
                    minWidth: 20.w,
                    minHeight: 20.w,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    notificationController.unreadCount.value > 99
                        ? '99+'
                        : notificationController.unreadCount.value.toString(),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      )),
    ],
  );
}

Widget buildProfileTitle(BuildContext context,{String? profileImage, String? name, String? task, Function(dynamic)? onValue}) {
      final isDark = Theme.of(context).brightness == Brightness.dark;;
  return GestureDetector(
    onTap: () {
      Get.to(() => ProfileScreen(
        name: name!,
        profileImg: profileImage!,
      ))!
          .then(onValue!);
    },
    child: Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            AppColor.themeNavyBlueColor,
            isDark ? AppColor.cBackGround : AppColor.blueColor,
          ],
        ),
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: AppColor.themeNavyBlueColor.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          PositionedDirectional(
            end: -30,
            top: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          PositionedDirectional(
            end: 60,
            bottom: -50,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColor.themeGreenColor.withValues(alpha: 0.18),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
            child: Row(
              children: [
                Hero(
                  tag: "123",
                  child: Container(
                    padding: EdgeInsets.all(3.w),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppColor.themeGreenColor,
                          Colors.white.withValues(alpha: 0.6),
                        ],
                      ),
                    ),
                    child: Container(
                      padding: EdgeInsets.all(2.w),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColor.themeNavyBlueColor,
                      ),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColor.themeGreenColor,
                        child: ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: getImageUrl(profileImage),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                            // البديل محلي، بلا طلب لطرف ثالث. See
                            // profile_screen.dart for the full reason.
                            errorWidget: (context, url, error) {
                              return const Icon(
                                Icons.person,
                                size: 30,
                                color: Colors.white,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                horizontalSpace(14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Welcome back".tr,
                        style: pRegular12.copyWith(color: Colors.white.withValues(alpha: 0.75)),
                      ),
                      verticalSpace(4),
                      Text(
                        "$name",
                        style: pBold18.copyWith(color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                horizontalSpace(8),
                Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14.sp,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget qrCodeWidget(BuildContext context,{String? qrString, String? title}) {
      final isDark = Theme.of(context).brightness == Brightness.dark;;
  return Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite,
      border: Border.all(color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder.withValues(alpha: 0.5)),
      borderRadius: BorderRadius.circular(22.r),
      boxShadow: [
        BoxShadow(
          color: AppColor.cShadow,
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    padding: EdgeInsets.all(14.w),
    child: Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: AppColor.themeGreenColor.withValues(alpha: 0.35), width: 1.5),
          ),
          child: CustomPaint(
            size: Size.square(64),
            painter: QrPainter(
              data: qrString!,
              version: QrVersions.auto,
              eyeStyle: QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: AppColor.themeNavyBlueColor,
              ),
              dataModuleStyle: QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: AppColor.themeNavyBlueColor,
              ),
              gapless: true,
            ),
          ),
        ),
        horizontalSpace(14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  assetSvdImageWidget(
                    image: DefaultImages.qrCodeIcn,
                    height: 14,
                    colorFilter: ColorFilter.mode(AppColor.themeGreenColor, BlendMode.srcIn),
                  ),
                  horizontalSpace(6),
                  Text(
                    "QR Code".tr,
                    style: pMedium12.copyWith(color: isDark ? Colors.white60 : AppColor.cDarkGreyFont),
                  ),
                ],
              ),
              verticalSpace(4),
              Text(
                (title == null || title.isEmpty) ? "My Store".tr : title,
                style: pSemiBold16.copyWith(color: isDark ? Colors.white : AppColor.cLabel),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              verticalSpace(10),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: qrString));
                  AppLog.d('copied');
                },
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColor.themeNavyBlueColor,
                        isDark ? AppColor.cBackGround : AppColor.blueColor,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      assetSvdImageWidget(
                        image: DefaultImages.copyIcn,
                        height: 12,
                        colorFilter: ColorFilter.mode(AppColor.cWhite, BlendMode.srcIn),
                      ),
                      horizontalSpace(8),
                      Text(
                        'Copy Me Quickly'.tr,
                        style: pMedium10.copyWith(color: AppColor.cWhite),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A dashboard figure tile.
///
/// P2-07-9 + P2-07-13. [permitted] is NOT cosmetic. Every caller used to pass
/// `dashboardData?.products?.toString() ?? "0"`, so a figure the server WITHHELD from a limited
/// employee rendered as a confident `0` — a store with hidden orders read as a store with none.
/// That is wrong information, which is worse than withheld information. When the principal may
/// not see the figure the tile shows a long dash and tells a screen reader why, instead of
/// inventing a zero.
Widget totalProductWidget(BuildContext context,{
  String? image,
  String? title,
  String? subTitle,
  String? total,
  Color? accentColor,
  bool permitted = true,
  String? period,
  FigureNote? note,
}) {
      final isDark = Theme.of(context).brightness == Brightness.dark;;
  final Color accent = accentColor ?? AppColor.themeGreenColor;
  // U+2014, not "0" and not an empty string: an empty tile reads as a rendering failure.
  final String shown = permitted ? (total ?? '0') : '\u2014';

  // `P05-MKT-ANA`(f). THE SERVER'S PERIOD WINS, AND THAT IS THE POINT OF THE CLAUSE.
  //
  // Every caller used to pass a HARDCODED client translation key here, and for the products tile
  // that key is `stat_period_in_this_store` -- "in this store" / "في هذا المتجر" -- while the
  // server's authoritative note for the same figure reads "as it stands now". Those are not two
  // wordings of one claim: one is about SCOPE and one is about TIME, and the server's is the one
  // the web dashboard prints and the one `ReportFigureNote` defines. A merchant holding the phone
  // beside the web admin read two different period labels over the same number.
  //
  // The client string stays as the FALLBACK rather than being deleted, because an older backend
  // sends no `figure_notes` at all and a blank period line is a regression against the state this
  // tile was already in.
  final FigureNote figureNote = note ?? FigureNote.none;
  final String? shownPeriod =
      figureNote.hasPeriod ? figureNote.period : period;
  final Widget? noteButton = permitted
      ? figureNoteButton(
          context,
          note: figureNote,
          figureLabel: '${title ?? ''} ${subTitle ?? ''}'.trim(),
        )
      // NOT OFFERED FOR A WITHHELD FIGURE. The tile shows a dash because the server omitted the
      // figure for want of a permission; a note describing what that figure WOULD have counted
      // tells a limited employee which figures exist, which is the disclosure
      // `DashboardFigureNotes::forServedFigures()` avoids on the server side for the same reason.
      : null;
  return Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite,
      borderRadius: BorderRadius.circular(20.r),
      border: Border.all(color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder.withValues(alpha: 0.5)),
      boxShadow: [
        BoxShadow(
          color: AppColor.cShadow,
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Stack(
      children: [
        PositionedDirectional(
          end: -18,
          top: -18,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.08),
            ),
          ),
        ),
        // AFTER the decorative circle, so it paints on top of it, and `PositionedDirectional` so
        // Arabic mirrors it. `end: 0` rather than a negative inset: the circle may bleed off the
        // card, a tap target may not.
        if (noteButton != null)
          PositionedDirectional(
            end: 0,
            top: 0,
            child: noteButton,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(12.w, 14.h, 12.w, 14.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: assetSvdImageWidget(
                  image: image,
                  height: 18,
                  colorFilter: ColorFilter.mode(accent, BlendMode.srcIn),
                ),
              ),
              verticalSpace(14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  shown,
                  style: pBold24.copyWith(
                    fontSize: 22,
                    height: 1.1,
                    // Dimmed when withheld so the dash does not read as a real, emphatic figure.
                    color: permitted
                        ? (isDark ? Colors.white : AppColor.cLabel)
                        : (isDark ? Colors.white54 : AppColor.cDarkGreyFont),
                  ),
                ),
              ),
              verticalSpace(4),
              // ONE merged label per tile. Read separately a screen reader says "—", then
              // "Total Orders", and the merchant learns nothing about why the figure is a dash;
              // merged, it reads "Total Orders, all time, you do not have permission...".
              //
              // P2-07-9. [period] states WHAT WINDOW the figure covers, which is the web
              // dashboard's established pattern — `<x-ss.stat :period="__('all time')">` in
              // resources/views/dashboard/overview.blade.php. A bare number on a dashboard is
              // ambiguous: "17 orders" could be today's or the store's lifetime, and the
              // merchant cannot tell which decision it supports.
              Semantics(
                  // excludeSemantics, not MergeSemantics. A `Semantics(label:)` wrapping text
                  // COMBINES with its children rather than replacing them, so the reader got
                  // "Total Orders, all time" and then "Total Orders" and "all time" again as
                  // separate fragments. Measured: the exact-label assertion found nothing until
                  // the children were excluded.
                  excludeSemantics: true,
                  label: <String>[
                    '${title!} ${subTitle!}',
                    if (shownPeriod != null && shownPeriod.isNotEmpty) shownPeriod,
                    if (!permitted) 'action_not_permitted'.tr,
                    // `P05-MKT-ANA`(f). The basis, the flag and the caveats join the ONE merged
                    // label rather than becoming a second focus stop beside the figure --
                    // `Semantics(label:)` COMBINES with its children, so a labelled sibling is
                    // read twice, which is the defect this file already records fixing with
                    // `excludeSemantics`. A sighted merchant taps the affordance for the same
                    // sentences; a screen-reader user hears them without having to find it.
                    if (permitted) ...figureNoteSemanticsFragments(figureNote),
                  ].join(', '),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        // No `!` here: the label list above already dereferenced both, which
                        // promotes them for the rest of the expression, so a second `!` is dead
                        // code the analyser reports as a warning.
                        "$title $subTitle",
                        style: pSemiBold12.copyWith(color: isDark ? Colors.white70 : AppColor.cDarkGreyFont),
                        // TWO LINES, NOT ONE. Three tiles share a 360 pt row, so each label gets
                        // about 105 pt — and at one line EVERY Arabic label and two of the three
                        // English ones ran out of room and rendered an ellipsis. Measured with
                        // `RenderParagraph.didExceedMaxLines`, not read off the source:
                        // `test/ui/dashboard_tile_label_fit_test.dart`.
                        //
                        // "الإجمالي الطـ" is not a word, and the three numbers sit side by side
                        // with nothing legible to tell them apart. The FIGURE above each tile is
                        // already inside a `FittedBox(scaleDown)` and always fits; this is the
                        // label's equivalent. The tile has no fixed height, so a second line
                        // costs a few points and nothing else — and it keeps the font size,
                        // which shrinking the text would not.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (shownPeriod != null && shownPeriod.isNotEmpty)
                        Text(
                          shownPeriod,
                          style: pSemiBold12.copyWith(
                            fontSize: 9.5,
                            color: isDark ? Colors.white54 : AppColor.cDarkGreyFont,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              verticalSpace(8),
              Container(
                height: 3,
                width: 26.w,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ChartData {
  ChartData(this.x, this.desktop, this.mobile);

  final String x;
  final num desktop;
  final num mobile;
}

Widget slidableActionWidget({Function()? onTap, String? image, String? title, Color? color}) {
  return Expanded(
    flex: 1,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(color: color ?? AppColor.themeGreenColor, borderRadius: BorderRadius.horizontal(right: Radius.circular(16))),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            assetSvdImageWidget(
              image: image,
            ),
            verticalSpace(8),
            Text(
              title!,
              style: pRegular14.copyWith(color: AppColor.cWhite),
            ),
          ],
        ),
      ),
    ),
  );
}
onShare({required String link}) {
  Share.share(link, subject: 'Store Syria', sharePositionOrigin: Rect.largest);
}
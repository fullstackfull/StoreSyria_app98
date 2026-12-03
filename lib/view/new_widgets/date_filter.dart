import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/helper.dart';
import 'package:store_go_app/utils/plural.dart';

Future<DateTimeRange?> showDateRangeBottomSheet({
  required BuildContext context,
  DateTimeRange? initialRange,
  VoidCallback? onReset,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final cardColor =
  isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;
  final textColor =
  isDark ? DarkThemeColor.cText : AppColor.cText;
  final accent = AppColor.themeNavyBlueColor;

  return await showModalBottomSheet<DateTimeRange>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      DateTime tempStart =
          initialRange?.start ??
              DateTime.now().subtract(const Duration(days: 30));

      DateTime tempEnd =
          initialRange?.end ?? DateTime.now();

      return StatefulBuilder(
        builder: (context, setState) {
          return Container(
            padding: EdgeInsets.only(
              left: 20.w,
              right: 20.w,
              top: 24.h,
              bottom:
              MediaQuery.of(context).viewPadding.bottom + 20.h,
            ),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(24.r),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                ),

                SizedBox(height: 20.h),

                // THE SHEET'S NAME, AND THE ONLY SENTENCE ON IT THAT SAYS WHAT IT IS FOR.
                // A modal sheet is a route of its own, so a screen-reader user arrives with no
                // context but what the sheet carries; `header: true` is what makes this
                // reachable by the "next heading" gesture instead of by swiping through the
                // drag handle first.
                Semantics(
                  header: true,
                  child: Text(
                  'date_filter.select_range'.tr,
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                  ),
                ),

                SizedBox(height: 20.h),

                Row(
                  children: [
                    Expanded(
                      child: _DatePickerField(
                        label: 'date_filter.from'.tr,
                        date: tempStart,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: tempStart,
                            firstDate: DateTime(2020),
                            lastDate: tempEnd,
                          );

                          if (picked != null) {
                            setState(() {
                              tempStart = picked;
                            });
                          }
                        },
                      ),
                    ),

                    SizedBox(width: 12.w),

                    Expanded(
                      child: _DatePickerField(
                        label: 'date_filter.to'.tr,
                        date: tempEnd,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: tempEnd,
                            firstDate: tempStart,
                            lastDate: DateTime.now(),
                          );

                          if (picked != null) {
                            setState(() {
                              tempEnd = picked;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 24.h),

                // Reset
                if (initialRange != null)
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        onReset?.call();
                      },
                      icon: Icon(
                        Icons.refresh,
                        size: 18.sp,
                        color: AppColor.cRedText,
                      ),
                      label: Text(
                        'reset'.tr,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColor.cRedText,
                        ),
                      ),
                    ),
                  ),

                if (initialRange != null)
                  SizedBox(height: 8.h),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            vertical: 14.h,
                          ),
                          side: BorderSide(
                            color: accent.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          'common.cancel'.tr,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ),

                    SizedBox(width: 12.w),

                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(
                            ctx,
                            DateTimeRange(
                              start: tempStart,
                              end: tempEnd,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          padding: EdgeInsets.symmetric(
                            vertical: 14.h,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          'common.apply'.tr,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;
    final textColor = isDark ? DarkThemeColor.cText : AppColor.cText;
    final subTextColor = isDark ? DarkThemeColor.cSecondaryText : AppColor.cFont;
    final borderColor = isDark ? DarkThemeColor.cBorder : AppColor.cBorder;

    /// IT LOOKS LIKE A LABELLED VALUE AND IT IS A BUTTON. The two fields read "From" over a
    /// date and "To" over a date, so a screen reader announced two pieces of text -- nothing
    /// said either one could be opened, and the date picker behind them is the only way to
    /// change the range. `button: true` is the whole repair; the name already comes from the
    /// label and the date the field paints.
    return Semantics(
      button: true,
      child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: borderColor.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
                color: subTextColor,
              ),
            ),
            SizedBox(height: 4.h),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14.sp,
                  color: AppColor.themeNavyBlueColor,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    dateFormatted(
                      date: date.toString(),
                      formatType: formatForDateTime(FormatType.date),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

Widget sectionHeaderWithFilterWidget({
  required BuildContext context,
  required String title,
  required bool isFilter,
  required int num,
  required String filterLabel,
  VoidCallback? onFilterTap,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final subColor = isDark ? const Color(0xFFA9B8D0) : const Color(0xFF8A8F98);
  final accent = AppColor.themeNavyBlueColor;

  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // THE LIST'S OWN HEADING, on the orders screen and the products screen.
                    // Both screens take their screen title from `simpleAppBar`; this is the
                    // heading of the list BELOW it, which is what a merchant is actually
                    // looking at.
                    Semantics(
                      header: true,
                      child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17.sp,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.3,
                        color: accent,
                      ),
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      // P06-WS8-I18N. Was `'$num ${'items'.tr}'`, which printed the bare
                      // Arabic SINGULAR at every count: `3 عنصر`, `2 عنصر`. Arabic takes the
                      // dual for 2 and the plural of paucity for 3-10. See utils/plural.dart.
                      itemCountLabel(num),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.sp,
                        height: 1.2,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      if (isFilter) ...[
        SizedBox(width: 8.w),
        // It paints a calendar glyph and the current range, so it HAS a name -- what it
        // lacked was anything saying it could be pressed to change that range.
        Semantics(
          button: true,
          child: GestureDetector(
          onTap: onFilterTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30.r),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_outlined, size: 14.sp, color: accent),
                SizedBox(width: 6.w),
                Flexible(
                  child: Text(
                    filterLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ],
    ],
  );
}
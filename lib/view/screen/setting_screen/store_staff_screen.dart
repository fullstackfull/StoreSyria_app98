import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/staff_controller.dart';
import '../../../core/model/staff_member_model.dart';
import '../../../utils/colors.dart';
import '../../../utils/text_style.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `STAFF-001` — THE MERCHANT'S TEAM, READ-ONLY. The admin-app twin of the web `users` roster.
/// =================================================================================================
///
/// Lists the colleagues on this store's team with their role names and status. READ ONLY: inviting,
/// editing and enabling a login stay on the web, which is the more sensitive surface — so this
/// screen shows WHO is on the team and WHAT each may do, and no write control. NO contact detail is
/// shown (the door sends none). RTL/LTR follows the ambient direction; light/dark read from
/// `Theme.of(context).brightness`.
class StoreStaffScreen extends StatefulWidget {
  const StoreStaffScreen({super.key});

  @override
  State<StoreStaffScreen> createState() => _StoreStaffScreenState();
}

class _StoreStaffScreenState extends State<StoreStaffScreen> {
  late final StaffController controller = Get.put(StaffController(), tag: 'store-staff');

  @override
  void dispose() {
    Get.delete<StaffController>(tag: 'store-staff');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryText = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Scaffold(
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: AppBar(
        backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Semantics(
          header: true,
          child: Text(
            'store_staff_title'.tr,
            style: pSemiBold18.copyWith(color: primaryText),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value && !controller.hasData) {
            return ShimmerList(
              trailing: true,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          if (controller.errorMessage.value.isNotEmpty && !controller.hasData) {
            return ErrorState(
              key: const Key('store-staff-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final StaffRoster roster = controller.roster.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: roster.staff.isEmpty
                ? _emptyState(context)
                : ListView.separated(
                    key: const Key('store-staff-list'),
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
                    itemCount: roster.staff.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (BuildContext context, int i) =>
                        _staffCard(roster.staff[i], isDark, primaryText),
                  ),
          );
        }),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      children: <Widget>[
        SizedBox(
          height: MediaQuery.of(context).size.height * .55,
          child: Center(
            child: EmptyState(message: 'store_staff_empty'.tr, icon: Icons.group_outlined),
          ),
        ),
      ],
    );
  }

  Widget _staffCard(StaffMember member, bool isDark, Color primaryText) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder),
      ),
      padding: EdgeInsets.all(12.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        member.name.isEmpty ? '#${member.id}' : member.name,
                        style: pSemiBold14.copyWith(color: primaryText),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (member.isSelf) ...<Widget>[
                      SizedBox(width: 6.w),
                      Text('store_staff_you'.tr, style: pRegular12.copyWith(color: subtle)),
                    ],
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              _statusBadge(member, isDark),
            ],
          ),
          SizedBox(height: 8.h),
          if (member.roles.isEmpty)
            Text('store_staff_no_role'.tr, style: pRegular12.copyWith(color: subtle))
          else
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: member.roles.map((r) => _roleChip(r, isDark, primaryText)).toList(),
            ),
          if (!member.loginEnabled) ...<Widget>[
            SizedBox(height: 8.h),
            Row(
              children: <Widget>[
                Icon(Icons.block, size: 12.r, color: subtle),
                SizedBox(width: 4.w),
                Text('store_staff_login_off'.tr, style: pRegular12.copyWith(color: subtle)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _roleChip(String role, bool isDark, Color primaryText) {
    final Color tone = isDark ? DarkThemeColor.cPrimary : AppColor.themeNavyBlueColor;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Text(role, style: pRegular12.copyWith(color: tone)),
    );
  }

  /// Active vs inactive, worded in the app's own language (the server sends a flag, not a label).
  Widget _statusBadge(StaffMember member, bool isDark) {
    final bool active = member.isActive;
    final Color tone = active
        ? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor)
        : AppColor.cRed;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Text(
        active ? 'store_staff_active'.tr : 'store_staff_inactive'.tr,
        style: pSemiBold12.copyWith(color: tone),
      ),
    );
  }
}

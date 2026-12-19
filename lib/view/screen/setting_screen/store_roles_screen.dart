import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/store_role_controller.dart';
import '../../../core/model/store_role_model.dart';
import '../../../utils/colors.dart';
import '../../../utils/text_style.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `ROLE-001` — ROLES & PERMISSIONS, READ-ONLY. The companion to "My team".
/// =================================================================================================
///
/// Lists the tenant's roles, each with the permission names it grants, so a merchant can see what a
/// role on the team screen actually permits. READ ONLY: creating and editing a role stay on the web.
/// The `super admin` role is never returned by the door, so it never appears here. RTL/LTR follows
/// the ambient direction; light/dark read from `Theme.of(context).brightness`.
class StoreRolesScreen extends StatefulWidget {
  const StoreRolesScreen({super.key});

  @override
  State<StoreRolesScreen> createState() => _StoreRolesScreenState();
}

class _StoreRolesScreenState extends State<StoreRolesScreen> {
  late final StoreRoleController controller = Get.put(StoreRoleController(), tag: 'store-roles');

  @override
  void dispose() {
    Get.delete<StoreRoleController>(tag: 'store-roles');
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
            'store_roles_title'.tr,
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
              key: const Key('store-roles-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final StoreRoleList roster = controller.roster.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: roster.roles.isEmpty
                ? _emptyState(context)
                : ListView.separated(
                    key: const Key('store-roles-list'),
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
                    itemCount: roster.roles.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (BuildContext context, int i) =>
                        _roleCard(roster.roles[i], isDark, primaryText),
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
            child: EmptyState(message: 'store_roles_empty'.tr, icon: Icons.shield_outlined),
          ),
        ),
      ],
    );
  }

  Widget _roleCard(StoreRole role, bool isDark, Color primaryText) {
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
            children: <Widget>[
              Expanded(
                child: Text(role.label, style: pSemiBold14.copyWith(color: primaryText)),
              ),
              SizedBox(width: 8.w),
              Text(
                '${role.permissionCount}',
                style: pSemiBold12.copyWith(color: subtle),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          if (role.permissions.isEmpty)
            Text('store_roles_no_permissions'.tr, style: pRegular12.copyWith(color: subtle))
          else
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: role.permissions.map((p) => _permissionChip(p, isDark, primaryText)).toList(),
            ),
        ],
      ),
    );
  }

  Widget _permissionChip(String permission, bool isDark, Color primaryText) {
    final Color tone = isDark ? DarkThemeColor.cPrimary : AppColor.themeNavyBlueColor;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: tone.withValues(alpha: 0.30)),
      ),
      child: Text(permission, style: pRegular12.copyWith(color: tone)),
    );
  }
}

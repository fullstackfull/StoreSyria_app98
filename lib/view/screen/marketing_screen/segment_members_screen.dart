import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/controller/marketing_controller/segment_members_controller.dart';
import '../../../core/model/customer_model.dart';
import '../../../core/model/segment_member_model.dart';
import '../../../utils/colors.dart';
import '../../../utils/text_style.dart';
import '../../new_widgets/customer_picker_bottom_sheet.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `MKT-004` — CURATE A STATIC SEGMENT'S MEMBERS from the phone: list who is in it, add a customer
/// (chosen through the shared customer picker) and remove one.
/// =================================================================================================
///
/// Reached from the membership-tier screen for a STATIC segment only (a dynamic one's membership is
/// its rule, which the server refuses to hand-edit). The admin-API doors
/// (`GET`/`POST customer-segments/{id}/members`, `DELETE .../{customer}`) resolve the store from the
/// principal, so this screen sends no store id; a member row carries id + name only — no e-mail, no
/// money. A refused add/remove keeps the list as it was and surfaces the server's own sentence.
///
/// COLLECTION STATES, kept apart: a loading skeleton, a readable empty state ("no members yet"), and
/// an error-with-retry when the read failed — telling a merchant the segment is empty when the
/// request failed would have them add a duplicate. RTL/LTR follows the ambient direction; light/dark
/// read from `Theme.of(context).brightness`.
class SegmentMembersScreen extends StatefulWidget {
  const SegmentMembersScreen({super.key, required this.segmentId, required this.segmentName});

  final int segmentId;
  final String segmentName;

  @override
  State<SegmentMembersScreen> createState() => _SegmentMembersScreenState();
}

class _SegmentMembersScreenState extends State<SegmentMembersScreen> {
  late final SegmentMembersController controller = Get.put(
    SegmentMembersController(segmentId: widget.segmentId),
    tag: 'segment-members-${widget.segmentId}',
  );

  @override
  void dispose() {
    Get.delete<SegmentMembersController>(tag: 'segment-members-${widget.segmentId}');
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
            widget.segmentName.isEmpty ? 'segment_members_title'.tr : widget.segmentName,
            style: pSemiBold18.copyWith(color: primaryText),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('segment-members-add-open'),
            tooltip: 'segment_members_add'.tr,
            onPressed: _addMember,
            icon: Icon(Icons.person_add_alt_1_outlined, color: primaryText),
          ),
        ],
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
              key: const Key('segment-members-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final SegmentMembersPage page = controller.page.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: page.members.isEmpty
                ? _emptyState(context)
                : ListView.separated(
                    key: const Key('segment-members-list'),
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
                    itemCount: page.members.length,
                    separatorBuilder: (_, __) => SizedBox(height: 8.h),
                    itemBuilder: (BuildContext context, int i) => _memberCard(page.members[i], isDark, primaryText),
                  ),
          );
        }),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    // Bounded, because EmptyState builds a CustomScrollView — the membership-tier screen solves the
    // viewport-in-viewport the same way.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      children: <Widget>[
        SizedBox(
          height: MediaQuery.of(context).size.height * .55,
          child: Center(
            child: EmptyState(
              message: 'segment_members_empty'.tr,
              icon: Icons.group_outlined,
            ),
          ),
        ),
      ],
    );
  }

  Widget _memberCard(SegmentMember member, bool isDark, Color primaryText) {
    final bool busy = controller.busyCustomerId.value == member.id;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder),
      ),
      child: ListTile(
        contentPadding: EdgeInsetsDirectional.only(start: 14.w, end: 6.w),
        title: Text(
          member.name.isEmpty ? '#${member.id}' : member.name,
          style: pSemiBold14.copyWith(color: primaryText),
        ),
        trailing: busy
            ? SizedBox(
                width: 18.r,
                height: 18.r,
                child: const CircularProgressIndicator(strokeWidth: 2),
              )
            : IconButton(
                key: Key('segment-member-remove-${member.id}'),
                tooltip: 'segment_members_remove'.tr,
                icon: Icon(Icons.person_remove_outlined, color: AppColor.cRed, size: 20.r),
                onPressed: () => _removeMember(member),
              ),
      ),
    );
  }

  Future<void> _addMember() async {
    final CustomerData? picked = await CustomerPickerBottomSheet.show(context);

    if (picked == null || picked.id == null || !mounted) {
      return;
    }

    final bool ok = await controller.addMember(picked.id!);

    if (!mounted || ok) {
      return;
    }

    _showWriteError();
  }

  Future<void> _removeMember(SegmentMember member) async {
    final bool ok = await controller.removeMember(member.id);

    if (!mounted || ok) {
      return;
    }

    _showWriteError();
  }

  void _showWriteError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          controller.writeError.value.isEmpty
              ? 'segment_member_add_failed'.tr
              : controller.writeError.value,
        ),
      ),
    );
  }
}

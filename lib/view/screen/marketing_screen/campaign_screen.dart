import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/controller/marketing_controller/campaign_controller.dart';
import '../../../core/model/campaign_model.dart';
import '../../../utils/colors.dart';
import '../../../utils/text_style.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `MKT-camp` — THE MERCHANT'S MARKETING CAMPAIGNS, READ-ONLY. The admin-app twin of the web
/// campaigns screen, the sibling of the loyalty/referral screens.
/// =================================================================================================
///
/// Lists the store's campaigns with their status and the counts a send decided. READ ONLY: the app
/// does not compose, schedule, send or cancel — sending is consent-gated and stays on the web — so
/// this screen shows the state and no write control. NO message body is read; the server sends only
/// name, subject, status and counts.
///
/// THREE EMPTY-ISH STATES, kept apart: the request FAILED (error-with-retry, never a false "no
/// campaigns"); the feature is NOT AVAILABLE on this store (a notice saying so); and the store simply
/// has NO campaigns yet (the ordinary empty state). RTL/LTR follows the ambient direction; light/dark
/// read from `Theme.of(context).brightness`.
class CampaignScreen extends StatefulWidget {
  const CampaignScreen({super.key});

  @override
  State<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends State<CampaignScreen> {
  late final CampaignController controller = Get.put(CampaignController(), tag: 'campaigns');

  @override
  void dispose() {
    Get.delete<CampaignController>(tag: 'campaigns');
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
            'campaigns_title'.tr,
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
              key: const Key('campaigns-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final CampaignPage page = controller.page.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: (!page.available || page.campaigns.isEmpty)
                ? _emptyState(context, page, isDark, primaryText)
                : ListView.separated(
                    key: const Key('campaigns-list'),
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
                    itemCount: page.campaigns.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (BuildContext context, int i) =>
                        _campaignCard(page.campaigns[i], isDark, primaryText),
                  ),
          );
        }),
      ),
    );
  }

  Widget _emptyState(BuildContext context, CampaignPage page, bool isDark, Color primaryText) {
    // "Not available" is a different fact from "no campaigns yet": say which.
    final String message = page.available ? 'campaigns_empty'.tr : 'campaigns_unavailable'.tr;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      children: <Widget>[
        SizedBox(
          height: MediaQuery.of(context).size.height * .55,
          child: Center(
            child: EmptyState(message: message, icon: Icons.campaign_outlined),
          ),
        ),
      ],
    );
  }

  Widget _campaignCard(Campaign campaign, bool isDark, Color primaryText) {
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
                child: Text(
                  campaign.name.isEmpty ? '#${campaign.id}' : campaign.name,
                  style: pSemiBold14.copyWith(color: primaryText),
                ),
              ),
              SizedBox(width: 8.w),
              _statusBadge(campaign, isDark),
            ],
          ),
          if (campaign.subject.isNotEmpty) ...<Widget>[
            SizedBox(height: 4.h),
            Text(campaign.subject, style: pRegular12.copyWith(color: subtle)),
          ],
          if (campaign.segmentName != null) ...<Widget>[
            SizedBox(height: 6.h),
            _line('campaigns_audience'.tr, campaign.segmentName!, subtle, primaryText),
          ],
          SizedBox(height: 6.h),
          // The counts a send decided — integers, not money.
          Wrap(
            spacing: 10.w,
            runSpacing: 6.h,
            children: <Widget>[
              _countChip('campaigns_sent'.tr, campaign.sentCount, isDark, primaryText),
              _countChip('campaigns_eligible'.tr, campaign.eligibleCount, isDark, primaryText),
              _countChip('campaigns_excluded'.tr, campaign.excludedCount, isDark, primaryText),
              if (campaign.failedCount > 0)
                _countChip('campaigns_failed_count'.tr, campaign.failedCount, isDark, primaryText),
            ],
          ),
        ],
      ),
    );
  }

  /// The status label, badged in the server's own tone. The app translates from the machine key, so
  /// a server rename of the English label does not change what the merchant reads.
  Widget _statusBadge(Campaign campaign, bool isDark) {
    final Color tone;
    switch (campaign.statusTone) {
      case 'success':
        tone = isDark ? DarkThemeColor.cPrimary : AppColor.blueColor;
        break;
      case 'warning':
        tone = AppColor.cRed;
        break;
      default:
        tone = isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont;
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Text(_statusLabel(campaign), style: pSemiBold12.copyWith(color: tone)),
    );
  }

  /// The app's own translated status label, from the machine key through a switch of LITERAL `.tr`
  /// calls (never a computed-key `.tr`, which the dynamic-call census forbids). Falls back to the
  /// server's English label, then the raw key, for a status this app does not yet know.
  String _statusLabel(Campaign campaign) {
    switch (campaign.status) {
      case 'draft':
        return 'campaign_status_draft'.tr;
      case 'scheduled':
        return 'campaign_status_scheduled'.tr;
      case 'sending':
        return 'campaign_status_sending'.tr;
      case 'sent':
        return 'campaign_status_sent'.tr;
      case 'cancelled':
        return 'campaign_status_cancelled'.tr;
      default:
        return campaign.statusLabel.isEmpty ? campaign.status : campaign.statusLabel;
    }
  }

  Widget _line(String label, String value, Color subtle, Color primaryText) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('$label ', style: pRegular12.copyWith(color: subtle)),
        Expanded(
          child: Text(value, style: pRegular12.copyWith(color: primaryText), textAlign: TextAlign.end),
        ),
      ],
    );
  }

  Widget _countChip(String label, int value, bool isDark, Color primaryText) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    return Text('$label: $value', style: pRegular12.copyWith(color: subtle));
  }
}

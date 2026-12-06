import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/colors.dart';
import '../../../core/controller/plan/my_plan_controller.dart';
import '../../../core/model/my_plan_model.dart';
import '../../new_widgets/my_plan_widget.dart';
import '../../new_widgets/shimmer.dart';
import '../../widget/common_appbar_widget.dart';
import '../../widget/error_empty_state.dart';

class MyPlanScreen extends StatefulWidget {
  const MyPlanScreen({super.key});

  @override
  State<MyPlanScreen> createState() => _MyPlanScreenState();
}

class _MyPlanScreenState extends State<MyPlanScreen> {
  final PlanController controller = Get.put(PlanController());

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.getMyPlanData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme
            .of(context)
            .brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
      isDark ? const Color(0xFF0F1A2E) : AppColor.cLight,
      appBar: simpleAppBar(
        title: 'MyPlan'.tr,
        label: null,
        onNewLabelTap: () {},
        isBack: true,
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value &&
              controller.currentPlanResponse == null) {
            return const ShimmerDetails(sections: 4, rowsPerSection: 4);
          }

          if (controller.errorMessage.value.isNotEmpty &&
              controller.currentPlanResponse == null) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.getMyPlanData,
            );
          }

          final response = controller.currentPlanResponse;

          if (response == null) {
            return EmptyState(
              message: 'no_MyPlan_found'.tr,
              icon: Icons.diamond_outlined,
            );
          }

          final plan = response.data.currentPlan;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            onRefresh: controller.getMyPlanData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                20.w,
                20.h,
                20.w,
                30.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MyPlanCard(
                    context: context,
                    isDark: isDark,
                    plan: plan,
                    storeId: response.data.storeId,
                  ),

                  SizedBox(height: 24.h),

                  sectionTitle(
                    title: 'plan_usage'.tr,
                    isDark: isDark,
                  ),

                  SizedBox(height: 12.h),

                  usageCard(
                    title: 'products'.tr,
                    used: plan.limits.products.used,
                    max: plan.limits.products.max,
                    remaining: plan.limits.products.remaining,
                    percentage: plan.limits.products.percentage,
                    icon: Icons.shopping_bag_outlined,
                    isDark: isDark,
                  ),

                  SizedBox(height: 10.h),

                  usageCard(
                    title: 'stores'.tr,
                    used: plan.limits.stores.used,
                    max: plan.limits.stores.max,
                    remaining: plan.limits.stores.remaining,
                    percentage: plan.limits.stores.percentage,
                    icon: Icons.storefront_outlined,
                    isDark: isDark,
                  ),

                  SizedBox(height: 10.h),

                  usageCard(
                    title: 'users'.tr,
                    used: plan.limits.users.used,
                    max: plan.limits.users.max,
                    remaining: plan.limits.users.remaining,
                    percentage: plan.limits.users.percentage,
                    icon: Icons.people_outline,
                    isDark: isDark,
                  ),

                  SizedBox(height: 24.h),

                  sectionTitle(
                    title: 'MyPlan_details'.tr,
                    isDark: isDark,
                  ),

                  SizedBox(height: 12.h),

                  detailsCard(
                    isDark: isDark,
                    children: [
                      detailRow(
                        title: 'price'.tr,
                        value: "${plan.price} ${plan.currency}",
                        icon: Icons.payments_outlined,
                        isDark: isDark,
                      ),
                      divider(isDark),
                      detailRow(
                        title: 'duration'.tr,

                        /// NEVER `plan.durationText`: the server renders it with a bare `__()`
                        /// and the admin API never runs `SetLocate`, so it is English for every
                        /// merchant. See [PlanDuration].
                        value: plan.durationLabel,
                        icon: Icons.schedule_outlined,
                        isDark: isDark,
                      ),
                      divider(isDark),
                      detailRow(
                        title: 'expire_date'.tr,
                        value: plan.planStatus.planExpireDate,
                        icon: Icons.event_outlined,
                        isDark: isDark,
                      ),
                      divider(isDark),
                      detailRow(
                        title: 'status'.tr,
                        /// `D-30`. NEVER `planStatus.status`: that is the server's MACHINE value,
                        /// and `SubscriptionLifecycle` reports nine states beyond the four this
                        /// handler writes today — so this row printed `expiring_soon` to a merchant
                        /// already and was about to print `in_grace`. `PlanStatus.label` resolves
                        /// the known states in the phone's own language and falls back to the
                        /// server's `state_label` sentence for one it has never heard of.
                        value: plan.planStatus.label,
                        icon: Icons.verified_outlined,
                        valueColor: plan.planStatus.isExpired
                            ? const Color(0xFFEF4444)
                            : AppColor.themeGreenColor,
                        isDark: isDark,
                      ),
                    ],
                  ),

                  ..._buildSubscriptionSection(
                    subscription: plan.userSubscription,
                    isDark: isDark,
                  ),

                  SizedBox(height: 24.h),

                  sectionTitle(
                    title: 'features'.tr,
                    isDark: isDark,
                  ),

                  SizedBox(height: 12.h),

                  featuresCard(
                    isDark: isDark,
                    plan: plan,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  /// `SAAS-001` -- THE SUBSCRIPTION'S OWN FACTS: THE TRIAL, AND A PLAN CHANGE NOBODY HAS APPROVED.
  ///
  /// `Api\DashboardController::indexAllPlan()` has sent `user_subscription` since the endpoint
  /// existed and NOTHING in this app displayed it: measured before this section was written,
  /// `userSubscription`, `isTrialPlan`, `trialExpireDate` and `hasRequestedPlan` occurred ZERO
  /// times outside `my_plan_model.dart`. So a merchant on a trial could not see when the trial
  /// ends, and one whose plan-change request was sitting unapproved read a screen that looked
  /// like a settled subscription.
  ///
  /// **ABSENT WHEN THERE IS NOTHING TO SAY**, and the gate is [UserSubscription.visible] -- two
  /// booleans the server computes, never a date the client interprets. An empty card under a
  /// heading is a worse answer than no heading: it reads as a payload that failed to arrive.
  ///
  /// **NO COUNTDOWN AND NO VERDICT ON THE TRIAL.** `trial_expire_date` is formatted server-side
  /// through `User::dateFormat()`, i.e. the site's own `site_date_format` setting, so the app
  /// cannot parse it and cannot tell whether the trial has elapsed -- `users.trial_plan` is not
  /// cleared when it does. The date is printed and nothing is derived from it, which is the same
  /// ruling as the stock-holds tile that was not built: show nothing rather than a figure that
  /// cannot be sourced.
  ///
  /// THE PLAN'S `trial_days` IS DELIBERATELY NOT SHOWN. It is a property of the plan on offer
  /// rather than of this subscription, it tells a merchant already inside a trial nothing they
  /// can act on, and in Arabic a day count needs all six CLDR forms -- a seventh plural family
  /// for a number nobody acts on. The one day-count string this app already has
  /// (`return_window_days_left`) carries a single Arabic form and belongs to another workstream,
  /// so it is neither copied nor rewritten here.
  List<Widget> _buildSubscriptionSection({
    required UserSubscription subscription,
    required bool isDark,
  }) {
    if (!subscription.visible) return const <Widget>[];

    final List<Widget> rows = <Widget>[];

    if (subscription.isTrialPlan) {
      rows.add(
        KeyedSubtree(
          key: const Key('subscription-trial'),
          child: detailRow(
            title: 'trial_ends'.tr,
            value: subscription.trialEndDateLabel,
            icon: Icons.hourglass_bottom_outlined,
            isDark: isDark,
          ),
        ),
      );
    }

    if (subscription.isTrialPlan && subscription.hasRequestedPlan) {
      rows.add(divider(isDark));
    }

    if (subscription.hasRequestedPlan) {
      rows.add(
        KeyedSubtree(
          key: const Key('subscription-requested'),
          child: detailRow(
            title: 'plan_change_requested'.tr,
            value: 'plan_change_awaiting_approval'.tr,
            icon: Icons.pending_actions_outlined,
            isDark: isDark,
          ),
        ),
      );
    }

    return <Widget>[
      SizedBox(height: 24.h),
      KeyedSubtree(
        key: const Key('subscription-section'),
        child: sectionTitle(
          title: 'subscription'.tr,
          isDark: isDark,
        ),
      ),
      SizedBox(height: 12.h),
      detailsCard(isDark: isDark, children: rows),
    ];
  }
}
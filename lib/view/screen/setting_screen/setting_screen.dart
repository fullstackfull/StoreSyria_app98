// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/setting_controller/theme_controller.dart';
import 'package:store_go_app/routes/routes.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/view/screen/marketing_screen/campaign_screen.dart';
import 'package:store_go_app/view/screen/marketing_screen/loyalty_programme_screen.dart';
import 'package:store_go_app/view/screen/marketing_screen/referral_programme_screen.dart';
import 'package:store_go_app/view/screen/marketing_screen/membership_tier_screen.dart';
import 'package:store_go_app/view/screen/marketing_screen/recovery_queue_screen.dart';
import 'package:store_go_app/view/screen/product_screen/backorder_policy_screen.dart';
import 'package:store_go_app/view/screen/app_studio_screen/app_studio_screen.dart';
import 'package:store_go_app/view/screen/product_screen/price_list_screen.dart';
import 'package:store_go_app/view/screen/product_screen/store_market_screen.dart';
import 'package:store_go_app/view/screen/order_screen/sales_channel_screen.dart';
import 'package:store_go_app/view/screen/order_screen/merchant_analytics_screen.dart';
import 'package:store_go_app/view/screen/order_screen/custom_report_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/store_staff_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/store_roles_screen.dart';
import 'package:store_go_app/view/screen/order_screen/tax_rate_screen.dart';
import 'package:store_go_app/view/screen/product_screen/shipping_zone_screen.dart';
import 'package:store_go_app/view/screen/stock_screen/inventory_screen.dart';
import 'package:store_go_app/view/screen/plans/subscription_invoices_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/store_setting_screen.dart';
import 'package:store_go_app/view/widget/app_dialog.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import '../../../core/controller/auth/auth_controller.dart';
import '../../new_widgets/settings_card.dart';
import '../../../core/permissions/merchant_permissions.dart';

class SettingScreen extends StatelessWidget {
  final bool isBack;

  const SettingScreen({
    super.key,
    required this.isBack,
  });

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(
      init: ThemeController(),
      builder: (_) {
        final bool isDark =
            Theme.of(context).brightness == Brightness.dark;

        return Scaffold(
          appBar: simpleAppBar(
              title: "more".tr,
              isBold: true,
              label: null,
              onNewLabelTap: () {}
          ),
          backgroundColor: isDark  ? DarkThemeColor.cBackGround : AppColor.cLight,
          body: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              24,
              14,
              24,
              30,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // P2-07-13 / WS K13. These five cards were shown to every principal, because
                  // the app had no permission model at all -- `adminlogin` returned nothing about
                  // what the employee may do, so a staff member with orders-only access was
                  // offered Analytics, Shipping, Customers, Delivery Men and Coupons, and learned
                  // they could not use them only by tapping one.
                  //
                  // THE GATE IS COSMETIC AND MEANT TO BE. The permission list lives in
                  // unencrypted local storage, so on a rooted device it is attacker-controlled,
                  // and a route can be reached by other means. The control is server-side. This
                  // is here so a limited employee is not offered screens that will refuse them.
                  //
                // `mayOffer`, NOT `may`: a server that has not been updated sends no list, and
                // gating strictly on an empty list would empty this grid for everyone.
                //
                // NOT A `GridView`: see `settingCardRows`. A fixed aspect ratio clipped all five
                // cards by 15 pixels at 320x568.
                ...settingCardRows(<Widget>[
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageStoreAnalytics))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.statisticIcn,
                        title: 'analytics'.tr,
                        subtitle: 'view_store_performance'.tr,
                        function: () {
                          Get.toNamed(AppRoutes.statistics);
                        },
                      ),

                    // `ANA-SUMMARY` — the merchant analytics headline, offered on `Manage Reports`,
                    // the SAME name the web `/analytics` dashboard gates its `index` action on
                    // (operator first, then the tenant owner, then the name). `mayOffer`, not `may`: a
                    // client shipped ahead of its backend receives no permission list, and gating
                    // strictly would hide the screen from merchants against a server that does not gate
                    // them. The server (`ReportAccess::permits`) is the control; this is the courtesy.
                    // READ ONLY, and NO money travels — the payments/profit tiles stay on the web
                    // dashboard pending the owner's deferred financial review.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageReports))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.statisticIcn,
                        title: 'merchant_analytics_title'.tr,
                        subtitle: 'merchant_analytics_subtitle'.tr,
                        function: () {
                          Get.to(() => const MerchantAnalyticsScreen());
                        },
                      ),

                    // `ANA-003` — custom report DEFINITIONS, offered on the SAME seeded `Manage
                    // Reports` name the analytics summary above and the admin-API door gate on
                    // (operator first, then the tenant owner, then the name). A merchant builds and
                    // keeps report definitions here; the figures a definition produces stay on the
                    // web dashboard. `mayOffer`: the server (`ReportAccess::permits`) is the control,
                    // this is the courtesy, so a client ahead of its backend is not locked out. NO
                    // money travels — a definition is metadata.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageReports))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.statisticIcn,
                        title: 'custom_reports_title'.tr,
                        subtitle: 'custom_reports_card_subtitle'.tr,
                        function: () {
                          Get.to(() => const CustomReportScreen());
                        },
                      ),

                    // `STAFF-001` — the merchant's own team, read-only, offered on the seeded
                    // `Manage User` name the web roster and the admin-API door gate on. `mayOffer`:
                    // the server (`StoreStaffApiController`) is the control, this is the courtesy, so
                    // a client ahead of its backend is not locked out, and the server's tenant-owner
                    // limb still admits a type-admin owner whose role predates the name.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageUser))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.userIcn,
                        title: 'store_staff_title'.tr,
                        subtitle: 'store_staff_card_subtitle'.tr,
                        function: () {
                          Get.to(() => const StoreStaffScreen());
                        },
                      ),

                    // `ROLE-001` — the tenant's roles and what each permits, the companion to the
                    // team screen above, offered on the seeded `Manage Role` name. `mayOffer`: the
                    // server (`StoreRoleApiController`) is the control, this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageRole))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.userIcn,
                        title: 'store_roles_title'.tr,
                        subtitle: 'store_roles_card_subtitle'.tr,
                        function: () {
                          Get.to(() => const StoreRolesScreen());
                        },
                      ),

                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageShipping))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.shippingIcn,
                        title: 'shipping'.tr,
                        subtitle: 'manage_shipping'.tr,
                        function: () {
                          Get.toNamed(AppRoutes.shipping);
                        },
                      ),

                    // `SHIP-ZONES(a)` — the store's shipping ZONES, read-only, offered on the SAME
                    // seeded `Manage Shipping Zone` name the web zones screen and the admin-API door
                    // gate on (operator first, then the tenant owner, then the name). Distinct from
                    // the shipping tile above (the per-address `shipping` resource). `mayOffer`: a
                    // client shipped ahead of its backend receives no permission list, and gating
                    // strictly would hide the zones from merchants against a server that does not gate
                    // them. The server is the control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageShippingZone))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.shippingIcn,
                        title: 'shipping_zones_title'.tr,
                        subtitle: 'shipping_zones_subtitle'.tr,
                        function: () {
                          Get.to(() => const ShippingZoneScreen());
                        },
                      ),

                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageCustomer))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.groupImg,
                        title: 'customers'.tr,
                        subtitle: 'manage_customer'.tr,
                        function: () {
                          Get.toNamed(AppRoutes.customers);
                        },
                      ),

                    // `MKT-005` / `GAP-191` -- MEMBERSHIP TIERS, AND THIS IS THE ONLY WAY INTO THEM.
                    //
                    // A membership tier is a CUSTOMER SEGMENT the merchant has published, and this
                    // app had no segment surface at all: measured before the screen was built, the
                    // string `segment` occurred in three files of `lib/` and in none of them as an
                    // identifier. The browser has had the whole feature since `MKT-005` -- publish,
                    // reword, re-rank, withdraw -- so a merchant could put a label on their own
                    // storefront from a laptop and could not read it back from the phone in their
                    // hand.
                    //
                    // IT SITS HERE AND NOT IN THE HEADER OF `customer_screen`, AND THAT WAS A
                    // MEASUREMENT RATHER THAN A PREFERENCE. The first version put a navigation row
                    // above that screen's list; `fixed_header_above_list_shape_test` failed it at
                    // once. `Scaffold` shrinks its body by the keyboard inset and that screen's
                    // header is FIXED above an `Expanded` list, so at 320x568 with a 300dp keyboard
                    // the list had 80.1dp left at text scale 2.0 -- one more row took it under
                    // `kMinInteractiveDimension`, which is a list viewport too short to show a
                    // single tappable row. That file's own note says in terms that "one more
                    // spacer in that header is a measured decision, not a free one". This screen is
                    // a scrolling page of navigation cards with no flexible child, so it has
                    // nothing for a keyboard to squeeze.
                    //
                    // `Manage Customer`, the SAME name the "customers" card above asks, because a
                    // segment lists the same people with the same e-mail addresses -- and both
                    // server doors ask it too, operator first. `mayOffer`, not `may`: a client
                    // shipped ahead of its backend receives no permission list, and gating strictly
                    // would hide tiers from merchants against a server that does not gate them. The
                    // server is the control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageCustomer))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.loyaltyIcn,
                        title: 'membership_tiers'.tr,
                        subtitle: 'membership_tiers_subtitle'.tr,
                        function: () {
                          Get.to(() => const MembershipTierScreen());
                        },
                      ),

                    // `INV-006(b)` — the backorder policy, offered on `Manage Products`, the same
                    // permission the server's read door gates on (operator first, then the tenant
                    // owner, then the name). `mayOffer`, not `may`: a client shipped ahead of its
                    // backend receives no permission list, and gating strictly would hide the policy
                    // from merchants against a server that does not gate them. The server is the
                    // control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageProducts))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.productIcn,
                        title: 'backorder_policy_title'.tr,
                        subtitle: 'backorder_policy_subtitle'.tr,
                        function: () {
                          Get.to(() => const BackorderPolicyScreen());
                        },
                      ),

                    // `AB-04` (Phase 07 App Builder) — the merchant App Studio workspace. NOT wrapped in
                    // a `mayOffer` permission guard, because the door invents no fine-grained permission:
                    // it gates on an authenticated merchant that resolves its OWN store (operators pass),
                    // so any merchant principal reaching this screen can open it, and a principal that
                    // cannot resolve a store sees the server's own `no_store`/`not_authorised` sentence.
                    // The screen configures only; building and downloading the app stays owner-gated.
                    settingCard(
                      isDark: isDark,
                      icon: DefaultImages.productIcn,
                      title: 'app_studio_title'.tr,
                      subtitle: 'app_studio_subtitle'.tr,
                      function: () {
                        Get.to(() => const AppStudioScreen());
                      },
                    ),

                    // `PRICE-002(b)` — the configured price lists (READ-ONLY), offered on `Manage
                    // Products`. The server's read door gates operator first, then the tenant owner,
                    // then `Manage Product` (singular, which `Utility` seeds for NOBODY) — so the
                    // practical reachable principal is the tenant owner, who holds the seeded plural
                    // `Manage Products` the app reports. Offering on that name shows the tile to the
                    // merchant who can open the door; a non-owner staffer who slips through sees the
                    // server's own `not_authorised` sentence, which `mayOffer`'s contract allows. The
                    // server is the control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageProducts))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.productIcn,
                        title: 'price_lists_title'.tr,
                        subtitle: 'price_lists_subtitle'.tr,
                        function: () {
                          Get.to(() => const PriceListScreen());
                        },
                      ),

                    // `PRICE-002(c)` — the store's markets, offered on the SAME `Manage Products`
                    // name as the price-list tile above and for the same reason: the server gates
                    // operator-first, then the tenant owner, then `Manage Product` (singular, seeded
                    // for nobody), so the practical reachable principal is the tenant owner, who
                    // holds the seeded plural the app reports. `mayOffer` shows the tile to the
                    // merchant who can open the door; a non-owner staffer who slips through sees the
                    // server's own `not_authorised`. The server is the control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageProducts))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.productIcn,
                        title: 'store_markets_title'.tr,
                        subtitle: 'store_markets_subtitle'.tr,
                        function: () {
                          Get.to(() => const StoreMarketScreen());
                        },
                      ),

                    // `CHAN-001` — the sales channels, offered on the SAME `Manage Products` name as
                    // the catalogue tiles above and for the same reason: the web twin's
                    // `MerchantChannelAccess` gates operator-first, then the tenant owner, then
                    // `Manage Products`, so the practical reachable principal is the tenant owner, who
                    // holds the seeded plural the app reports. `mayOffer` shows the tile to the merchant
                    // who can open the door; a non-owner staffer who slips through sees the server's own
                    // `not_authorised`. The server is the control; this is the courtesy. The screen is
                    // READ ONLY — every channel write stays on the web panel behind
                    // `OperatorCatalogueWrite`.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageProducts))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.productIcn,
                        title: 'sales_channels_title'.tr,
                        subtitle: 'sales_channels_subtitle'.tr,
                        function: () {
                          Get.to(() => const SalesChannelScreen());
                        },
                      ),

                    // `TAX-RATES` — the store's tax classes and their rates, READ ONLY, offered on
                    // the web tax screen's own `Manage Tax` gate. The server (`TaxRateApiController`)
                    // gates operator first, then the tenant owner, then `Manage Tax`; `mayOffer`
                    // shows the tile to the merchant who can open the door, and a staffer who slips
                    // through sees the server's own `not_authorised`. The server is the control; this
                    // is the courtesy. The screen edits nothing — every tax write stays on the web
                    // panel.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageTax))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.taxIcn,
                        title: 'tax_rates_title'.tr,
                        subtitle: 'tax_rates_subtitle'.tr,
                        function: () {
                          Get.to(() => const TaxRateScreen());
                        },
                      ),

                    // `INV-009` — the stock-levels catalogue, offered on the SAME `Manage Products`
                    // name as the tiles above and for the same reason: the server gates operator
                    // first, then the tenant owner, then `Manage Product` (singular, seeded for
                    // nobody), so the practical reachable principal is the tenant owner, who holds
                    // the seeded plural the app reports. `mayOffer` shows the tile to the merchant
                    // who can open the door; a non-owner staffer who slips through sees the server's
                    // own `not_authorised`. The server is the control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageProducts))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.productIcn,
                        title: 'inventory_title'.tr,
                        subtitle: 'inventory_subtitle'.tr,
                        function: () {
                          Get.to(() => const InventoryScreen());
                        },
                      ),

                    // `MKT-007` — the recovery queue, offered on `Abandon Cart`, the SAME seeded name
                    // the one-click recovery asks and the server gates on (operator first, then the
                    // tenant owner, then the name). `mayOffer`, not `may`: a client shipped ahead of
                    // its backend receives no permission list, and gating strictly would hide the
                    // queue from merchants against a server that does not gate them. The server is the
                    // control; this is the courtesy.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.abandonCart))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.cartIcn,
                        title: 'recovery_queue_title'.tr,
                        subtitle: 'recovery_queue_subtitle'.tr,
                        function: () {
                          Get.to(() => const RecoveryQueueScreen());
                        },
                      ),

                    // `MKT-005(a)` — the FIRST-PARTY loyalty programme (read-only summary), offered on
                    // `Manage Loyalty`, the name the server's door gates on through
                    // `MarketingScreenAccess` (operator or the permission; NO tenant-owner pass, an
                    // owner decision). `mayOffer`, not `may`: a client shipped ahead of its backend
                    // receives no permission list, and gating strictly would hide the screen from
                    // merchants against a server that does not gate them. The server is the control.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageLoyalty))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.loyaltyIcn,
                        title: 'loyalty_programme_title'.tr,
                        subtitle: 'loyalty_programme_subtitle'.tr,
                        function: () {
                          Get.to(() => const LoyaltyProgrammeScreen());
                        },
                      ),

                    // `MKT-005(a)` — the FIRST-PARTY referral programme (read-only summary), the
                    // sibling of the loyalty card. Offered on `Manage Referrals`, the name the
                    // server's door gates on through `MarketingScreenAccess` (operator or the
                    // permission; NO tenant-owner pass). `mayOffer`, not `may`: a client shipped
                    // ahead of its backend receives no permission list, and gating strictly would
                    // hide the screen from merchants against a server that does not gate them. The
                    // server is the control.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageReferrals))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.loyaltyIcn,
                        title: 'referral_programme_title'.tr,
                        subtitle: 'referral_programme_rule_note'.tr,
                        function: () {
                          Get.to(() => const ReferralProgrammeScreen());
                        },
                      ),

                    // `MKT-camp` — the marketing campaigns list (read-only). Offered on
                    // `Manage Campaigns`; `mayOffer`, the server is the control. The app lists
                    // campaigns and their send counts; sending stays on the web (consent-gated).
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageCampaigns))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.loyaltyIcn,
                        title: 'campaigns_title'.tr,
                        subtitle: 'campaigns_subtitle'.tr,
                        function: () {
                          Get.to(() => const CampaignScreen());
                        },
                      ),

                    // SAAS-001 subscription invoices. Offered on `Manage Plan` as a courtesy; the
                    // server is the control. `mayOffer` admits when the app holds no permission list.
                    if (MerchantPermissions.current
                        .mayOffer(Permissions.managePlan))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.invoiceIcn,
                        title: 'subscription_invoices_title'.tr,
                        subtitle: 'subscription_invoices_subtitle'.tr,
                        function: () {
                          Get.to(() => const SubscriptionInvoicesScreen());
                        },
                      ),

                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageDeliveryboy))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.deliveryManIcn,
                        title: 'delivery_men'.tr,
                        subtitle: 'manage_delivery_men'.tr,
                        function: () {
                          Get.toNamed(AppRoutes.deliveryBoys);
                        },
                      ),

                    if (MerchantPermissions.current
                        .mayOffer(Permissions.manageCoupon))
                      settingCard(
                        isDark: isDark,
                        icon: DefaultImages.couponIcn,
                        title: 'coupon'.tr,
                        subtitle: 'manage_coupons'.tr,
                        function: () {
                          Get.toNamed(AppRoutes.coupon);
                        },
                      ),
                ]),

                verticalSpace(28),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? DarkThemeColor.cCardBackground : AppColor.cBackGround,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color : AppColor.cBlack.withValues(alpha: 0.2),
                        offset: const Offset(0, 2),
                        blurRadius: 8,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      settingWidget(
                        icon: DefaultImages.storeIcn,
                        title: 'store_settings'.tr,
                        isDark: isDark,
                        function: () {
                          Get.to(() => StoreSettingScreen());
                        },
                      ),

                      settingWidget(
                        icon: DefaultImages.walletImg,
                        title: 'wallet'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.wallet);
                        }
                         ),

                      settingWidget(
                        icon: DefaultImages.myPlanImg,
                        title: 'my_plan'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.myPlan);
                        }
                         ),

                      // SUPPORT-002. The platform's announcements, and the only
                      // way an app-only merchant can reach them: CTRL-003's
                      // banner is in the web panel's Blade layout.
                      //
                      // NOT A NEW ICON ASSET. `envelope.svg` already ships, is
                      // already the right fill (#172C4E, what `settingWidget`
                      // paints uncoloured) and reads as a message from the
                      // platform. A purpose-drawn megaphone is a cosmetic
                      // follow-up, and inventing one here would be shipping
                      // artwork nobody had rendered.
                      settingWidget(
                        icon: DefaultImages.envelopeIcn,
                        title: 'announcements'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.announcements);
                        },
                      ),


                      // `GAP-1045`. The two merchant surfaces that shipped on
                      // the web with repo A's `admin` route group untouched, so
                      // the only way an app-only merchant could reach either was
                      // to open a desktop browser.
                      //
                      // THEY SIT BESIDE `announcements` BECAUSE THEY ARE THE SAME
                      // FAMILY -- the platform talking to this account -- and
                      // NOT folded into it, because the three answer to three
                      // different publication rules: what is HAPPENING to the
                      // platform, what the PRODUCT now does, and what THIS
                      // ACCOUNT has.
                      //
                      // NO NEW ICON ASSETS, for the reason the announcement
                      // entry above records: these two reuse shipped glyphs that
                      // are already the right fill (#172C4E, what
                      // `settingWidget` paints uncoloured). Purpose-drawn
                      // artwork is a cosmetic follow-up, and inventing one here
                      // would be shipping an asset nobody had rendered.
                      settingWidget(
                        icon: DefaultImages.myPlanImg,
                        title: 'release_notes'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.releaseNotes);
                        },
                      ),

                      settingWidget(
                        icon: DefaultImages.storeIcn,
                        title: 'my_features'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.myFeatures);
                        },
                      ),

                      settingWidget(
                        icon: DefaultImages.settingIcn,
                        title: 'settings'.tr,
                        isDark: isDark,
                        function: () {
                          Get.toNamed(AppRoutes.appSettings);
                        },
                      ),
                      settingWidget(
                        icon: DefaultImages.logoutIcn,
                        title: 'log_out'.tr,
                        isDark: isDark,
                        function: () {
                          AppDialog.showCustomDialog(
                              context: context,
                              message: "logoutConfirm".tr,
                              title: "logout".tr,
                              lottieAsset: "assets/lottie/logout.json",
                              confirmText: "yes".tr,
                              popOnConfirm: false,
                              onConfirm: () async {
                                Get.find<AuthController>().logout();
                              }
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:store_go_app/core/controller/setting_controller/payment_setting_controller/payment_gateway_config_controller.dart';
import 'package:store_go_app/core/model/payment_gateway_config.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/helper.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/screen/product_screen/product_widget.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_button.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';

/// CONFIGURE ONE STORE PAYMENT METHOD -- turn it on, say how it is paid, and (for Stripe) hold the
/// credentials.
///
/// ONE SCREEN FOR THE THREE GATEWAYS, driven by [PaymentGatewayKind]: the fields differ by two
/// boxes and the labels, and three near-identical screens is how one of them stops being
/// maintained.
///
/// EVERY INSET IS DIRECTION-NEUTRAL. The form is read in Arabic (RTL) at least as often as in
/// English, so paddings are `symmetric`/`only(top:/bottom:)`, the one chevron comes from
/// `Icons.chevron_right` rendered inside a `Row` whose `MainAxisAlignment` does the mirroring, and
/// the free-text boxes inherit the ambient `Directionality` rather than forcing one.
class PaymentGatewayConfigScreen extends StatefulWidget {
  const PaymentGatewayConfigScreen({super.key, required this.kind});

  final PaymentGatewayKind kind;

  @override
  State<PaymentGatewayConfigScreen> createState() =>
      _PaymentGatewayConfigScreenState();
}

class _PaymentGatewayConfigScreenState
    extends State<PaymentGatewayConfigScreen> {
  late final PaymentGatewayConfigController controller;

  @override
  void initState() {
    super.initState();

    /// Tagged with the gateway key: three gateways, three independent form states, and an untagged
    /// `Get.put` would hand the COD form whatever the Stripe form left behind.
    controller = Get.put(
      PaymentGatewayConfigController(kind: widget.kind),
      tag: widget.kind.key,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      controller.load();
    });
  }

  @override
  void dispose() {
    Get.delete<PaymentGatewayConfigController>(tag: widget.kind.key);
    super.dispose();
  }

  Future<void> _save() async {
    if (Prefs.getBool(AppConstant.isDemoMode) == true) {
      commonToast(type: AppSnackBarType.info, AppConstant.demoString);
      return;
    }

    await controller.save();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
      child: Scaffold(
        backgroundColor: isDark
            ? DarkThemeColor.cBackGround
            : const Color(0xFFF5F6F8),
        appBar: simpleAppBar(
          title: widget.kind.label,
          label: null,
          isBack: true,
          onNewLabelTap: () {},
        ),
        body: SafeArea(
          child: Obx(() {
            if (controller.isLoading.value) {
              return const Center(child: CircularProgressIndicator());
            }

            if (controller.errorMessage.value.isNotEmpty) {
              return RefreshIndicator(
                onRefresh: controller.load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: <Widget>[
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.65,
                      child: Center(
                        child: ErrorState(
                          message: controller.errorMessage.value,
                          onRetry: controller.load,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return RefreshIndicator(
              onRefresh: controller.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                children: <Widget>[
                  if (controller.refusal.value.isNotEmpty)
                    _banner(
                      key: const Key('gateway-refusal-banner'),
                      isDark: isDark,
                      icon: Icons.lock_outline,
                      text: controller.refusal.value,
                      tone: isDark
                          ? DarkThemeColor.cRedText
                          : AppColor.cRedText,
                    ),
                  if (controller.refusal.value.isEmpty &&
                      controller.notice.value.isNotEmpty)
                    _banner(
                      key: const Key('gateway-notice-banner'),
                      isDark: isDark,
                      icon: Icons.info_outline,
                      text: controller.notice.value,
                      tone: AppColor.themeNavyBlueColor,
                    ),
                  _card(
                    isDark: isDark,
                    children: <Widget>[
                      /// MERGED, so the switch is not an unnamed control.
                      ///
                      /// A `CupertinoSwitch` carries no label of its own: on its own a screen
                      /// reader announces "switch, off" and the merchant has to swipe back for the
                      /// words beside it -- on the one control that decides whether their shop
                      /// takes this kind of money at all. Merging the row reads the name, the
                      /// explanation and the state as one node.
                      MergeSemantics(
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'gateway_accept_this_method'.tr,
                                    style: pMedium14.copyWith(
                                      color: isDark
                                          ? AppColor.cWhite
                                          : AppColor.cBlack,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    widget.kind.description,
                                    style: pRegular12.copyWith(
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : AppColor.cDarkGreyFont,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 12.w),
                            CupertinoSwitch(
                              key: const Key('gateway-enabled-switch'),
                              value: controller.enabled.value,
                              onChanged: controller.isReadOnly
                                  ? null
                                  : (bool value) =>
                                        controller.enabled.value = value,
                              activeTrackColor: AppColor.themeGreenColor,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  _card(
                    isDark: isDark,
                    children: <Widget>[
                      _sectionTitle('gateway_charge_currency'.tr, isDark),
                      SizedBox(height: 8.h),
                      Text(
                        key: const Key('gateway-currency-line'),
                        _currencyLine(),
                        style: pMedium14.copyWith(
                          color: isDark ? AppColor.cWhite : AppColor.cBlack,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'gateway_currency_managed_elsewhere'.tr,
                        style: pRegular12.copyWith(
                          color: isDark
                              ? Colors.grey.shade400
                              : AppColor.cDarkGreyFont,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  _card(
                    isDark: isDark,
                    children: <Widget>[
                      _sectionTitle(widget.kind.infoLabel, isDark),
                      SizedBox(height: 10.h),
                      AddProductTextField(
                        key: const Key('gateway-info-field'),
                        controller: controller.infoController,
                        hintText: widget.kind.infoHint,
                        readOnly: controller.isReadOnly,
                        maxLines: 5,
                        keyboardType: TextInputType.multiline,
                      ),
                    ],
                  ),
                  if (widget.kind.carriesStripeKeys) ...<Widget>[
                    SizedBox(height: 14.h),
                    _card(
                      isDark: isDark,
                      children: <Widget>[
                        _sectionTitle('gateway_stripe_credentials'.tr, isDark),
                        SizedBox(height: 10.h),
                        AddProductTextField(
                          key: const Key('gateway-publishable-key-field'),
                          controller: controller.publishableKeyController,
                          labelText: 'gateway_stripe_publishable_key'.tr,
                          hintText: 'gateway_stripe_publishable_key_hint'.tr,
                          readOnly: controller.isReadOnly,
                        ),
                        AddProductTextField(
                          key: const Key('gateway-secret-key-field'),
                          controller: controller.secretKeyController,
                          labelText: 'gateway_stripe_secret_key'.tr,
                          hintText: controller.stored.value.hasStoredSecret
                              ? 'gateway_stripe_secret_key_stored'.tr
                              : 'gateway_stripe_secret_key_hint'.tr,
                          readOnly: controller.isReadOnly,
                          obscureText: true,
                          obscuringCharacter: '*',
                        ),
                        Text(
                          'gateway_stripe_secret_key_note'.tr,
                          style: pRegular12.copyWith(
                            color: isDark
                                ? Colors.grey.shade400
                                : AppColor.cDarkGreyFont,
                          ),
                        ),
                      ],
                    ),
                  ],
                  SizedBox(height: 14.h),
                  _card(
                    isDark: isDark,
                    children: <Widget>[
                      _sectionTitle('gateway_badge_image'.tr, isDark),
                      SizedBox(height: 6.h),
                      Text(
                        'gateway_badge_image_hint'.tr,
                        style: pRegular12.copyWith(
                          color: isDark
                              ? Colors.grey.shade400
                              : AppColor.cDarkGreyFont,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      _badgeRow(isDark),
                    ],
                  ),
                  SizedBox(height: 24.h),
                  if (!controller.isReadOnly)
                    Center(
                      child: controller.isSaving.value
                          ? const CircularProgressIndicator()
                          : CommonIconButton(
                              key: const Key('gateway-save-button'),
                              iconData: DefaultImages.whiteDoneIcn,
                              title: 'save_changes'.tr,
                              onPressed: _save,
                              btnColor: AppColor.themeGreenColor,
                              bColor: AppColor.themeGreenColor,
                            ),
                    ),
                  SizedBox(height: 16.h),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  /// `USD ($)`, or just the code, or a plain "not set yet" -- never a half-formed `" ()"`.
  String _currencyLine() {
    final PaymentGatewayConfig config = controller.stored.value;
    final String code = config.currencyName.trim();
    final String symbol = config.currency.trim();

    if (code.isEmpty && symbol.isEmpty) return 'gateway_currency_not_set'.tr;
    if (symbol.isEmpty) return code;
    if (code.isEmpty) return symbol;

    return '$code ($symbol)';
  }

  Widget _badgeRow(bool isDark) {
    final String picked = controller.pickedImagePath.value;
    final String stored = controller.stored.value.imagePath;

    return Row(
      children: <Widget>[
        Container(
          width: 56.w,
          height: 56.w,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.grey.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14.r),
          ),
          clipBehavior: Clip.antiAlias,
          child: picked.isNotEmpty
              ? Image.file(File(picked), fit: BoxFit.cover)
              : stored.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: getImageUrl(
                    Prefs.getString(AppConstant.imageUrl) + stored,
                  ),
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Icon(
                    Icons.account_balance_wallet_outlined,
                    color: isDark ? Colors.white70 : Colors.grey,
                  ),
                )
              : Icon(
                  Icons.account_balance_wallet_outlined,
                  color: isDark ? Colors.white70 : Colors.grey,
                ),
        ),
        SizedBox(width: 14.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (!controller.isReadOnly)
                TextButton(
                  onPressed: controller.pickBadgeImage,
                  child: Text(
                    picked.isEmpty || stored.isNotEmpty
                        ? 'gateway_choose_image'.tr
                        : 'gateway_change_image'.tr,
                    style: pMedium14.copyWith(
                      color: AppColor.themeNavyBlueColor,
                    ),
                  ),
                ),
              if (picked.isNotEmpty && !controller.isReadOnly)
                TextButton(
                  onPressed: controller.clearPickedImage,
                  child: Text(
                    'gateway_remove_chosen_image'.tr,
                    style: pRegular12.copyWith(
                      color: isDark
                          ? DarkThemeColor.cRedText
                          : AppColor.cRedText,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text, bool isDark) => Text(
    text,
    style: pMedium14.copyWith(
      color: isDark ? AppColor.cWhite : AppColor.cBlack,
    ),
  );

  Widget _card({required bool isDark, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.grey.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _banner({
    Key? key,
    required bool isDark,
    required IconData icon,
    required String text,
    required Color tone,
  }) {
    /// ANNOUNCED, NOT JUST DRAWN. A refusal and a "nothing is configured yet" notice are both
    /// statements about why the form in front of the merchant behaves as it does; a screen reader
    /// user who never hears them is left with a form whose save control has simply vanished.
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        key: key,
        margin: EdgeInsets.only(bottom: 14.h),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: isDark ? 0.18 : 0.08),
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 18.sp, color: tone),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                text,
                style: pRegular12.copyWith(
                  color: isDark ? AppColor.cWhite : AppColor.cBlack,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

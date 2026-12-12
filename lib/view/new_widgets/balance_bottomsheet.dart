import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/wallet/wallet_controller.dart';
import '../../utils/colors.dart';
import 'app_txt_field.dart';

void showBalanceSheet({
  required bool isAdd,
  required BuildContext context,
  required WalletController controller,
  required bool isDark,
}) {


  final amountController = TextEditingController();
  final descriptionController = TextEditingController();

  final formKey = GlobalKey<FormState>();

  final Color cardColor =
  isDark ? const Color(0xFF18263F) : Colors.white;

  final Color surfaceColor =
  isDark ? const Color(0xFF213252) : const Color(0xFFF7F8FA);

  final Color primaryText =
  isDark ? Colors.white : const Color(0xFF0F1A2E);

  final Color secondaryText =
  isDark ? const Color(0xFFA9B8D0) : const Color(0xFF777D87);

  final Color accent = AppColor.themeNavyBlueColor;


  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: cardColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(22.r),
      ),
    ),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(
          left: 20.w,
          right: 20.w,
          top: 20.h,
          bottom:
          MediaQuery.of(ctx).viewInsets.bottom + 20.h,
        ),
        child: SafeArea(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 44.w,
                      height: 44.w,
                      decoration: BoxDecoration(
                        color: AppColor.cBorder,
                        borderRadius:
                        BorderRadius.circular(14.r),
                      ),
                      child: Icon(
                      Icons.attach_money_outlined,
                        color: accent,
                        size: 24.sp,
                      ),
                    ),

                    SizedBox(width: 12.w),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAdd
                                ? 'add_funds'.tr
                                : 'withdraw'.tr,
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            isAdd
                                ? 'add_amount_to_wallet'.tr
                                : 'withdraw_amount_from_wallet'.tr,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),

                    /// P2.5-A11Y -- THIS SHEET WRITES THE WALLET BALANCE -- add funds and withdraw. It is a money
                    /// surface, which is why it was taken before the usability ones.
                    ///
                    /// NO ACCESSIBLE NAME and a 30dp target on the only way out. An icon-only
                    /// control with no name announces nothing at all under TalkBack. The circle
                    /// keeps its size; the box carries the target. `close` already exists in
                    /// both maps.
                    Semantics(
                      button: true,
                      label: 'close'.tr,
                      child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.pop(ctx),
                      child: SizedBox(
                        width: kMinInteractiveDimension,
                        height: kMinInteractiveDimension,
                        child: Center(
                      child: Container(
                        padding: EdgeInsets.all(6.w),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18.sp,
                          color: secondaryText,
                        ),
                      ),
                        ),
                      ),
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 24.h),

                // Amount
                AppTextField(
                  title: 'amount'.tr,
                  hint: 'enter_amount'.tr,
                  controller: amountController,
                  icon: Icons.payments_outlined,
                  keyboardType:
                  const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'please_enter_amount'.tr;
                    }

                    final amount = double.tryParse(
                      value.trim(),
                    );

                    if (amount == null || amount <= 0) {
                      return 'please_enter_valid_amount'.tr;
                    }

                    return null;
                  },
                ),

                SizedBox(height: 16.h),

                // Description
                AppTextField(
                  title: 'description'.tr,
                  hint: 'enter_description'.tr,
                  controller: descriptionController,
                  icon: Icons.description_outlined,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLines: 3,
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'please_enter_description'.tr;
                    }

                    return null;
                  },
                ),

                SizedBox(height: 24.h),

                Obx(() {
                  final loading = isAdd
                      ? controller.isAddingBalance.value
                      : controller.isDeductingBalance.value;

                  /// P2.5-A11Y, SURFACE-SIZE PASS. `52.h` is a SCALE, not a chosen pixel size:
                  /// ScreenUtil multiplies it by the viewport's height over the app's own
                  /// `designSize` of 360x800 (`store_go.dart`). At the design size it is 52 and
                  /// clears Material's 48; on a 360x640 device -- the dp viewport Android phones
                  /// used for years -- it measures **45.5**, and on 320x568 less again. So the
                  /// submit button of the sheet that WRITES THE WALLET BALANCE was under the
                  /// minimum target on every short phone, and the earlier clean verdict for this
                  /// sheet was obtained at 360x800 only.
                  ///
                  /// A FLOOR, NOT A WRAPPER, and this case genuinely differs from the plates
                  /// elsewhere in this sweep. There the painted box was a size somebody chose and
                  /// the hit area was grown around it; here the painted button IS the target,
                  /// there is no decorative plate, and leaving a visibly 45.5dp primary action
                  /// behind an invisible 48dp box would satisfy the guideline while still showing
                  /// the merchant an undersized button.
                  ///
                  /// AND THE FLOOR IS INERT AT THE DESIGN SIZE: 52.h is 52 there, so nothing a
                  /// reference device draws changes. It only restores the minimum where the scale
                  /// had eroded it.
                  return SizedBox(
                    width: double.infinity,
                    height: 52.h < kMinInteractiveDimension ? kMinInteractiveDimension : 52.h,
                    child: ElevatedButton(
                      onPressed: loading
                          ? null
                          : () async {
                        // Validation
                        if (!formKey.currentState!
                            .validate()) {
                          return;
                        }

                        final amount =
                        double.parse(amountController.text.trim());

                        final description = descriptionController.text.trim();

                        if (isAdd) {
                          await controller.addBalance(
                            amount: amount,
                            description: description,
                          );
                        } else {
                          await controller.deductBalance(
                            amount: amount,
                            description:
                            description,
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        disabledBackgroundColor:
                        Colors.grey.shade400,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(14.r),
                        ),
                      ),
                      child: loading
                          ? SizedBox(
                        width: 22.w,
                        height: 22.w,
                        child:
                        const CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                          : Text(
                            isAdd
                                ? 'add_funds'.tr
                                : 'withdraw'.tr,
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight:
                              FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      );
    },
  );
}
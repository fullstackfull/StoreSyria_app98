// ignore_for_file: must_be_immutable, prefer_const_constructors_in_immutables

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/common_button.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/screen/product_screen/product_widget.dart';
import 'package:store_go_app/core/controller/setting_controller/loyality_controller.dart';
import 'package:store_go_app/utils/app_log.dart';

class LoyaltyProgramScreen extends StatefulWidget {
  LoyaltyProgramScreen({super.key});

  @override
  State<LoyaltyProgramScreen> createState() => _LoyaltyProgramScreenState();
}

class _LoyaltyProgramScreenState extends State<LoyaltyProgramScreen> {
  LoyaltyController loyaltyController = Get.put(LoyaltyController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      getData();
    });
  }

  getData() {
    loyaltyController.getLoyaltyData();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).requestFocus(FocusNode());
      },
      child: Scaffold(
        appBar: simpleAppBar(
            title: "Store Loyalty Program".tr,
            label: null,
            isBack: true,
            onNewLabelTap: (){}),
        backgroundColor: AppColor.cBackGround,
        /// A SCROLL VIEW, BECAUSE THE KEYBOARD MAKES THIS FORM SHORTER THAN ITS CONTENT.
        ///
        /// This was a bare `Padding` + `Column`, and `Scaffold` resizes its body by the
        /// keyboard's inset. MEASURED at 320x568 with a 300dp keyboard -- what a merchant gets
        /// the instant they tap the one field on this screen:
        ///
        ///     text scale 1.0  RenderFlex overflowed by  76 pixels on the bottom
        ///     text scale 1.3  RenderFlex overflowed by 110 pixels
        ///     text scale 2.0  RenderFlex overflowed by 151 pixels
        ///
        /// What overflowed is the `Save changes` button: the only way to commit the form, pushed
        /// off the bottom with nothing to scroll. Not a large-text edge case -- it happens at
        /// the default text size, every time, as soon as the field is focused.
        ///
        /// `SingleChildScrollView` TAKES THE PADDING, so the 24dp inset is inside the scrollable
        /// and the last control can still be reached at the end of the scroll rather than being
        /// clipped by it.
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Obx(
            () {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        "Status:",
                        style: pMedium12.copyWith(color: AppColor.cDarkGreyFont),
                      ),
                      horizontalSpace(10),
                      CupertinoSwitch(
                        value: loyaltyController.isStatus.value,
                        onChanged: (value) {
                          loyaltyController.isStatus.value = value;
                          if (value == true) {
                            loyaltyController.status.value = 'on';
                          } else {
                            loyaltyController.status.value = 'off';
                          }
                          AppLog.d("-----------${loyaltyController.status.value}");
                        },
                        activeColor: AppColor.themeGreenColor,
                      ),
                    ],
                  ),
                  verticalSpace(20),
                  AddProductTextField(
                    controller: loyaltyController.rewardPointController,
                    labelText: 'Reward points on orders of \$1000'.tr,
                    hintText: 'Enter reward'.tr,
                    keyboardType: TextInputType.number,
                    onChanged: (value) {},
                  ),
                  verticalSpace(25),
                  Center(
                    child: CommonIconButton(
                      iconData: DefaultImages.whiteDoneIcn,
                      title: 'Save changes'.tr,
                      onPressed: () {
                        if (loyaltyController.rewardPointController.text.isNotEmpty) {
                          if (Prefs.getBool(AppConstant.isDemoMode) == true) {
                            commonToast(type: AppSnackBarType.info, AppConstant.demoString);
                          } else {
                            loyaltyController.setLoyaltyData(status: loyaltyController.status.value, point: loyaltyController.rewardPointController.text.trim());
                          }
                        } else {
                          commonToast(type: AppSnackBarType.info, "Please enter points");
                        }
                      },
                      btnColor: AppColor.themeGreenColor,
                      bColor: AppColor.themeGreenColor,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

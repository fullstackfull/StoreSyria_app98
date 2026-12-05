// ignore_for_file: must_be_immutable, prefer_const_constructors, prefer_const_constructors_in_immutables

import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/common_button.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/view/widget/icon_and_image.dart';
import 'package:store_go_app/view/widget/common_drop_down_widget.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/screen/product_screen/product_widget.dart';
import 'package:store_go_app/core/controller/home_controller/shipping_controller.dart';
import 'package:store_go_app/utils/app_log.dart';

class AddShippingWidget extends StatefulWidget {
  final bool isUpdate;
  final String? shippingId;
  final String? name;
  final String? description;

  AddShippingWidget({super.key, required this.isUpdate, this.shippingId, this.name, this.description});

  @override
  State<AddShippingWidget> createState() => _AddShippingWidgetState();
}

class _AddShippingWidgetState extends State<AddShippingWidget> {
  ShippingController shippingController = Get.put(ShippingController());

  @override
  void initState() {
    super.initState();
    if (widget.isUpdate == true) {
      /// P2.5-A11Y SWEEP, FOUND BY CRASHING. Both fields are `String?` on this widget AND on
      /// `ShippingData`, and both were dereferenced with `!`. A shipping method saved without a
      /// description -- which the server models as null, not as an empty string -- made the EDIT
      /// sheet throw `Null check operator used on a null value` as it built, so the merchant
      /// swiped a row and got a broken sheet instead of a form.
      ///
      /// It survived because nothing had ever opened this sheet: it is reached only by SWIPING a
      /// row (a `Slidable` end action), which no test drove until
      /// `swipe_and_row_sheet_accessibility_test.dart`. The accessibility sweep found it by
      /// asserting `takeException()` is null -- the probe that preceded that test called
      /// `takeException()` without asserting and reported the surface clean.
      ///
      /// `?? ''` rather than a guard: an absent description is an EMPTY FIELD, which is what the
      /// merchant should see and edit, not a reason to refuse the sheet.
      shippingController.nameController.text = widget.name ?? '';
      shippingController.descriptionController.text = widget.description ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: Container(
        height: Get.height / 1.5,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
          color: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        ),
        padding: EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Obx(() {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 48dp FLOOR ON A 14dp ROW. The sheet's dismiss control was an icon and a 12sp
                // label in a bare `Row` -- 312dp wide and **14dp tall**, the shortest target
                // found anywhere in this sweep, and the one a merchant reaches for to back out
                // of a half-filled form. It is below the fold of its own sheet, so the pass
                // that measured this sheet never built it.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.back();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                        minHeight: kMinInteractiveDimension),
                    child: Row(
                    children: [
                      assetSvdImageWidget(
                        image: DefaultImages.closeIcn,
                        colorFilter: ColorFilter.mode(AppColor.cGreenFont, BlendMode.srcIn),
                      ),
                      horizontalSpace(8),
                      Text(
                        "Close".tr,
                        style: pSemiBold12.copyWith(
                          color: AppColor.cGreenFont,
                        ),
                      ),
                    ],
                    ),
                  ),
                ),
                verticalSpace(8),
                Text(
                  "Create".tr,
                  style: pRegular12,
                ),
                verticalSpace(10),
                // A MODAL SHEET IS A ROUTE; this line is its name.
                Semantics(
                  header: true,
                  child: Text(
                  "Add Shipping".tr,
                  style: pRegular18.copyWith(
                    color: AppColor.cGreenFont,
                  ),
                  ),
                ),
                verticalSpace(10),
                horizontalDivider(),
                verticalSpace(10),
                AddProductTextField(
                  controller: shippingController.nameController,
                  labelText: 'name'.tr,
                  hintText: "enter_category_name".tr,
                ),
                verticalSpace(10),
                commonDropdownButtonWidget(
                  labelText: 'Charges Type'.tr,
                  hint: 'select_option'.tr,
                  value: shippingController.chargesType.value,
                  list: shippingController.chargesTypeList,
                  onChanged: (value) {
                    shippingController.chargesType.value = value;
                  },
                ),
                verticalSpace(10),
                AddProductTextField(
                  controller: shippingController.amountController,
                  labelText: 'Amount'.tr,
                  hintText: "enter_discount_amount".tr,
                  keyboardType: TextInputType.number,
                ),
                verticalSpace(10),
                AddProductTextField(
                  controller: shippingController.durationController,
                  labelText: 'Return Order Duration'.tr,
                  hintText: "Enter Return Order Duration".tr,
                  keyboardType: TextInputType.number,
                ),
                verticalSpace(10),
                Text(
                  "Image:".tr,
                  style: pMedium12.copyWith(color: AppColor.cDarkGreyFont),
                ),
                verticalSpace(15),
                GestureDetector(
                  onTap: () async {
                    shippingController.imagePath.value = await shippingController.pickFile();
                  },
                  child: addAttachmentWidget(
                    shippingController.imagePath.value == '' ? "Add attachment...".tr : shippingController.imagePath.value.split('/').last,
                  ),
                ),
                verticalSpace(10),
                AddProductTextField(controller: shippingController.descriptionController, labelText: 'description'.tr, hintText: "Enter Description".tr, maxLines: 3),
                verticalSpace(25),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 1,
                      child: CommonIconButton(
                          title: 'Close'.tr,
                          iconData: DefaultImages.closeIcn,
                          onPressed: () {
                            Get.back();
                          },
                          width: 75,
                          btnColor: AppColor.cButton,
                          textColor: AppColor.cDarkGreyFont),
                    ),
                    horizontalSpace(15),
                    Expanded(
                      flex: 2,
                      child: CommonIconButton(
                        title: widget.isUpdate == true ? "update".tr : 'Create'.tr,
                        iconData: DefaultImages.whiteDoneIcn,
                        onPressed: () {
                          if (shippingController.nameController.text.isNotEmpty &&
                              shippingController.amountController.text.isNotEmpty &&
                              shippingController.durationController.text.isNotEmpty &&
                              shippingController.descriptionController.text.isNotEmpty &&
                              shippingController.imagePath.isNotEmpty) {
                            AppLog.d("----->(${shippingController.imagePath.value})");
                            if (widget.isUpdate == true) {
                              if (Prefs.getBool(AppConstant.isDemoMode) == true) {
                                commonToast(type: AppSnackBarType.info, AppConstant.demoString.tr);
                              } else {
                                shippingController.addShippingData(
                                    isUpdate: widget.isUpdate,
                                    shippingId: widget.shippingId ?? '',
                                    name: shippingController.nameController.text.trim(),
                                    description: shippingController.descriptionController.text.trim());
                              }
                            } else {
                              shippingController.addShippingData(
                                  isUpdate: widget.isUpdate,
                                  shippingId: widget.shippingId ?? '',
                                  name: shippingController.nameController.text.trim(),
                                  description: shippingController.descriptionController.text.trim());
                            }
                          } else {
                            commonToast(type: AppSnackBarType.info, "Please fill all field".tr);
                          }
                        },
                        width: 240,
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

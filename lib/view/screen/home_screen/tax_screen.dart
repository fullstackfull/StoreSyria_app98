// ignore_for_file: prefer_const_constructors, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:store_go_app/core/controller/home_controller/tax_controller.dart';
import 'package:store_go_app/core/model/tax_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/images.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/screen/home_screen/add_tax_bottomsheet.dart';
import 'package:store_go_app/view/widget/common_appbar_widget.dart';
import 'package:store_go_app/view/widget/common_button.dart';
import 'package:store_go_app/view/widget/common_space_divider_widget.dart';
import 'package:store_go_app/view/widget/icon_and_image.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';
import '../../widget/app_dialog.dart';

class TaxScreen extends StatefulWidget {
  const TaxScreen({super.key});

  @override
  State<TaxScreen> createState() => _TaxScreenState();
}

class _TaxScreenState extends State<TaxScreen> {
  final TaxController taxController = Get.put(TaxController());
  late ScrollController scrollController;

  @override
  void initState() {
    super.initState();
    taxController.taxList.clear();
    taxController.currantPage.value = 1;
    taxController.isScroll.value = true;

    scrollController = ScrollController();
    scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getData();
    });
  }

  void _onScroll() {
    if (taxController.isScroll.value &&
        scrollController.offset >= scrollController.position.maxScrollExtent &&
        !scrollController.position.outOfRange) {
      taxController.currantPage.value += 1;
      taxController.getTaxData(taxController.currantPage.value);
    }
  }

  Future<void> _getData() async {
    await taxController.getTaxData(taxController.currantPage.value);
  }

  @override
  void dispose() {
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColor.cLabel;

    return Scaffold(
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: simpleAppBar(
          title: "tax".tr,
          isBack: true,
          label: null,
          onNewLabelTap: () {  }),
      /// THE HEADER IS INSIDE THE SCROLL VIEW, NOT ABOVE IT -- see the class note on this file.
      ///
      /// This used to be `Padding > Column > [button, spacers, title, header, divider,
      /// Expanded(list)]`. `Scaffold` shrinks its body by `MediaQuery.viewInsets.bottom`, so with
      /// a 300dp keyboard on a 568dp screen the column had 148.9dp and its fixed children needed
      /// 146.1 at the default text size, 156.1 at 1.3 and 180.1 at 2.0. The list was left
      /// **2.8dp** and then the column overflowed -- 7.2px at 1.3, 31px at 2.0.
      ///
      /// A fixed header above an `Expanded` cannot go inside a `SingleChildScrollView`, which is
      /// why the repair is slivers: the header is a `SliverToBoxAdapter`, every body state is a
      /// sliver, and the one `CustomScrollView` owns the whole surface. The fixed part of the
      /// body is now 0dp, so there is nothing for the keyboard to squeeze and the merchant can
      /// scroll the header away to read the list.
      ///
      /// ONE `RefreshIndicator` AND ONE SCROLL VIEW, where there used to be one of each per
      /// state. The pull-to-refresh now covers the header too, and `scrollController` -- which
      /// drives `_onScroll` pagination -- is attached in every state rather than only in the
      /// loaded one.
      body: RefreshIndicator(
        backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        onRefresh: _getData,
        child: CustomScrollView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(24.w, 24.w, 24.w, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CommonIconButton(
                      title: 'Add Tax'.tr,
                      iconData: DefaultImages.addCircleIcn,
                      onPressed: () {
                        taxController.clearTaxFields();
                        _showTaxBottomSheet(isUpdate: false);
                      },
                      /// P2.5-A11Y surface-size pass -- floored, inert at the design size. See
                      /// `balance_bottomsheet.dart`.
                      height: 51.h < kMinInteractiveDimension ? kMinInteractiveDimension : 51.h,
                    ),
                    SizedBox(height: 20.h),
                    Text("tax".tr, style: pRegular20.copyWith(color: textColor)),
                    SizedBox(height: 25.h),
                    _buildTableHeader(isDark),
                    SizedBox(height: 10.h),
                    horizontalDivider(),
                  ],
                ),
              ),
            ),

            // List content (reactive). `Obx` returns a SLIVER in every branch; a box widget
            // here is a runtime error in `RenderViewport`, not a layout oddity.
            Obx(() => _buildBodySliver(isDark)),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader(bool isDark) {
    final headerColor = isDark ? Colors.white70 : AppColor.cDarkGreyFont;
    return Row(
      children: [
        Expanded(
          flex: 1,
          child: Text(
            "Name".tr,
            style: pBold12.copyWith(
                color: headerColor, fontSize: 10.sp),
          ),
        ),
        Expanded(
          flex: 1,
          child: Text(
            "Amount".tr,
            style: pBold12.copyWith(
                color: headerColor, fontSize: 10.sp),
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          flex: 1,
          child: Text(
            "Action".tr,
            style: pBold12.copyWith(
                color: headerColor, fontSize: 10.sp),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  /// EVERY STATE AS A SLIVER, because they share one `CustomScrollView` with the header.
  ///
  /// `SliverFillRemaining` replaces the old `ListView > SizedBox(height: screenHeight * .6)`
  /// the empty and error states used: that fraction was an approximation of "the space left",
  /// and the sliver IS the space left -- with a 300dp keyboard up it was 340dp of content in a
  /// 148.9dp viewport.
  ///
  /// `hasScrollBody: true` IN EVERY BRANCH, AND THE FALSE FORM IS A CRASH HERE. Measured:
  /// `hasScrollBody: false` threw `RenderViewport does not support returning intrinsic
  /// dimensions` out of `performLayout`, because that form asks its child for
  /// `getMaxIntrinsicHeight` and `ErrorState`/`EmptyState` are each a `CustomScrollView` of
  /// their own (`error_empty_state.dart`). `ShimmerTable` is a `ListView` for the same reason.
  /// So all three children need a bounded box rather than an intrinsic measurement, which is
  /// what the true form gives them. The nesting itself is unchanged from the code this
  /// replaced -- that also put `EmptyState` inside a `ListView`.
  Widget _buildBodySliver(bool isDark) {
    /// First Loading
    if (taxController.isLoading.value && taxController.currantPage.value == 1) {
      return const SliverFillRemaining(hasScrollBody: true, child: ShimmerTable());
    }

    /// Error State -- before empty, because a failed request also leaves the list empty and
    /// "no taxes found" is the wrong thing to tell a merchant whose network dropped.
    if (taxController.errorMessage.isNotEmpty && taxController.taxList.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: true,
        child: ErrorState(
          message: taxController.errorMessage.value,
          onRetry: _getData,
        ),
      );
    }

    /// Empty State
    if (taxController.taxList.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: true,
        child: EmptyState(
          message: "no_taxs_found".tr,
          icon: Icons.receipt_long_outlined,
        ),
      );
    }

    /// Data List
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.w),
      sliver: SliverList.separated(
        itemCount: taxController.taxList.length,
        separatorBuilder: (_, __) => horizontalDivider(),
        itemBuilder: (context, index) {
          final tax = taxController.taxList[index];
          return _TaxItemWidget(
            tax: tax,
            onEdit: () => _showTaxBottomSheet(isUpdate: true, tax: tax),
            onDelete: () {
              AppDialog.showCustomDialog(
                  message: "deleteTax".tr,
                  lottieAsset: 'assets/lottie/delete_icon.json',
                  iconColor: AppColor.cRedText,
                  confirmColor: AppColor.cRedText,
                  context: context,
                  onConfirm: () =>
                      taxController.deleteTaxData(
                          taxId: tax.id.toString())
              );
            },
          );
        },
      ),
    );
  }

  void _showTaxBottomSheet({required bool isUpdate, Tax? tax}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      barrierColor: AppColor.cGreyOpacity,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30.r),
          topRight: Radius.circular(30.r),
        ),
      ),
      builder: (_) =>
          AddTaxWidget(
            isUpdate: isUpdate,
            taxId: tax?.id.toString(),
            name: tax?.taxName,
            status: tax?.status.toString(),
            amount: tax?.taxAmount.toString(),
            chargeType: tax?.taxType,
          ),
    );
  }
}
/// Extracted Tax Item Widget for better performance and readability
class _TaxItemWidget extends StatelessWidget {
  final Tax tax;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TaxItemWidget({
    required this.tax,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final itemTextColor = isDark ? Colors.white70 : AppColor.cDarkGreyFont;
    /// The rate, and nothing that is not the rate.
    ///
    /// This used to append `'Discount'.tr` to both branches, so an 11% VAT class read
    /// "11% Discount" — a tax described to the merchant as a discount, and in Arabic the word
    /// stayed English because `Discount` has no entry in `ar.dart` either. The column is headed
    /// `Amount`/`القيمة` on a screen headed `Tax`/`الضريبة`, so the word was carrying no
    /// information even on the rows where it was not actively wrong.
    ///
    /// The fixed branch also prefixed a hard-coded `$`. The `taxlist` endpoint
    /// (`Api/DashboardController::TaxList`) returns the paginator and no currency field, and this
    /// app keeps no store currency locally — every `currencySymbol` in it comes from the response
    /// of the screen's own endpoint — so that symbol was invented, and wrong for every store that
    /// does not price in dollars. Showing the right one needs the server to send it, which is a
    /// public API change: `docs/design/TAX-CURRENCY-SYMBOL.md`.
    /// P2.5-TAX-CURRENCY. A fixed amount now carries the STORE'S symbol, which
    /// `Api/DashboardController::TaxList` sends beside the pagination keys.
    ///
    /// This used to print a hard-coded `$`. That was not a default that happened to be wrong for
    /// Syrian stores -- it was invented, because the endpoint sent no currency at all and nothing
    /// in this app caches one. The `$` was removed when the defect was found, which left the
    /// amount with no unit; the symbol below is what takes its place.
    ///
    /// An EMPTY symbol renders the number alone rather than falling back to anything. A server
    /// that predates the field sends no key, and a wrong symbol on a money figure is worse than
    /// no symbol -- that is the whole lesson of the `$`.
    final String symbol = Get.isRegistered<TaxController>()
        ? Get.find<TaxController>().currencySymbol.value.trim()
        : '';

    final String amountText = tax.taxType == "percentage"
        ? "${tax.taxAmount}%"
        : (symbol.isEmpty ? "${tax.taxAmount}" : "${tax.taxAmount} $symbol");

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: Text(
              tax.taxName,
              style: pMedium16.copyWith(color: itemTextColor, fontSize: 10.sp),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              amountText,
              style: pBold12.copyWith(color: itemTextColor, fontSize: 10.sp),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          /// P2.5-A11Y SURFACE-SIZE PASS -- AND A DEFECT THIS LANE'S OWN REPAIR INTRODUCED.
          /// Growing the two row controls from 33dp to 48dp added 30dp to this column, and the
          /// row's three `Expanded(flex: 1)` thirds do not stretch: at **320dp wide**, the
          /// narrowest viewport Android documents as normal, the action column needed 104dp
          /// (48 + 8 + 48) and got less -- `A RenderFlex overflowed by 11 pixels on the right`.
          /// Measured against the pre-repair file, which does NOT overflow, so this is mine.
          ///
          /// The fix is the layout, not the targets: the actions size to their CONTENT and the
          /// two text columns absorb the remainder, which they can because both already carry
          /// `TextOverflow.ellipsis`. Thirds were only ever an approximation of a table.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
                /// P2.5-A11Y -- NEITHER ROW CONTROL HAD A NAME, and both were 33dp. They edit
                /// and DELETE a tax rate, so the destructive one announced nothing at all under
                /// TalkBack. `edit` and `delete` already exist in both maps. The 33dp plate is
                /// unchanged; the box carries the target.
                Semantics(
                  button: true,
                  label: 'edit'.tr,
                  child: SizedBox(
                    width: kMinInteractiveDimension,
                    height: kMinInteractiveDimension,
                    child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onEdit,
                  child: Container(
                    height: 33.w,
                    width: 33.w,
                    decoration: BoxDecoration(
                      color: AppColor.themeGreenColor,
                      borderRadius: BorderRadius.circular(5.r),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.edit, color: AppColor.cWhite, size: 16.sp),
                  ),
                ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Semantics(
                  button: true,
                  label: 'delete'.tr,
                  child: SizedBox(
                    width: kMinInteractiveDimension,
                    height: kMinInteractiveDimension,
                    child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDelete,
                  child: Container(
                    height: 33.w,
                    width: 33.w,
                    decoration: BoxDecoration(
                      color: AppColor.cRedText,
                      borderRadius: BorderRadius.circular(5.r),
                    ),
                    alignment: Alignment.center,
                    child: assetSvdImageWidget(
                      image: DefaultImages.deleteIcn,
                      width: 18.w,
                      height: 18.w,
                    ),
                  ),
                ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/stock_controller/stocktake_controller.dart';
import 'package:store_go_app/core/model/stocktake_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/widget/stocktake_write_sheet.dart';
import '../../new_widgets/shimmer.dart';

/// `INV-003` — COUNT THE SHELF, ON A PHONE.
///
/// The web panel has had `stocktake`, `stocktake/count` and `stocktake/adjust` since 2026-12-06 and
/// `api/admin` declared no stocktake route at all, so a merchant who counted a shelf could record it
/// only from a desktop browser. This is their twin — and unlike the warehouse screen beside it, this
/// one's whole purpose is a WRITE: the other answers *where is it*, this one answers *how many are
/// really there*.
///
/// THREE STATES BEFORE ANY ROW, and they are three different facts:
///
///   * **refused** — the server's reason, in the server's words. `not_authorised` and `no_store` are
///     separate outcomes there and both arrive as `status: 0` on HTTP 200.
///   * **nothing to count** — the store has no products. `EmptyState`, not an error.
///   * **read only** — the principal holds `Manage Products` and not `Edit Products`, so the figures
///     are shown and no form is offered. The server answers that with `may_write`, and the screen
///     SAYS so rather than silently omitting the buttons, because a merchant who cannot see why an
///     action is missing concludes the app is broken.
///
/// Rows already on screen are KEPT when a refresh is refused, with [StaleDataNotice] above them,
/// because a merchant who pulls to refresh and loses the figures they were reading has been punished
/// for refreshing.
///
/// **`may_write` COMES FROM THE SERVER AND IS NOT RE-DERIVED FROM THIS APP'S PERMISSION LIST.** That
/// list is a cache of role names and knows nothing about the platform operator or about a tenant
/// owner who holds no Laratrust role — both of whom the server's gate admits. A screen that gated on
/// the local list would show a read-only page to a merchant entitled to write, which is the exact
/// defect the web twin's own docblock records about Laratrust's `@permission` directive.
class StocktakeScreen extends StatefulWidget {
  /// Set when the screen is opened from one product, so that product's rows are the ones shown.
  final int? productId;

  final String? productName;

  const StocktakeScreen({super.key, this.productId, this.productName});

  @override
  State<StocktakeScreen> createState() => _StocktakeScreenState();
}

class _StocktakeScreenState extends State<StocktakeScreen> {
  late final String _tag = widget.productId?.toString() ?? 'store';

  late final StocktakeController controller = Get.put(
    StocktakeController(focusProductId: widget.productId),
    tag: _tag,
  );

  @override
  void dispose() {
    Get.delete<StocktakeController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? DarkThemeColor.cBackGround
          : AppColor.cBackGround,
      appBar: _appBar(isDark),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          if (controller.errorMessage.value.isNotEmpty &&
              !controller.hasAnything) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          if (!controller.hasAnything) {
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: EmptyState(
                  message: 'nothing_to_count'.tr,
                  icon: Icons.inventory_2_outlined,
                ),
              ),
            );
          }

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark
                ? DarkThemeColor.cCardBackground
                : Colors.white,
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
              children: _body(context, isDark),
            ),
          );
        }),
      ),
    );
  }

  List<Widget> _body(BuildContext context, bool isDark) {
    final StocktakePage page = controller.page.value;

    return <Widget>[
      if (controller.errorMessage.value.isNotEmpty)
        Padding(
          padding: EdgeInsetsDirectional.only(bottom: 12.h),
          child: StaleDataNotice(message: controller.errorMessage.value),
        ),

      if (controller.writeSuccess.value.isNotEmpty) ...<Widget>[
        /* THE SERVER'S OWN CONFIRMATION, and `unchanged` is one of them: *"your count matches the
           recorded figure, so nothing was changed"* is a success that wrote nothing, and a screen
           that said "updated" for it would be telling a merchant something untrue about their
           stock. The sentence comes from the server precisely so the two surfaces say it the same
           way. */
        _notice(isDark, controller.writeSuccess.value, good: true),
        SizedBox(height: 12.h),
      ],

      if (controller.writeMessage.value.isNotEmpty) ...<Widget>[
        _notice(isDark, controller.writeMessage.value, good: false),
        SizedBox(height: 12.h),
      ],

      _sectionHeading('count_the_shelf'.tr, isDark),
      SizedBox(height: 4.h),
      Text(
        'stocktake_subtitle'.tr,
        style: pRegular12.copyWith(
          color: isDark
              ? DarkThemeColor.cSecondaryText
              : AppColor.cDarkGreyFont,
        ),
      ),

      if (!page.mayWrite) ...<Widget>[
        SizedBox(height: 12.h),
        _notice(isDark, 'stocktake_read_only'.tr, good: false),
      ],

      if (page.mayWrite && !page.recordInstalled) ...<Widget>[
        SizedBox(height: 12.h),
        /* THE HISTORY IS NOT THE WRITE. `stock_corrections` may be absent on an installation whose
           migration has not been run, and the counts still apply — so this says what is missing
           rather than implying the write will fail. */
        _notice(isDark, 'stocktake_history_not_recorded'.tr, good: false),
      ],

      SizedBox(height: 12.h),

      ...controller.products.map(
        (StocktakeProduct product) => _productCard(context, product, isDark),
      ),

      if (page.hasMore) ...<Widget>[
        SizedBox(height: 12.h),
        _loadMoreButton(isDark),
      ],
    ];
  }

  PreferredSizeWidget _appBar(bool isDark) {
    return AppBar(
      backgroundColor: isDark
          ? DarkThemeColor.cBackGround
          : AppColor.cBackGround,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Semantics(
        header: true,
        child: Text(
          widget.productName?.isNotEmpty == true
              ? widget.productName!
              : 'stocktake'.tr,
          style: pSemiBold18.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _sectionHeading(String text, bool isDark) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: pSemiBold16.copyWith(
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
      ),
    );
  }

  /// A SENTENCE THE SCREEN ANNOUNCES RATHER THAN ONLY PAINTS.
  ///
  /// Both a confirmation and a refusal arrive here, because both are things a merchant who cannot
  /// see the screen must be told: they pressed Save and the sheet closed, and nothing else on the
  /// page says which of those happened.
  Widget _notice(bool isDark, String message, {required bool good}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : AppColor.cLight,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: good
              ? AppColor.themeNavyBlueColor.withValues(alpha: 0.4)
              : AppColor.cRed.withValues(alpha: 0.4),
        ),
      ),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              good ? Icons.check_circle_outline : Icons.error_outline,
              size: 18.r,
              color: good ? AppColor.themeNavyBlueColor : AppColor.cRed,
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                message,
                style: pRegular12.copyWith(
                  color: isDark ? DarkThemeColor.cText : AppColor.cText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productCard(
    BuildContext context,
    StocktakeProduct product,
    bool isDark,
  ) {
    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 12.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            product.name,
            style: pSemiBold14.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          SizedBox(height: 10.h),

          /* THE PARENT'S OWN FIGURES ARE SHOWN FOR A MATRIX PRODUCT TOO, with the explanation
             beside them. The column exists and the server will write it, but a shopper buys
             against the VARIANT's figure — so hiding the parent would make one of the two
             uncorrectable, and showing it without saying so would invite a merchant to count the
             shelf into a number nothing sells from. */
          _figures(product.line, isDark),

          if (product.variantProduct) ...<Widget>[
            SizedBox(height: 6.h),
            Text(
              'sells_from_its_options'.tr,
              style: pRegular10.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
          ],

          if (product.line.overCommittedSentence != null) ...<Widget>[
            SizedBox(height: 8.h),
            /* THE SERVER'S SENTENCE, with its own count interpolated there and not here. The web
               screen prints the same key, so one situation is explained identically. */
            Text(
              product.line.overCommittedSentence!,
              style: pRegular10.copyWith(color: AppColor.cRed),
            ),
          ],

          if (!product.line.reservedAgrees || !product.line.heldAgrees) ...<Widget>[
            SizedBox(height: 8.h),
            /* PUBLISHED RATHER THAN SWALLOWED: the server checks each figure against a second
               reading of itself, and a merchant looking at a number whose two readers disagree is
               entitled to be told so rather than shown the number alone. */
            Text(
              'figures_disagree'.tr,
              style: pRegular10.copyWith(color: AppColor.cRed),
            ),
          ],

          for (final StocktakeVariant variant in product.variants) ...<Widget>[
            SizedBox(height: 10.h),
            _variantBlock(variant, isDark),
          ],

          if (controller.page.value.mayWrite) ...<Widget>[
            SizedBox(height: 12.h),
            Row(
              children: <Widget>[
                Expanded(
                  child: _writeAction(
                    label: 'count_stock'.tr,
                    icon: Icons.checklist,
                    isDark: isDark,
                    onTap: () => _openWriteSheet(
                      context: context,
                      product: product,
                      mode: StocktakeWriteMode.count,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: _writeAction(
                    label: 'adjust_stock'.tr,
                    icon: Icons.tune,
                    isDark: isDark,
                    onTap: () => _openWriteSheet(
                      context: context,
                      product: product,
                      mode: StocktakeWriteMode.adjust,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _variantBlock(StocktakeVariant variant, bool isDark) {
    return Container(
      padding: EdgeInsets.all(10.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cBackGround : AppColor.cLight,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            variant.label,
            style: pRegular12.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          SizedBox(height: 6.h),
          _figures(variant.line, isDark),
        ],
      ),
    );
  }

  /// THE THREE FIGURES, AND THEY ARE THREE NUMBERS RATHER THAN ONE.
  ///
  /// `recorded` is what the column holds and what a count is typed against; `available` is what may
  /// still be sold, `max(0, recorded − held)`; `held` is what is promised out of it. They differ
  /// exactly when stock is reserved, and collapsing them would either hide a commitment or claim
  /// reserved units are sellable. Every one is read from the server; nothing here is computed.
  Widget _figures(StocktakeLine line, bool isDark) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _figure('recorded_now'.tr, '${line.recorded}', isDark),
        ),
        Expanded(
          child: _figure('free_to_reserve'.tr, '${line.available}', isDark),
        ),
        Expanded(
          child: _figure('reserved_units'.tr, '${line.held}', isDark),
        ),
      ],
    );
  }

  Widget _figure(String label, String value, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: pRegular10.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          value,
          style: pSemiBold14.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
        ),
      ],
    );
  }

  Widget _writeAction({
    required String label,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Obx(
      () => OutlinedButton.icon(
        onPressed: controller.isSaving.value ? null : onTap,
        icon: Icon(
          icon,
          size: 16.r,
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
        label: Text(
          label,
          style: pRegular12.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: Size(44.w, kMinInteractiveDimension),
          padding: EdgeInsets.symmetric(horizontal: 8.w),
        ),
      ),
    );
  }

  /// Open the COUNT or ADJUST sheet for one product and let the controller report what came back.
  ///
  /// **THE REASON SET COMES FROM THE PAGE THE MERCHANT IS READING**, which is the server's own
  /// `adjustment_reasons` for this request. A sheet built from a local list would offer a reason the
  /// write door refuses the day either side changes.
  Future<void> _openWriteSheet({
    required BuildContext context,
    required StocktakeProduct product,
    required StocktakeWriteMode mode,
  }) async {
    await showStocktakeWriteSheet(
      context: context,
      mode: mode,
      product: product,
      reasons: controller.page.value.adjustmentReasons,
      failureReason: () => controller.writeMessage.value,
      lastOutcome: () => controller.writeOutcome.value,
      onSave:
          ({
            required int variantId,
            required int quantity,
            required int shown,
            required String reason,
          }) async {
            if (mode == StocktakeWriteMode.count) {
              return controller.count(
                productId: product.productId,
                counted: quantity,
                shown: shown,
                variantId: variantId,
              );
            }

            return controller.adjust(
              productId: product.productId,
              delta: quantity,
              reason: reason,
              variantId: variantId,
            );
          },
    );
  }

  Widget _loadMoreButton(bool isDark) {
    return Obx(
      () => Center(
        child: controller.isLoadingMore.value
            ? Padding(
                padding: EdgeInsets.symmetric(vertical: 8.h),
                child: SizedBox(
                  height: 22.r,
                  width: 22.r,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : OutlinedButton(
                onPressed: controller.loadMore,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(120.w, kMinInteractiveDimension),
                ),
                child: Text(
                  'show_more_products'.tr,
                  style: pSemiBold14.copyWith(
                    color: isDark ? DarkThemeColor.cText : AppColor.cText,
                  ),
                ),
              ),
      ),
    );
  }
}

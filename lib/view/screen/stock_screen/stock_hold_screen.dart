import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/stock_controller/stock_hold_controller.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/core/permissions/merchant_permissions.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/widget/stock_hold_place_dialog.dart';
import '../../new_widgets/shimmer.dart';

/// `INV-002` — RESERVED STOCK, THE APP'S HALF.
///
/// The browser has had this screen since `INV-002`; the three admin API doors it needs were
/// published with the note that *"no installed copy of the app calls it yet"*, and this is the copy
/// that does. A merchant holding only a phone could not see which units were promised, could not
/// free units a stale reservation was freezing, and could not promise any.
///
/// -----------------------------------------------------------------------------------------------
/// THE VOCABULARY IS THE WEB SCREEN'S, IN BOTH LANGUAGES
/// -----------------------------------------------------------------------------------------------
///
/// Every heading, column and button here is the string `resources/views/stock_hold/index.blade.php`
/// prints, and the Arabic is the one `resources/lang/ar.json` already carries for it — so the phone
/// and the browser describe one reservation identically rather than nearly. The SENTENCES (the
/// holder-type labels, the over-committed explanation, both release outcomes and all ten refusals)
/// are not translated in this app at all: they arrive composed in the merchant's language, from the
/// server's one vocabulary.
///
/// -----------------------------------------------------------------------------------------------
/// THREE EMPTY SCREENS THAT MEAN DIFFERENT THINGS, AND NONE MAY BE SPELLED AS ANOTHER
/// -----------------------------------------------------------------------------------------------
///
///   * the request failed — ERROR BEFORE EMPTY, because "nothing is reserved" told to a merchant
///     whose network dropped invites them to sell units somebody is waiting for;
///   * the installation has no reservation ledger — `ledger_installed: false`, a fact about the
///     deployment, which the server publishes precisely so a client need not guess;
///   * nothing is reserved — the ordinary empty state.
///
/// -----------------------------------------------------------------------------------------------
/// NOTHING HERE PINS A DIRECTION
/// -----------------------------------------------------------------------------------------------
///
/// No `EdgeInsets.only(left:)`, no `TextAlign.left`, no `Alignment.centerLeft`. `EdgeInsetsDirectional`
/// and `CrossAxisAlignment.start` resolve against the ambient direction, which `GetMaterialApp` sets
/// from the locale. `test/rtl/` asserts this family.
class StockHoldScreen extends StatefulWidget {
  /// When set, the screen shows THIS product's lines instead of the store's held lines, and the
  /// reserve door is offered — the product and its name are already known, which is the only reason
  /// the form can be shown without a product picker.
  final int? productId;

  /// The product's name, for the reserve form's heading. Never used as an identifier.
  final String? productName;

  const StockHoldScreen({super.key, this.productId, this.productName});

  @override
  State<StockHoldScreen> createState() => _StockHoldScreenState();
}

class _StockHoldScreenState extends State<StockHoldScreen> {
  late final StockHoldController controller = Get.put(
    StockHoldController(productId: widget.productId),
    tag: widget.productId?.toString() ?? 'store',
  );

  @override
  void dispose() {
    Get.delete<StockHoldController>(
      tag: widget.productId?.toString() ?? 'store',
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: _appBar(isDark),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          // ERROR BEFORE EMPTY — see the class note.
          if (controller.errorMessage.value.isNotEmpty &&
              !controller.hasAnything) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final StockHoldSnapshot snapshot = controller.snapshot.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
              children: <Widget>[
                if (!snapshot.ledgerInstalled) _ledgerAbsent(isDark),
                if (!_mayWrite) _readOnlyNotice(isDark),
                if (snapshot.overCommittedUnits > 0)
                  _overCommittedBanner(isDark, snapshot),
                _sectionHeading('what_is_reserved_now'.tr, isDark),
                SizedBox(height: 4.h),
                Text(
                  'every_live_reservation'.tr,
                  style: pRegular12.copyWith(
                    color: isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont,
                  ),
                ),
                SizedBox(height: 10.h),
                if (snapshot.holds.isEmpty)
                  snapshot.lines.isEmpty
                      ? _wholeLedgerEmpty(context)
                      : _inlineEmpty('nothing_is_reserved'.tr, isDark)
                else
                  ...snapshot.holds.map((h) => _holdCard(h, isDark)),
                if (snapshot.lines.isNotEmpty) ...<Widget>[
                  SizedBox(height: 20.h),
                  _sectionHeading('free_to_reserve'.tr, isDark),
                  SizedBox(height: 10.h),
                  ...snapshot.lines.map((l) => _lineCard(l, isDark)),
                  if (snapshot.linesTruncated) ...<Widget>[
                    SizedBox(height: 8.h),
                    Text(
                      'stock_lines_truncated'.tr,
                      style: pRegular12.copyWith(
                        color: isDark
                            ? DarkThemeColor.cSecondaryText
                            : AppColor.cDarkGreyFont,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  /// `Edit Products` IS NOT `Manage Products`, and this screen is reachable for the latter alone.
  ///
  /// `mayOffer` answers true when the app holds NO permission list — an older server that does not
  /// publish one — so the controls are offered and the server remains the decision. It is the
  /// refusal that is authoritative, never this.
  bool get _mayWrite =>
      MerchantPermissions.current.mayOffer(Permissions.editProducts);

  PreferredSizeWidget _appBar(bool isDark) {
    return AppBar(
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Semantics(
        header: true,
        child: Text(
          'reserved_stock'.tr,
          style: pSemiBold18.copyWith(
            color: isDark ? DarkThemeColor.cText : AppColor.cText,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      actions: <Widget>[
        // THE RESERVE DOOR IS OFFERED ONLY WHERE A PRODUCT IS KNOWN. The web form picks one from a
        // dropdown of the store's catalogue; this app reaches the form from the product itself, so
        // there is no picker to get wrong and no second list to keep in step. Opened store-wide,
        // the screen reads and releases.
        if (widget.productId != null && widget.productId! > 0 && _mayWrite)
          IconButton(
            tooltip: 'reserve_units_for_something'.tr,
            onPressed: _openPlaceDialog,
            constraints: BoxConstraints(minWidth: 44.w, minHeight: 44.h),
            icon: Icon(
              Icons.lock_outline,
              color: isDark ? DarkThemeColor.cText : AppColor.blueColor,
            ),
          ),
      ],
    );
  }


  /// AN EMPTY LEDGER, WHICH *IS* WHAT `EmptyState` IS FOR -- and the shared widget is used here
  /// for a reason a local note cannot supply: it is a `liveRegion`, so a screen reader is TOLD the
  /// list was replaced. A merchant using one otherwise hears the screen simply go quiet.
  ///
  /// BOUNDED, because `EmptyState` builds a `CustomScrollView`: placed straight into this screen's
  /// `ListView` it is a viewport inside a viewport with unbounded height, which Flutter answers by
  /// failing layout. `customers/customer_screen.dart` already solved that the same way -- a
  /// `SizedBox` of half the viewport with the widget centred in it -- so this is the app's own
  /// pattern and not a new one.
  ///
  /// IT REPLACES THE *SECTION* NOTE ONLY WHEN THERE IS NOTHING ELSE ON THE SCREEN. With lines
  /// below it, a half-height block in the middle of the page is worse than the one-line note, which
  /// is why [_inlineEmpty] still exists and why the choice is made from `lines.isEmpty` rather than
  /// from taste. `P2-07-14`'s census is what forced the decision: it holds every collection screen
  /// to loading + empty + error through the SHARED widgets, and this screen had wired two of three.
  Widget _wholeLedgerEmpty(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * .5,
      child: Center(
        child: EmptyState(
          message: 'nothing_is_reserved'.tr,
          icon: Icons.lock_open_outlined,
        ),
      ),
    );
  }

  /// AN EMPTY *SECTION*, WHICH IS NOT WHAT `EmptyState` IS FOR — and the difference is a crash.
  ///
  /// `EmptyState` builds a `CustomScrollView` so it can fill a whole body and still be pulled to
  /// refresh. Placed inside this screen's `ListView` it is a viewport inside a viewport with
  /// unbounded height, which Flutter answers with *"Vertical viewport was given unbounded
  /// height"* — an assertion during layout, not a finder failure, so it renders as a red screen
  /// and every text assertion on the page fails at once. Found by this screen's own first run,
  /// on the three cases whose lists were empty; the populated ones passed.
  Widget _inlineEmpty(String message, bool isDark) {
    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            Icons.lock_open_outlined,
            size: 18.r,
            color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
          ),
          SizedBox(width: 8.w),
          Flexible(
            child: Text(
              message,
              style: pRegular14.copyWith(
                color: isDark
                    ? DarkThemeColor.cSecondaryText
                    : AppColor.cDarkGreyFont,
              ),
            ),
          ),
        ],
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

  /// A FACT ABOUT THE DEPLOYMENT, IN THE WEB SCREEN'S OWN WORDS.
  Widget _ledgerAbsent(bool isDark) {
    return _notice(
      isDark: isDark,
      icon: Icons.info_outline,
      text: 'reservations_not_available'.tr,
    );
  }

  Widget _readOnlyNotice(bool isDark) {
    return _notice(
      isDark: isDark,
      icon: Icons.visibility_outlined,
      text: 'reserved_stock_read_only'.tr,
    );
  }

  /// THE SENTENCE THE CLAMP CANNOT SAY, as the server composed it.
  ///
  /// `available` is `max(0, recorded - held)`, so "nothing free" and "nothing promised" are one
  /// number; this banner is the only thing on the screen that can tell a merchant which they are
  /// looking at. The server sends the sentence per line, so the first line that has one speaks for
  /// the screen and the totals carry the rest.
  Widget _overCommittedBanner(bool isDark, StockHoldSnapshot snapshot) {
    final StockHoldLine? explained = snapshot.lines
        .cast<StockHoldLine?>()
        .firstWhere(
          (l) => (l?.overCommittedSentence ?? '').isNotEmpty,
          orElse: () => null,
        );

    return _notice(
      isDark: isDark,
      icon: Icons.report_problem_outlined,
      tone: AppColor.cRed,
      text: explained?.overCommittedSentence ??
          'over_committed_units'.trParams(<String, String>{
            'count': snapshot.overCommittedUnits.toString(),
          }),
    );
  }

  Widget _notice({
    required bool isDark,
    required IconData icon,
    required String text,
    Color? tone,
  }) {
    final Color accent =
        tone ?? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor);

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 12.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18.r, color: accent),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: pRegular12.copyWith(
                color: isDark ? DarkThemeColor.cText : AppColor.cText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ONE LIVE RESERVATION.
  ///
  /// THE NAME MAY BE A LINE KEY, and such a row is shown rather than hidden: the ledger joins
  /// nothing by design, so a reservation whose product was deleted keeps holding units and the
  /// merchant must be able to reach it. Hiding it would leave stock frozen with nothing on any
  /// screen to explain why.
  Widget _holdCard(StockHoldEntry hold, bool isDark) {
    final bool busy = controller.releasingId.value == hold.id;

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            hold.name,
            style: pSemiBold14.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          SizedBox(height: 6.h),
          // UNITS AND THE REASON CARRY WORDS, not a colour or a bare number: the label is the
          // server's, already in the merchant's language.
          _row('units'.tr, hold.quantity.toString(), isDark),
          _row('what_they_are_held_for'.tr, hold.holderTypeLabel, isDark),
          _row('reference'.tr, hold.holderId, isDark),
          if ((hold.expiresAt ?? '').isNotEmpty)
            _row('until'.tr, hold.expiresAt!, isDark),
          if ((hold.note ?? '').isNotEmpty)
            _row('note_optional'.tr, hold.note!, isDark),
          if (_mayWrite) ...<Widget>[
            SizedBox(height: 8.h),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: busy ? null : () => _confirmRelease(hold),
                style: TextButton.styleFrom(
                  minimumSize: Size(44.w, 44.h),
                  foregroundColor: AppColor.cRed,
                ),
                child: busy
                    ? SizedBox(
                        width: 16.r,
                        height: 16.r,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('release_reservation'.tr, style: pSemiBold14),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// ONE PRODUCT LINE'S FIGURES.
  Widget _lineCard(StockHoldLine line, bool isDark) {
    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            line.name,
            style: pSemiBold14.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          SizedBox(height: 6.h),
          _row('reserved_units'.tr, line.held.toString(), isDark),
          _row('free_to_reserve'.tr, line.available.toString(), isDark),
          if (line.isOverCommitted)
            _row(
              'over_committed'.tr,
              line.overCommitted.toString(),
              isDark,
              tone: AppColor.cRed,
            ),
          // A FIGURE WHOSE TWO READERS DISAGREE IS PUBLISHED RATHER THAN SWALLOWED. The server
          // sends `reserved_agrees` / `held_agrees` so a client can say so; `false` also means
          // "not checked", which is why the wording does not claim a fault, only that the figure
          // is worth confirming.
          if (line.figuresDisagree)
            _row('figures_disagree'.tr, '', isDark, tone: AppColor.cRed),
        ],
      ),
    );
  }

  Widget _row(String label, String value, bool isDark, {Color? tone}) {
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: pRegular12.copyWith(
                color: tone ??
                    (isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont),
              ),
            ),
          ),
          if (value.isNotEmpty) SizedBox(width: 8.w),
          if (value.isNotEmpty)
            Text(
              value,
              style: pSemiBold12.copyWith(
                color: tone ?? (isDark ? DarkThemeColor.cText : AppColor.cText),
              ),
            ),
        ],
      ),
    );
  }

  /// RELEASING UNITS IS CONFIRMED FIRST, and the confirmation names the reservation.
  ///
  /// It changes what a shop can sell, and the action is one tap from a list — the same reason the
  /// web screen's button carries a confirmation. The dialog names the product and the units rather
  /// than asking "are you sure", so a merchant who opened the wrong row can see that they did.
  Future<void> _confirmRelease(StockHoldEntry hold) async {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor:
              isDark ? DarkThemeColor.cCardBackground : Colors.white,
          title: Text(
            'release_reservation'.tr,
            style: pSemiBold16.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
          content: SingleChildScrollView(
            child: Text(
              'release_reservation_confirm'.trParams(<String, String>{
                'units': hold.quantity.toString(),
                'product': hold.name,
              }),
              style: pRegular14.copyWith(
                color: isDark ? DarkThemeColor.cText : AppColor.cText,
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: TextButton.styleFrom(minimumSize: Size(44.w, 44.h)),
              child: Text('cancel'.tr),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(
                minimumSize: Size(44.w, 44.h),
                foregroundColor: AppColor.cRed,
              ),
              child: Text('release_reservation'.tr),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final StockHoldOutcome outcome = await controller.release(hold.id);

    if (!mounted) return;

    // BOTH RELEASE OUTCOMES ARE A SUCCESS and differ only in words — "Stock released." and "That
    // reservation had already ended." A double tap on a phone is the ordinary case, so the second
    // is not dressed as an error.
    commonToast(
      outcome.message,
      type: outcome.ok ? AppSnackBarType.success : AppSnackBarType.error,
    );
  }

  Future<void> _openPlaceDialog() async {
    final int productId = widget.productId ?? 0;

    if (productId <= 0) return;

    await showStockHoldPlaceDialog(
      context: context,
      productName: widget.productName ?? '',
      isPlacing: () => controller.isPlacing.value,
      onSubmit: ({
        required int quantity,
        required String holderType,
        required String holderId,
        required String expiresAt,
        String? note,
      }) async {
        final StockHoldOutcome outcome = await controller.place(
          productId: productId,
          // NO VARIANT, WHICH MATCHES THE WEB FORM EXACTLY. `resources/views/stock_hold/index.blade.php`
          // has no variant field either — it only DISPLAYS `#variant_id` on a reservation another
          // producer placed. The API accepts one, so the client layer carries it; offering a
          // variant picker here would be a surface the browser does not have, which is how two
          // clients come to hold different stock in different places.
          variantId: 0,
          quantity: quantity,
          holderType: holderType,
          holderId: holderId,
          expiresAt: expiresAt,
          note: note,
        );

        if (outcome.ok) {
          commonToast(outcome.message);
        }

        // THE REFUSAL IS RETURNED RATHER THAN TOASTED, so the dialog can keep the typed values and
        // show the server's sentence beside the field the merchant must change. A toast over a
        // closed dialog loses the form.
        return outcome.ok ? null : outcome.message;
      },
    );
  }
}

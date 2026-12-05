import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/controller/delivery_boy/delivery_boy_controller.dart';
import '../../core/controller/order_controller/order_controller.dart';
import '../../core/model/cod_collection.dart';
import '../../core/model/delivery_boy_model.dart';
import '../../utils/colors.dart';
import '../../utils/store_syria_brand.dart';
import '../../utils/prefer.dart';
import '../widget/app_dialog.dart';
import '../widget/common_drop_down_widget.dart';
import '../widget/common_snak_bar_widget.dart';
import 'app_txt_field.dart';

/// `P04-FL-03` / `J57` -- RECORD THE CASH COLLECTION FOR ONE COD ORDER.
/// =================================================================================================
///
/// WHAT A MERCHANT CAN DO HERE THAT THEY COULD NOT BEFORE. Repo A's `P04-COD-01` promoted the
/// `cod_collection_events` migration, which turned `CodSettlementRule`'s gate on -- and that gate
/// closed `Api\DashboardController::updateStatus()`, the only endpoint this app has ever written a
/// payment status through. So a merchant marking a COD order **Paid** in this app is refused with
/// *"Record the cash collection before marking this order paid."* and, until this sheet, had
/// nowhere to record one. That is the shape owner ruling `J57` refused in terms: *"Complete the
/// approved collection and settlement workflow rather than declaring the functionality complete
/// through a disabled door alone."*
///
/// -------------------------------------------------------------------------------------------------
///  THE CLIENT ASSERTS AS LITTLE AS IT CAN, AND THAT IS DELIBERATE
/// -------------------------------------------------------------------------------------------------
///
/// Every rule about what makes a collection VERIFIED is the server's -- the collector must belong
/// to the order's store, the amount must settle the order's own total, the evidence must carry a
/// traceable reference whose length is store configuration, and `collected_at` must be a time the
/// column can hold. This sheet validates only what it can know without a second copy of those
/// rules: that a field is not blank, and that a number is a number. A client-side copy of a
/// server rule drifts, and the server's refusal names the field and the permitted set in a sentence
/// the merchant can act on -- which a local "invalid" could not.
///
/// THE ONE THING IT DOES PRE-FILL IS THE AMOUNT, from the order's own total, because the server
/// refuses an amount that does not settle the order and a merchant typing it from memory is a
/// refusal waiting to happen.
///
/// -------------------------------------------------------------------------------------------------
///  A PENDING COLLECTION IS DRAWN AS PENDING -- OWNER RULING `J270`
/// -------------------------------------------------------------------------------------------------
///
/// *"An unconfirmed collection may remain pending, but must not be represented as settled."* A
/// merchant recording that a COURIER took the cash is a workflow the ruling keeps open, and such an
/// event RECORDS without SETTLING until that courier confirms it through their own door. So the
/// outcome is read back from the server's `settles` -- never assumed from the request -- and
/// [CodCollectionOutcome] fails CLOSED when it cannot read it. The two outcomes get two different
/// sentences and two different toast types; one sentence for both would let a merchant read a
/// pending collection as a settled one.
///
/// -------------------------------------------------------------------------------------------------
///  THE COLLECTOR CHOICE DOES NOT CONFER AUTHORITY, AND IT IS WORTH KNOWING WHY IT IS OFFERED
/// -------------------------------------------------------------------------------------------------
///
/// Repo A's `J410` option D ruling is that *"caller-selected strings must not determine which
/// security or evidence policy applies"*, and its server answers that by applying the STRICTEST
/// policy to any event whose collector type was not derived from authenticated context. So this
/// control records WHO the merchant says took the cash -- which the 2026-10-24 decision requires be
/// kept -- and cannot buy a weaker rule. `recorded_by` and `recorded_by_type` are the server's to
/// write and are not on the wire at all.
void showCodCollectionSheet({
  required BuildContext context,
  required int orderId,
  required String productOrderId,
  required String orderTotal,
  VoidCallback? onRecorded,
}) {
  final OrderController orders = Get.find<OrderController>();

  final DeliveryBoyController couriers =
      Get.isRegistered<DeliveryBoyController>()
          ? Get.find<DeliveryBoyController>()
          : Get.put(DeliveryBoyController());

  /// FETCHED ONLY WHEN THE LIST IS EMPTY. The controller caches, and re-fetching on every open
  /// would spend a request to replace a list the merchant is already looking at.
  if (couriers.deliveryBoyList.isEmpty) {
    couriers.getDeliveryBoysData();
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CodCollectionSheet(
      orders: orders,
      couriers: couriers,
      orderId: orderId,
      productOrderId: productOrderId,
      orderTotal: orderTotal,
      onRecorded: onRecorded,
    ),
  );
}

class _CodCollectionSheet extends StatefulWidget {
  const _CodCollectionSheet({
    required this.orders,
    required this.couriers,
    required this.orderId,
    required this.productOrderId,
    required this.orderTotal,
    this.onRecorded,
  });

  final OrderController orders;
  final DeliveryBoyController couriers;
  final int orderId;
  final String productOrderId;
  final String orderTotal;
  final VoidCallback? onRecorded;

  @override
  State<_CodCollectionSheet> createState() => _CodCollectionSheetState();
}

class _CodCollectionSheetState extends State<_CodCollectionSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _amount;
  final TextEditingController _evidence = TextEditingController();
  final TextEditingController _companyId = TextEditingController();

  String _collectorType = CodCollector.merchant;
  int? _courierId;
  DateTime _collectedAt = DateTime.now();

  @override
  void initState() {
    super.initState();

    /// PRE-FILLED WITH THE ORDER'S OWN TOTAL, and the separators stripped rather than kept.
    /// `final_price` arrives formatted for display (`51,800`), and PHP's `is_numeric()` answers
    /// FALSE for a thousands separator -- so passing the display string through would be refused
    /// with a message about a number the merchant never typed.
    _amount = TextEditingController(
      text: widget.orderTotal.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _evidence.dispose();
    _companyId.dispose();
    super.dispose();
  }

  /// WHICH id goes on the wire, by collector type.
  ///
  /// `merchant` USES THE SIGNED-IN USER and never asks. The server resolves it against the store's
  /// own owner or, through `User::creatorId()`, its staff -- so the honest value is who is actually
  /// recording, and offering a free field would invite a merchant to name somebody else.
  int? get _collectorId {
    switch (_collectorType) {
      case CodCollector.courier:
        return _courierId;
      case CodCollector.deliveryCompany:
        return int.tryParse(
          CodCollectionRequest.asciiDigits(_companyId.text.trim()),
        );
      default:
        return int.tryParse(Prefs.getUserID());
    }
  }

  Future<void> _pickCollectedAt() async {
    final DateTime now = DateTime.now();

    final DateTime? day = await showDatePicker(
      context: context,
      initialDate: _collectedAt.isAfter(now) ? now : _collectedAt,
      // A collection cannot have happened before the shop existed or after now, and the server
      // bounds the column's own range separately.
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );

    if (day == null || !mounted) return;

    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_collectedAt),
    );

    if (!mounted) return;

    setState(() {
      _collectedAt = DateTime(
        day.year,
        day.month,
        day.day,
        time?.hour ?? _collectedAt.hour,
        time?.minute ?? _collectedAt.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final int? collectorId = _collectorId;

    /// NOTHING IS POSTED WITHOUT A COLLECTOR. The server refuses a missing id by name, but a
    /// request that cannot possibly succeed is a round trip spent to be told something this sheet
    /// already knows -- and for `merchant` the id comes from the session rather than the form, so
    /// the form's own validator cannot speak for it.
    if (collectorId == null || collectorId <= 0) {
      /// SAID, NOT SWALLOWED. An earlier draft returned after a bare `setState(() {})`, which is
      /// a DEAD BUTTON: the merchant presses Record and nothing happens anywhere. It is reachable
      /// two ways and neither is hypothetical -- a session with no cached `users.id`, and
      /// `courier` chosen in a store that has no couriers, where the dropdown carrying the
      /// validator is not in the tree at all so nothing marks the form invalid.
      commonToast(
        type: AppSnackBarType.warning,
        'cod_collector_required'.tr,
      );

      return;
    }

    final CodCollectionOutcome? outcome = await widget.orders.recordCodCollection(
      request: CodCollectionRequest(
        orderId: widget.orderId,
        collectorType: _collectorType,
        collectorId: collectorId,
        amount: _amount.text,
        collectedAt: _collectedAt,
        evidence: _evidence.text,
      ),
    );

    if (!mounted) return;

    /// THE SHEET STAYS OPEN ON A REFUSAL, and that is the point rather than an oversight: the
    /// server's sentence names the field and the merchant's own entry is still in front of them to
    /// correct. Closing it would make them retype everything to act on the message.
    if (outcome == null) return;

    Navigator.of(context).pop();
    widget.onRecorded?.call();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color cardColor = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color primaryText = isDark ? Colors.white : const Color(0xFF0F1A2E);
    final Color secondaryText =
        isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C);
    final Color borderColor =
        isDark ? const Color(0xFF2E4266) : AppColor.cBorder;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20.w,
            right: 20.w,
            top: 20.h,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20.h,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(primaryText, secondaryText, isDark),

                ..._priorPendingNotice(isDark),

                SizedBox(height: 18.h),

                _label('cod_who_collected'.tr, secondaryText),
                SizedBox(height: 8.h),
                _collectorChoices(borderColor, primaryText, isDark),

                SizedBox(height: 16.h),

                ..._collectorIdentity(secondaryText, primaryText),

                AppTextField(
                  key: const Key('cod-amount-field'),
                  title: 'cod_amount_collected'.tr,
                  hint: widget.orderTotal,
                  controller: _amount,
                  icon: Icons.payments_outlined,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  // Arabic-Indic digits are ALLOWED through and normalised on the way out by
                  // `CodCollectionRequest.asciiDigits`. Filtering them away here would make an
                  // Arabic keyboard type into a field that stays empty.
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[0-9٠-٩.]'),
                    ),
                  ],
                  validator: (value) {
                    final String text = CodCollectionRequest.asciiDigits(
                      (value ?? '').trim(),
                    );

                    if (text.isEmpty) return 'please_enter_amount'.tr;

                    final double? amount = double.tryParse(text);

                    if (amount == null || amount <= 0) {
                      return 'please_enter_valid_amount'.tr;
                    }

                    // AND NOT "it must equal the total". That rule is the server's, with a
                    // tolerance this client does not know; a local copy would drift and would
                    // refuse a legitimate entry in its own words instead of the server's.
                    return null;
                  },
                ),

                SizedBox(height: 6.h),
                Text(
                  '${'cod_order_total'.tr}: ${widget.orderTotal}',
                  style: TextStyle(fontSize: 11.sp, color: secondaryText),
                ),

                SizedBox(height: 16.h),

                _label('cod_collected_at'.tr, secondaryText),
                SizedBox(height: 8.h),
                _collectedAtControl(borderColor, primaryText, secondaryText),

                SizedBox(height: 16.h),

                AppTextField(
                  key: const Key('cod-evidence-field'),
                  title: 'cod_evidence'.tr,
                  hint: 'cod_evidence_hint'.tr,
                  controller: _evidence,
                  icon: Icons.receipt_long_outlined,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLines: 3,
                  // The COLUMN's own ceiling, which repo A's validator states as 16,000
                  // characters because Laravel's `max` counts characters and the column counts
                  // bytes. Not a judgement about content -- that is the server's.
                  maxLength: 16000,
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'cod_evidence_required'.tr;
                    }

                    return null;
                  },
                ),

                SizedBox(height: 4.h),
                Text(
                  'cod_evidence_help'.tr,
                  style: TextStyle(fontSize: 11.sp, color: secondaryText),
                ),

                SizedBox(height: 20.h),

                _submitButton(isDark),

                SizedBox(height: 10.h),

                /// THE SEPARATION, SAID OUT LOUD. Recording a collection is not a settlement --
                /// owner decision `D-06` -- and a merchant who expects the order to flip to Paid
                /// and finds it Unpaid will read that as a broken screen rather than as the rule.
                Text(
                  'cod_recording_is_not_settlement'.tr,
                  style: TextStyle(fontSize: 11.sp, color: secondaryText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(Color primaryText, Color secondaryText, bool isDark) {
    return Row(
      children: [
        Container(
          width: 44.w,
          height: 44.w,
          decoration: BoxDecoration(
            color: AppColor.themeNavyBlueColor.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(14.r),
          ),
          child: Icon(
            Icons.payments_outlined,
            color: isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue,
            size: 22.sp,
          ),
        ),

        SizedBox(width: 12.w),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// A HEADING LANDMARK. `sheet_accessibility_guidelines_test.dart`'s rule for every
              /// other sheet in this directory: the title is the first thing a screen reader
              /// should land on, and a bare `Text` is not a heading.
              Semantics(
                header: true,
                child: Text(
                  'record_cash_collection'.tr,
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
              ),
              SizedBox(height: 3.h),
              Text(
                '${'cod_order_reference'.tr} ${widget.productOrderId}',
                style: TextStyle(fontSize: 12.sp, color: secondaryText),
              ),
            ],
          ),
        ),

        /// AN ICON-ONLY CONTROL NEEDS A NAME AND A 48dp TARGET, which is the repair
        /// `balance_bottomsheet.dart` records for its own close button: the circle keeps its size
        /// and the box carries the target.
        Semantics(
          button: true,
          label: 'close'.tr,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: SizedBox(
              width: kMinInteractiveDimension,
              height: kMinInteractiveDimension,
              child: Center(
                child: Container(
                  padding: EdgeInsets.all(6.w),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF213252)
                        : const Color(0xFFF7F8FA),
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
    );
  }

  Widget _label(String text, Color color) => Text(
        text,
        style: TextStyle(
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      );

  Widget _collectorChoices(
    Color borderColor,
    Color primaryText,
    bool isDark,
  ) {
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.h,
      children: [
        for (final String type in CodCollector.all)
          _collectorChip(
            type: type,
            borderColor: borderColor,
            primaryText: primaryText,
            isDark: isDark,
          ),
      ],
    );
  }

  Widget _collectorChip({
    required String type,
    required Color borderColor,
    required Color primaryText,
    required bool isDark,
  }) {
    final bool selected = _collectorType == type;

    /// THE MEASURED BRAND PAIR, not the surrounding accent. `AppColor.cGreenFont` is the brand
    /// cyan at 2.63:1 on white -- an accent and a dark-surface brand, never light-mode text -- so
    /// a filled chip uses `StoreSyriaBrand.blue` in light and `cyanOnDark` in dark, with its ink
    /// chosen by `AppButton.labelFor()`. The same rule `_fulfilmentStageControl` records.
    final Color fill = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final String text = CodCollector.labelFor(type);

    return Semantics(
      button: true,
      selected: selected,
      label: text,
      excludeSemantics: true,
      child: SizedBox(
        height: kMinInteractiveDimension,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: Key('cod-collector-$type'),
              borderRadius: BorderRadius.circular(20.r),
              onTap: () => setState(() {
                _collectorType = type;
              }),
              child: Container(
                constraints: BoxConstraints(minHeight: 44.h),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? fill : Colors.transparent,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: selected ? fill : borderColor),
                ),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppButton.labelFor(fill) : primaryText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The courier row matching [_courierId], or null.
  ///
  /// Written out rather than taken from `firstWhereOrNull`, which is a `package:collection`
  /// extension this file would otherwise be the only reason to import.
  DeliveryBoyData? _selected(List<DeliveryBoyData> list) {
    for (final DeliveryBoyData courier in list) {
      if (courier.id == _courierId) return courier;
    }

    return null;
  }

  /// A COLLECTION THIS SESSION ALREADY RECORDED AGAINST THIS ORDER, AND STILL PENDING.
  ///
  /// OWNER RULING `J270`, VERBATIM: *"An unconfirmed collection may remain pending, but must not
  /// be represented as settled."* A courier collection a merchant enters is exactly that -- it
  /// waits for that courier's own confirmation -- and the toast that said so is gone by the time
  /// they open this sheet again. Without this, re-opening the sheet shows a blank form that
  /// claims nothing, and the most natural reading of a blank form is that the first attempt did
  /// not take.
  ///
  /// SESSION-SCOPED AND STATED AS SUCH, and the reason CHANGED on 2026-12-05 without changing
  /// the behaviour. This said *"`api/admin/vieworder` carries no key about a cash collection, so
  /// there is nothing to re-read after a restart"*; under `P04-FL-03` that endpoint now carries the
  /// authoritative state and the order detail screen draws it. What this notice still covers is the
  /// WINDOW the server cannot: a collection recorded since the last detail fetch, which is the
  /// common case for a merchant who records one and immediately reopens this sheet. Its ABSENCE
  /// therefore still claims nothing at all -- which is why it says *recorded in this session*
  /// rather than *no collection recorded*.
  ///
  /// IT NEVER FIRES FOR A SETTLED ONE. `settles == true` is not a pending state and has its own
  /// sentence at the moment it happens.
  List<Widget> _priorPendingNotice(bool isDark) {
    final CodCollectionOutcome? prior = widget.orders.lastCodCollection.value;

    if (prior == null || prior.settles || prior.orderId != widget.orderId) {
      return const <Widget>[];
    }

    final Color fill = isDark
        ? const Color(0xFF3A2E12)
        : const Color(0xFFFFF4D6);
    final Color ink = isDark ? const Color(0xFFFFD98A) : const Color(0xFF5C4208);

    return <Widget>[
      SizedBox(height: 14.h),
      Semantics(
        container: true,
        child: Container(
          key: const Key('cod-prior-pending'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.hourglass_bottom_outlined, size: 18.sp, color: ink),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'cod_prior_pending'.tr,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    if (prior.pendingReason != null) ...<Widget>[
                      SizedBox(height: 4.h),
                      // THE SERVER'S OWN REASON, verbatim: it is the only thing that says which
                      // confirmation is outstanding.
                      Text(
                        prior.pendingReason!,
                        style: TextStyle(fontSize: 11.sp, color: ink),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// WHICH collector, by type. Three different questions and three different controls.
  List<Widget> _collectorIdentity(Color secondaryText, Color primaryText) {
    switch (_collectorType) {
      case CodCollector.courier:
        return <Widget>[
          Obx(() {
            final List<DeliveryBoyData> list = widget.couriers.deliveryBoyList;

            /// AN EMPTY LIST IS SAID, NOT DRAWN AS AN EMPTY PICKER. A store with no couriers
            /// cannot record a courier collection at all, and a dropdown with nothing in it reads
            /// as a loading failure.
            if (list.isEmpty) {
              return Padding(
                padding: EdgeInsets.only(bottom: 16.h),
                child: Text(
                  'cod_no_couriers'.tr,
                  style: TextStyle(fontSize: 12.sp, color: secondaryText),
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.only(bottom: 16.h),
              child: KeyedSubtree(
                key: const Key('cod-courier-dropdown'),
                child: commonDropdownButtonWidget<DeliveryBoyData>(
                labelText: 'cod_which_courier'.tr,
                hint: 'cod_select_courier'.tr,
                value: _selected(list),
                list: list,
                itemLabel: (d) => d.name ?? '#${d.id}',
                onChanged: (d) => setState(() {
                  _courierId = d?.id;
                }),
                validator: (d) =>
                    d == null ? 'cod_select_courier'.tr : null,
              ),
              ),
            );
          }),
        ];

      case CodCollector.deliveryCompany:
        return <Widget>[
          AppTextField(
            key: const Key('cod-collector-id-field'),
            title: 'cod_which_company'.tr,
            hint: 'cod_company_id_hint'.tr,
            controller: _companyId,
            icon: Icons.local_shipping_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]')),
            ],
            validator: (value) {
              final int? id = int.tryParse(
                CodCollectionRequest.asciiDigits((value ?? '').trim()),
              );

              return id == null || id <= 0 ? 'cod_company_id_hint'.tr : null;
            },
          ),
          SizedBox(height: 16.h),
        ];

      default:
        /// THE SIGNED-IN USER, STATED RATHER THAN ASKED FOR. The server resolves this id against
        /// the store's own owner or its staff, so there is nothing for the merchant to choose and
        /// a free field would only let them name somebody else.
        final bool known = (int.tryParse(Prefs.getUserID()) ?? 0) > 0;

        return <Widget>[
          Padding(
            padding: EdgeInsets.only(bottom: 16.h),
            child: Row(
              children: [
                Icon(
                  known ? Icons.person_outline : Icons.error_outline,
                  size: 16.sp,
                  color: known ? secondaryText : AppColor.cRedText,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    known
                        ? 'cod_recorded_against_you'.tr
                        : 'cod_collector_unknown'.tr,
                    style: TextStyle(fontSize: 12.sp, color: primaryText),
                  ),
                ),
              ],
            ),
          ),
        ];
    }
  }

  Widget _collectedAtControl(
    Color borderColor,
    Color primaryText,
    Color secondaryText,
  ) {
    String two(int v) => v.toString().padLeft(2, '0');

    final String shown = '${_collectedAt.year}-${two(_collectedAt.month)}-'
        '${two(_collectedAt.day)} ${two(_collectedAt.hour)}:'
        '${two(_collectedAt.minute)}';

    return Semantics(
      button: true,
      label: '${'cod_collected_at'.tr} $shown',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('cod-collected-at'),
          borderRadius: BorderRadius.circular(12.r),
          onTap: _pickCollectedAt,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.schedule_outlined,
                  size: 18.sp,
                  color: secondaryText,
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    shown,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ),
                Text(
                  'change'.tr,
                  style: TextStyle(fontSize: 12.sp, color: secondaryText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _submitButton(bool isDark) {
    return Obx(() {
      final bool busy = widget.orders.isRecordingCodCollection.value;

      /// `52.h` IS A SCALE, NOT A PIXEL SIZE -- ScreenUtil multiplies it against the app's own
      /// 360x800 `designSize`, so a value clearing Material's 48 there measures 45.5 on a 360x640
      /// viewport. Floored, which is inert at the design size. The repair
      /// `balance_bottomsheet.dart` records for the same control.
      return SizedBox(
        width: double.infinity,
        height:
            52.h < kMinInteractiveDimension ? kMinInteractiveDimension : 52.h,
        child: ElevatedButton(
          key: const Key('cod-submit'),
          onPressed: busy ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColor.themeNavyBlueColor,
            disabledBackgroundColor: Colors.grey.shade400,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14.r),
            ),
          ),
          child: busy
              ? SizedBox(
                  width: 22.w,
                  height: 22.w,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'record_cash_collection'.tr,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      );
    });
  }
}

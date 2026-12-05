import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/controller/order_controller/order_controller.dart';
import '../../core/model/order_shipment.dart';
import '../../utils/colors.dart';
import '../../utils/store_syria_brand.dart';
import 'app_txt_field.dart';

/// `INV-008` — RECORD ONE PARCEL AGAINST AN ORDER: WHICH LINES, AND HOW MANY UNITS OF EACH.
/// =================================================================================================
///
/// The owner's ruling of 2026-12-05 approves recorded shipments with *"order-line quantities and
/// partial fulfilment"* and asks for *"the intended merchant-facing workflow"*. This is that
/// workflow on a phone, which is where parcels are actually packed: a merchant standing at a bench
/// picks the lines going into THIS box, says how many of each, writes the waybill number the courier
/// gave them, and presses Record.
///
/// -------------------------------------------------------------------------------------------------
///  THE CEILING ON EACH LINE IS AN AFFORDANCE AND NOT THE CONTROL
/// -------------------------------------------------------------------------------------------------
///
/// Each stepper stops at that line's `remaining`, which is the figure the server computed. **It is
/// not the bound.** `api/admin/orders/shipment` recomputes what the order has left INSIDE a
/// transaction holding a row lock on the order — accounting for units that were cancelled, returned
/// or exchanged — and refuses anything over with a sentence of its own. Two phones packing the same
/// order are exactly why: the second one's figures are a few seconds old, and the lock is what makes
/// the race safe rather than the stepper.
///
/// So this sheet never says "that is too many" in its own words. It stops the plus button, and if a
/// merchant's figures are stale the SERVER's sentence is what they read — which names the line and
/// what is really left, and is the only thing that lets them fix their own entry.
///
/// -------------------------------------------------------------------------------------------------
///  THE LINE KEY IS THE ORDER'S OWN, NEVER AN INDEX
/// -------------------------------------------------------------------------------------------------
///
/// `ShipmentLine.lineKey` is `orders.product_json`'s array key as the server sends it — a STRING,
/// because `json_decode($json, true)` yields `'0'`, `'1'` for a JSON list and arbitrary keys for an
/// object. A line a customer returned in full can be absent from the figures while its neighbours
/// keep their original keys, so the position of a row in this list is not its identity. Posting an
/// index would attribute a parcel to the wrong product.
///
/// -------------------------------------------------------------------------------------------------
///  IT VALIDATES AS LITTLE AS IT CAN
/// -------------------------------------------------------------------------------------------------
///
/// The reference must be unique within the store, the carrier and tracking strings have column
/// ceilings, and whether the order may be shipped at all depends on its status, its returns and its
/// exchanges. Every one of those is the server's, with a refusal that names the rule. This sheet
/// checks only that at least one line carries a unit — because a request that cannot possibly succeed
/// is a round trip spent to be told something the sheet already knows, and because the server's
/// refusal for an empty parcel ("Choose at least one line...") is a sentence about a form it cannot
/// see.
void showOrderShipmentSheet({
  required BuildContext context,
  required int orderId,
  required ShipmentPosition position,
  VoidCallback? onRecorded,
}) {
  final OrderController orders = Get.find<OrderController>();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _OrderShipmentSheet(
      orders: orders,
      orderId: orderId,
      position: position,
      onRecorded: onRecorded,
    ),
  );
}

class _OrderShipmentSheet extends StatefulWidget {
  const _OrderShipmentSheet({
    required this.orders,
    required this.orderId,
    required this.position,
    this.onRecorded,
  });

  final OrderController orders;
  final int orderId;
  final ShipmentPosition position;
  final VoidCallback? onRecorded;

  @override
  State<_OrderShipmentSheet> createState() => _OrderShipmentSheetState();
}

class _OrderShipmentSheetState extends State<_OrderShipmentSheet> {
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _carrier = TextEditingController();
  final TextEditingController _tracking = TextEditingController();

  /// `line_key` → units chosen for this parcel. Absent means none.
  final Map<String, int> _units = <String, int>{};

  @override
  void dispose() {
    _reference.dispose();
    _carrier.dispose();
    _tracking.dispose();
    super.dispose();
  }

  /// The lines a parcel can still take. A fully shipped line is NOT offered a stepper and is not
  /// listed here either — the order screen's own card is where a merchant reads what has gone.
  List<ShipmentLine> get _shippable =>
      widget.position.lines.where((line) => line.remaining > 0).toList(growable: false);

  int get _chosen => _units.values.fold<int>(0, (a, b) => a + b);

  void _change(ShipmentLine line, int delta) {
    final int current = _units[line.lineKey] ?? 0;
    final int next = current + delta;

    setState(() {
      if (next <= 0) {
        _units.remove(line.lineKey);
        return;
      }

      /// CLAMPED TO WHAT THE SERVER SAID WAS LEFT. Not a bound — see the header — but a control
      /// that lets a merchant type past it is a control that invites a refusal.
      _units[line.lineKey] = next > line.remaining ? line.remaining : next;
    });
  }

  Future<void> _submit() async {
    /// NOTHING IS POSTED FOR AN EMPTY PARCEL. The server refuses it by name, but its sentence is
    /// about a form it cannot see, and a merchant who pressed Record and watched a toast appear
    /// with nothing selected is reading an error about their own omission in the wrong place.
    if (_chosen <= 0) {
      setState(() {});
      return;
    }

    final bool ok = await widget.orders.recordOrderShipment(
      request: ShipmentRecordRequest(
        orderId: widget.orderId,
        units: Map<String, int>.from(_units),
        reference: _reference.text,
        carrier: _carrier.text,
        trackingNumber: _tracking.text,
      ),
    );

    if (!mounted) return;

    /// THE SHEET STAYS OPEN ON A REFUSAL, deliberately: the server's sentence names the rule and
    /// the merchant's own entry is still in front of them to correct. Closing it would make them
    /// re-pick every line to act on the message. The same posture the COD sheet records.
    if (!ok) return;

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(primaryText, secondaryText, isDark),

              SizedBox(height: 18.h),

              _label('shipment_what_is_in_the_parcel'.tr, secondaryText),

              SizedBox(height: 8.h),

              if (_shippable.isEmpty)
                Text(
                  'shipment_nothing_left_to_ship'.tr,
                  style: TextStyle(fontSize: 12.sp, color: secondaryText),
                )
              else
                for (final line in _shippable)
                  _lineRow(
                    line: line,
                    borderColor: borderColor,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                    isDark: isDark,
                  ),

              SizedBox(height: 16.h),

              AppTextField(
                key: const Key('shipment-reference-field'),
                title: 'shipment_reference'.tr,
                hint: 'shipment_reference_hint'.tr,
                controller: _reference,
                icon: Icons.confirmation_number_outlined,
                textInputAction: TextInputAction.next,
                /// THE COLUMN'S OWN CEILING (`varchar(64)`), which is a fact about storage rather
                /// than a judgement about content. Whether it is UNIQUE in this store is the
                /// server's to answer, and it does, by name.
                maxLength: 64,
                inputFormatters: <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(64),
                ],
              ),

              SizedBox(height: 4.h),
              Text(
                'shipment_reference_help'.tr,
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),

              SizedBox(height: 14.h),

              AppTextField(
                key: const Key('shipment-carrier-field'),
                title: 'shipment_carrier'.tr,
                hint: 'shipment_carrier_hint'.tr,
                controller: _carrier,
                icon: Icons.local_shipping_outlined,
                textInputAction: TextInputAction.next,
                maxLength: 191,
              ),

              SizedBox(height: 14.h),

              AppTextField(
                key: const Key('shipment-tracking-field'),
                title: 'shipment_tracking_number'.tr,
                hint: 'shipment_tracking_hint'.tr,
                controller: _tracking,
                icon: Icons.qr_code_2_outlined,
                textInputAction: TextInputAction.done,
                maxLength: 191,
              ),

              SizedBox(height: 18.h),

              _chosenSummary(secondaryText, primaryText),

              SizedBox(height: 14.h),

              _submitButton(),

              SizedBox(height: 10.h),

              /// THE SEPARATION, SAID OUT LOUD — the same courtesy the COD sheet pays for its own
              /// rule. A merchant who records a parcel and finds the order still "Confirmed" will
              /// read that as a broken screen rather than as the design, and the design is
              /// deliberate: a shipment is a parcel's fact and `delivered_status` is the order's.
              Text(
                'shipment_does_not_change_order_status'.tr,
                style: TextStyle(fontSize: 11.sp, color: secondaryText),
              ),
            ],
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
            Icons.local_shipping_outlined,
            color: isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue,
            size: 22.sp,
          ),
        ),

        SizedBox(width: 12.w),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'record_a_shipment'.tr,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
              SizedBox(height: 3.h),
              Text(
                '${'shipment_units_left_to_ship'.tr}: ${widget.position.remaining}',
                style: TextStyle(fontSize: 12.sp, color: secondaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// ONE ORDER LINE, with its four figures and a stepper.
  ///
  /// THE FOUR FIGURES ARE WHY THE CEILING IS WHAT IT IS. A merchant who sees only "1 left" on a
  /// three-unit line will read it as a bug; "ordered 3, withdrawn 2" is the same screen answering
  /// the question before it is asked. The web card prints the same four for the same reason.
  Widget _lineRow({
    required ShipmentLine line,
    required Color borderColor,
    required Color primaryText,
    required Color secondaryText,
    required bool isDark,
  }) {
    final int chosen = _units[line.lineKey] ?? 0;

    return Container(
      key: Key('shipment-line-${line.lineKey}'),
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name.trim().isEmpty ? 'shipment_line'.tr : line.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: primaryText,
                  ),
                ),
                SizedBox(height: 3.h),
                Text(
                  '${'shipment_ordered'.tr} ${line.ordered} · '
                  '${'shipment_withdrawn'.tr} ${line.withdrawn} · '
                  '${'shipment_already_shipped'.tr} ${line.shipped} · '
                  '${'shipment_remaining'.tr} ${line.remaining}',
                  style: TextStyle(fontSize: 11.sp, color: secondaryText),
                ),
              ],
            ),
          ),

          SizedBox(width: 8.w),

          _stepper(
            line: line,
            chosen: chosen,
            borderColor: borderColor,
            primaryText: primaryText,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _stepper({
    required ShipmentLine line,
    required int chosen,
    required Color borderColor,
    required Color primaryText,
    required bool isDark,
  }) {
    return Row(
      children: [
        _stepButton(
          keyValue: 'shipment-minus-${line.lineKey}',
          icon: Icons.remove,
          semanticLabel: 'shipment_take_one_out'.tr,
          enabled: chosen > 0,
          borderColor: borderColor,
          primaryText: primaryText,
          onTap: () => _change(line, -1),
        ),

        Container(
          constraints: BoxConstraints(minWidth: 34.w),
          alignment: Alignment.center,
          child: Text(
            '$chosen',
            key: Key('shipment-chosen-${line.lineKey}'),
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: primaryText,
            ),
          ),
        ),

        _stepButton(
          keyValue: 'shipment-plus-${line.lineKey}',
          icon: Icons.add,
          semanticLabel: 'shipment_put_one_in'.tr,
          /// STOPPED AT WHAT THE SERVER SAID WAS LEFT. The disabled state is the affordance; the
          /// refusal is still the server's if these figures are stale.
          enabled: chosen < line.remaining,
          borderColor: borderColor,
          primaryText: primaryText,
          onTap: () => _change(line, 1),
        ),
      ],
    );
  }

  /// A 44dp control, and the size is measured rather than assumed.
  ///
  /// WCAG 2.2 2.5.8's enhanced level and Apple's HIG floor. `kMinInteractiveDimension` is Material's
  /// 48 and is what the SHARED buttons are held to; these are two small steppers inside a row, so 44
  /// is the honest target — the same judgement, with the same reasoning, as the fulfilment-stage
  /// control on the order screen.
  ///
  /// `excludeSemantics` BECAUSE AN ICON BUTTON WITH A LABEL ANNOUNCES TWICE otherwise — the defect
  /// `P2.5-A11Y` measured on the stage control, where the name came out as
  /// "Mark as picked\nMark as picked".
  Widget _stepButton({
    required String keyValue,
    required IconData icon,
    required String semanticLabel,
    required bool enabled,
    required Color borderColor,
    required Color primaryText,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox(
        /// MATERIAL'S 48 AND NOT APPLE'S 44, and the census is what settled it.
        ///
        /// The first draft floored these at 44 on the reasoning the ORD-008 control records: two
        /// small steppers inside a row, where 44 is the honest target. `scaled_target_height_census`
        /// refused it, and the refusal is right in a way the reasoning missed — `44.h` is a SCALE,
        /// multiplied against the app's 360x800 `designSize`, so it is 44 only on a device that
        /// tall and **38.5 on a 360x640 viewport**. The ORD-008 control gets away with 44 because it
        /// is wrapped in a `SizedBox(height: kMinInteractiveDimension)` that carries the target
        /// while the pill carries the look; these steppers ARE the box, so the box has to be 48.
        width: 44.w < kMinInteractiveDimension ? kMinInteractiveDimension : 44.w,
        height: 44.h < kMinInteractiveDimension ? kMinInteractiveDimension : 44.h,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key(keyValue),
            borderRadius: BorderRadius.circular(12.r),
            onTap: enabled ? onTap : null,
            child: Opacity(
              /* The DISABLED fade band this app already uses
                 (`disabled_button_affordance_test.dart` pins 0.38-0.5). */
              opacity: enabled ? 1 : 0.5,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(icon, size: 18.sp, color: primaryText),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chosenSummary(Color secondaryText, Color primaryText) {
    final int chosen = _chosen;

    return Text(
      chosen <= 0
          ? 'shipment_choose_at_least_one_line'.tr
          : '${'shipment_in_this_parcel'.tr}: $chosen',
      key: const Key('shipment-chosen-summary'),
      style: TextStyle(
        fontSize: 12.sp,
        fontWeight: chosen <= 0 ? FontWeight.w400 : FontWeight.w700,
        color: chosen <= 0 ? secondaryText : primaryText,
      ),
    );
  }

  Widget _submitButton() {
    return Obx(() {
      final bool busy = widget.orders.isRecordingShipment.value;

      /// `52.h` IS A SCALE, NOT A PIXEL SIZE — ScreenUtil multiplies it against the app's own
      /// 360x800 `designSize`, so a value clearing Material's 48 there measures 45.5 on a 360x640
      /// viewport. Floored, which is inert at the design size. The repair
      /// `balance_bottomsheet.dart` records for the same control.
      return SizedBox(
        width: double.infinity,
        height: 52.h < kMinInteractiveDimension ? kMinInteractiveDimension : 52.h,
        child: ElevatedButton(
          key: const Key('shipment-submit'),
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
                  'record_the_shipment'.tr,
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w700),
                ),
        ),
      );
    });
  }

  Widget _label(String text, Color color) => Text(
        text,
        style: TextStyle(
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      );
}

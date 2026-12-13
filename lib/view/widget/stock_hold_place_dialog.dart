import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/view/new_widgets/app_txt_field.dart';

/// `INV-002` — RESERVE UNITS FOR SOMETHING, from the phone.
/// =================================================================================================
///
/// THE FORM ASKS FOR EVERY FIELD THE SERVICE REQUIRES, and that is the whole reason it has this
/// shape. `StockHolds::place()` refuses an empty reference as `MALFORMED` — rendered as *"Give a
/// product, a quantity and what the units are for."* — and a missing date as `NO_EXPIRY`, rendered
/// as *"Say when the reservation ends."* Both are sentences a merchant cannot act on if the form
/// never asked for the field, so all four required fields are asked for here:
///
///   * **How many units** — a positive integer.
///   * **What they are held for** — one of the two `MERCHANT_HOLDER_TYPES`; the other two values in
///     the server's vocabulary are placed by the platform, not by a merchant, and are refused here.
///   * **Reference** — the merchant's own order number or customer name, at most 64 characters,
///     which is also the key the row is upserted on (see below).
///   * **Keep it until** — a date, not in the past and not beyond the service's ceiling.
///
/// **THE REFERENCE IS AN IDENTITY, NOT A LABEL.** `product_stock_holds` carries
/// `UNIQUE (store_id, holder_type, holder_id, line_key)` and the service performs an
/// `updateOrInsert` on exactly those four, so reserving twice for the same reference REPLACES the
/// first reservation's quantity instead of adding to it. A merchant typing the same order number
/// twice has not double-booked; they have corrected themselves. The form says so under the field
/// rather than leaving it to be discovered.
///
/// NO VARIANT FIELD, WHICH MATCHES THE WEB FORM EXACTLY. `resources/views/stock_hold/index.blade.php`
/// has none either — it only displays `#variant_id` on a reservation some other producer placed.
/// The API accepts one and the client layer carries it; a picker here would be a surface the
/// browser does not have, and two clients holding stock against different lines is worse than one
/// client holding it against fewer.
///
/// THE DIALOG STAYS OPEN ON A REFUSAL. Ten of them are possible, every one a sentence about a field
/// on this form, and all ten arrive as HTTP 200 with `status: 0`. Closing the dialog to flash a
/// toast would throw away four typed fields to show a sentence that scrolls away.
///
/// THE CONTENT SCROLLS, and that is not precaution: `AlertDialog` does not scroll its content, so
/// with the keyboard up four fields and a wrapped refusal exceed the space left and the submit goes
/// off the bottom with nothing to scroll. Measured on this app's loyalty form at 76px, at the
/// DEFAULT text size; `keyboard_and_large_text_scroll_test` is the census that refuses a new UI
/// file without a scroll primitive.
Future<void> showStockHoldPlaceDialog({
  required BuildContext context,
  required String productName,
  required bool Function() isPlacing,
  required Future<String?> Function({
    required int quantity,
    required String holderType,
    required String holderId,
    required String expiresAt,
    String? note,
  }) onSubmit,
  DateTime? today,
}) {
  final TextEditingController quantityController = TextEditingController();
  final TextEditingController referenceController = TextEditingController();
  final TextEditingController noteController = TextEditingController();

  // THE CLOCK IS INJECTABLE SO A TEST CAN PICK A DATE WITHOUT ONE. A `DateTime.now()` read inside
  // the builder makes "tomorrow" a different day depending on when the suite runs, which is the
  // date-dependent-harness shape this project has already measured costing a required run four
  // false failures on the 1st of a month.
  final DateTime now = today ?? DateTime.now();

  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext dialogContext) {
      String holderType = StockHolderType.merchantPlaceable.first;
      DateTime? expiry;
      String? fieldError;
      String? refusal;

      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final bool isDark = Theme.of(context).brightness == Brightness.dark;
          final bool submitting = isPlacing();

          Future<void> pickExpiry() async {
            final DateTime? picked = await showDatePicker(
              context: context,
              // TOMORROW, NOT TODAY. `StockHolds::expiry()` refuses a date that has already
              // passed; a reservation ending today is the shortest one the merchant can mean.
              initialDate: now.add(const Duration(days: 1)),
              firstDate: now,
              lastDate: now.add(const Duration(days: 90)),
            );

            if (picked == null) return;

            setState(() {
              expiry = picked;
              refusal = null;
              fieldError = null;
            });
          }

          Future<void> submit() async {
            final int quantity =
                int.tryParse(quantityController.text.trim()) ?? 0;

            if (quantity <= 0) {
              setState(() {
                fieldError = 'stock_hold_quantity_required'.tr;
                refusal = null;
              });
              return;
            }

            if (referenceController.text.trim().isEmpty) {
              setState(() {
                fieldError = 'stock_hold_reference_required'.tr;
                refusal = null;
              });
              return;
            }

            if (expiry == null) {
              setState(() {
                fieldError = 'stock_hold_expiry_required'.tr;
                refusal = null;
              });
              return;
            }

            setState(() {
              fieldError = null;
              refusal = null;
            });

            final String? reason = await onSubmit(
              quantity: quantity,
              holderType: holderType,
              holderId: referenceController.text.trim(),
              // ISO, DATE ONLY. The service parses it and compares against a ceiling in days; a
              // time of day would be a precision the form never asked for.
              expiresAt:
                  '${expiry!.year.toString().padLeft(4, '0')}-${expiry!.month.toString().padLeft(2, '0')}-${expiry!.day.toString().padLeft(2, '0')}',
              note: noteController.text.trim(),
            );

            if (!context.mounted) return;

            if (reason == null) {
              Navigator.of(context).pop();
              return;
            }

            setState(() => refusal = reason);
          }

          return AlertDialog(
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            title: Text(
              'reserve_units_for_something'.tr,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: isDark ? DarkThemeColor.cText : AppColor.cText,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (productName.isNotEmpty)
                    Text(
                      productName,
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? DarkThemeColor.cText
                            : AppColor.cText,
                      ),
                    ),
                  SizedBox(height: 10.h),
                  AppTextField(
                    controller: quantityController,
                    title: 'how_many_units'.tr,
                    // NO `hint`, AND NOT FOR TIDINESS. `AppTextField` renders the title AND the
                    // hint as separate `Text` widgets, so passing the same string twice puts the
                    // same words on screen twice -- which is also why a test looking for that
                    // label found two widgets.
                    semanticLabel: 'how_many_units'.tr,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    enabled: !submitting,
                    autofocus: true,
                  ),
                  SizedBox(height: 12.h),
                  // THE TWO CHOICES CARRY THE WEB'S OWN WORDS. The labels come from this app's
                  // translations rather than from the server, because the form has to name them
                  // before any reservation exists to carry a server-composed label -- and the
                  // Arabic is the string `resources/lang/ar.json` already holds for the same
                  // English phrase, so the phone and the browser agree in both languages.
                  Semantics(
                    label: 'what_they_are_held_for'.tr,
                    child: DropdownButtonFormField<String>(
                      initialValue: holderType,
                      // MEASURED: WITHOUT THIS THE FIELD OVERFLOWS THE DIALOG BY 322 PIXELS.
                      // A dropdown sizes itself to its WIDEST item, and the widest here is "A
                      // promise I have made to a customer" -- a full sentence, because that is the
                      // web screen's own wording for the holder type and the two clients must not
                      // describe one reason differently. `isExpanded` makes the field take the
                      // width it is given and ellipsize instead, which is the only fix that keeps
                      // the wording. Found by this file's own first run as a RenderFlex exception,
                      // which is why a text finder alone is not enough for a dialog.
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'what_they_are_held_for'.tr,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: StockHolderType.merchantPlaceable
                          .map(
                            (String type) => DropdownMenuItem<String>(
                              value: type,
                              child: Text(
                                _holderTypeLabel(type),
                                style: TextStyle(fontSize: 13.sp),
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: submitting
                          ? null
                          : (String? value) {
                              if (value == null) return;
                              setState(() => holderType = value);
                            },
                    ),
                  ),
                  SizedBox(height: 12.h),
                  AppTextField(
                    controller: referenceController,
                    title: 'reference'.tr,
                    hint: 'stock_hold_reference_hint'.tr,
                    semanticLabel: 'reference'.tr,
                    maxLength: 64,
                    enabled: !submitting,
                  ),
                  Text(
                    'stock_hold_reference_is_identity'.tr,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: isDark
                          ? DarkThemeColor.cSecondaryText
                          : AppColor.cDarkGreyFont,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: submitting ? null : pickExpiry,
                        style: TextButton.styleFrom(
                          minimumSize: Size(44.w, 44.h),
                        ),
                        icon: Icon(Icons.event_outlined, size: 16.sp),
                        label: Text(
                          'keep_it_until'.tr,
                          style: TextStyle(fontSize: 12.sp),
                        ),
                      ),
                      if (expiry != null)
                        Flexible(
                          child: Text(
                            '${expiry!.year.toString().padLeft(4, '0')}-${expiry!.month.toString().padLeft(2, '0')}-${expiry!.day.toString().padLeft(2, '0')}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: isDark
                                  ? DarkThemeColor.cText
                                  : AppColor.cText,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  AppTextField(
                    controller: noteController,
                    title: 'note_optional'.tr,
                    semanticLabel: 'note_optional'.tr,
                    maxLength: 191,
                    enabled: !submitting,
                  ),
                  if (fieldError != null) ...<Widget>[
                    SizedBox(height: 6.h),
                    Text(
                      fieldError!,
                      style:
                          TextStyle(fontSize: 11.sp, color: AppColor.cRedText),
                    ),
                  ],
                  if (refusal != null) ...<Widget>[
                    SizedBox(height: 10.h),
                    // THE SERVER'S OWN SENTENCE, in the merchant's language, rendered where the
                    // fields are. One of ten, each naming the thing to change.
                    Text(
                      refusal!,
                      style:
                          TextStyle(fontSize: 12.sp, color: AppColor.cRedText),
                    ),
                  ],
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: submitting
                    ? null
                    : () => Navigator.of(dialogContext).pop(),
                style: TextButton.styleFrom(minimumSize: Size(44.w, 44.h)),
                child: Text('cancel'.tr),
              ),
              TextButton(
                onPressed: submitting ? null : submit,
                style: TextButton.styleFrom(minimumSize: Size(44.w, 44.h)),
                child: Text('reserve_units'.tr),
              ),
            ],
          );
        },
      );
    },
  );
}

/// The two choices' display names, each a `.tr` ON A STRING LITERAL.
///
/// NOT A KEY LOOKUP, DELIBERATELY. `every_tr_key_resolves_test` resolves a `.tr` only when its
/// receiver is a literal and PINS the number of calls it cannot resolve, because a key built at
/// run time is the one shape a source census can never verify. A `labelKey(type).tr` would read
/// more neatly and would move that pin while silently removing both strings from the census.
///
/// The English is the web form's own option text and the Arabic is the string
/// `resources/lang/ar.json` already holds for it, so the two clients name one reason identically.
String _holderTypeLabel(String holderType) {
  switch (holderType) {
    case StockHolderType.orderFulfilment:
      return 'held_for_order_fulfilment'.tr;
    case StockHolderType.merchantCommitment:
      return 'held_for_merchant_commitment'.tr;
    default:
      return 'held_for_other'.tr;
  }
}

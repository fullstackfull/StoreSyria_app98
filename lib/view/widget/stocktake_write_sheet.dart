import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/stocktake_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';

/// `INV-003` — COUNT THE SHELF, OR WRITE OFF WHAT IS GONE, FROM THE PHONE.
///
/// -------------------------------------------------------------------------------------------
/// ONE SHEET, TWO OPERATIONS, AND THEY ARE DIFFERENT STATEMENTS ABOUT THE WORLD
/// -------------------------------------------------------------------------------------------
///
/// [StocktakeWriteMode.count] says *"there are seven on this shelf"* — an ABSOLUTE figure, which is
/// only meaningful against the figure the merchant was looking at. [StocktakeWriteMode.adjust] says
/// *"two of these were damaged"* — a CHANGE, which stays true whatever the shelf held and whatever
/// sold while the merchant was typing. The server declares them as two doors for exactly that
/// reason, and the asymmetry shows up here as the one field a count has and an adjustment does not:
/// `shown`.
///
/// **`shown` IS THE FIGURE THE SERVER PUBLISHED, CARRIED BACK UNCHANGED, AND IT IS THE WHOLE
/// GUARANTEE.** The count is applied only while the column still holds it, so a count typed against
/// a figure a sale has moved is refused with `figure_moved` and handed the NEW figure — which this
/// sheet then shows, so the next count is typed against the truth. A sheet that recomputed `shown`,
/// or sent the counted value, would silently overwrite that sale. It is therefore read from
/// [StocktakeLine.recorded] and never from anything this file calculates.
///
/// -------------------------------------------------------------------------------------------
/// THE DIRECTION IS A CONTROL AND NOT A MINUS SIGN
/// -------------------------------------------------------------------------------------------
///
/// The server's `delta` is signed: a write-off is `-2`. The browser's form takes a signed number
/// because a keyboard has a minus key. A phone's numeric keypad does not reliably, and a merchant
/// who means *"two were damaged"* and types `2` would ADD two units to a shelf that just lost them —
/// a silent, plausible, wrong write. So this sheet asks for the direction explicitly and composes
/// the sign itself, and the quantity field is digits-only for the same reason the warehouse sheet's
/// is: offering a keyboard that can type a sign invites a refusal rather than preventing a mistake.
///
/// -------------------------------------------------------------------------------------------
/// `0` IS A REAL COUNT AND AN EMPTY FIELD IS NOT
/// -------------------------------------------------------------------------------------------
///
/// A count of `0` is an empty shelf — the single most likely count after a write-off — and the
/// server accepts it, parsing with `FILTER_VALIDATE_INT` rather than the coercion its read doors use
/// precisely so that it can. So the count field passes validation at `0`, and only a BLANK or
/// unparseable field is refused locally. An ADJUSTMENT of `0` is refused by the server with its own
/// sentence and is refused here too — but as *"say how many units"* rather than as a parse failure,
/// because `0` IS a number and saying otherwise is a lie about the merchant's input.
///
/// -------------------------------------------------------------------------------------------
/// THE REASONS COME FROM THE SERVER, AND ONLY THEIR LABELS ARE LOCAL
/// -------------------------------------------------------------------------------------------
///
/// [reasons] is the read door's `adjustment_reasons` — the set the write door will accept, narrowed
/// at the door and not in the service, because the service's vocabulary serves every writer of the
/// stock columns and a merchant must not be able to file a write-off as a catalogue edit. A picker
/// built from a local list would offer a reason the server refuses the day either side changes.
/// [reasonLabel] translates a token and falls back to the token itself, so a reason this app has not
/// been taught still appears rather than rendering as a blank row.
///
/// -------------------------------------------------------------------------------------------
/// [onSave] AND [failureReason] ARE INJECTED
/// -------------------------------------------------------------------------------------------
///
/// The sheet reaches for no controller: a widget that resolves its own dependency cannot be driven
/// without a container, and this one is driven in four locale/theme combinations. [failureReason] is
/// a GETTER and not a string because the value does not exist when the sheet is built — it is
/// written by the save this sheet has not yet made. Without a reader for it, every refusal (the
/// permission, a stale figure, a reason outside the set, too few units to remove, a dropped
/// connection) would print one generic sentence: the shape this project's own denial census exists
/// to catch.
enum StocktakeWriteMode { count, adjust }

Future<bool?> showStocktakeWriteSheet({
  required BuildContext context,
  required StocktakeWriteMode mode,
  required StocktakeProduct product,
  required List<String> reasons,
  required Future<bool> Function({
    required int variantId,
    required int quantity,
    required int shown,
    required String reason,
  })
  onSave,
  String Function()? failureReason,
  String Function()? lastOutcome,
}) {
  return showModalBottomSheet<bool?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DarkThemeColor.cCardBackground
        : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
    ),
    builder: (BuildContext sheetContext) => Padding(
      /* THE KEYBOARD INSET IS THE SHEET'S OWN, not the screen's: a bottom sheet holding a text field
         is otherwise covered by the keyboard it raises, and the merchant types into a field they
         cannot see. */
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: _StocktakeWriteEditor(
        mode: mode,
        product: product,
        reasons: reasons,
        onSave: onSave,
        failureReason: failureReason,
        lastOutcome: lastOutcome,
      ),
    ),
  );
}

/// THE LABEL FOR ONE ADJUSTMENT REASON, in the browser's own words.
///
/// The five sentences are `resources/views/stocktake/partials/line.blade.php`'s, so the phone and
/// the browser offer one merchant one vocabulary. **THE FALLBACK IS THE TOKEN ITSELF AND NOT
/// *"other"***: a server that adds a sixth reason would otherwise have every new reason render as
/// the SAME label as `adjustment_other`, which is two different things wearing one name in a picker
/// whose whole job is to tell them apart.
String stocktakeReasonLabel(String reason) {
  switch (reason) {
    case 'adjustment_damaged':
      return 'adjustment_damaged'.tr;
    case 'adjustment_lost':
      return 'adjustment_lost'.tr;
    case 'adjustment_found':
      return 'adjustment_found'.tr;
    case 'adjustment_returned':
      return 'adjustment_returned'.tr;
    case 'adjustment_other':
      return 'adjustment_other'.tr;
    default:
      return reason;
  }
}

class _StocktakeWriteEditor extends StatefulWidget {
  const _StocktakeWriteEditor({
    required this.mode,
    required this.product,
    required this.reasons,
    required this.onSave,
    this.failureReason,
    this.lastOutcome,
  });

  final StocktakeWriteMode mode;
  final StocktakeProduct product;
  final List<String> reasons;
  final Future<bool> Function({
    required int variantId,
    required int quantity,
    required int shown,
    required String reason,
  })
  onSave;
  final String Function()? failureReason;
  final String Function()? lastOutcome;

  @override
  State<_StocktakeWriteEditor> createState() => _StocktakeWriteEditorState();
}

class _StocktakeWriteEditorState extends State<_StocktakeWriteEditor> {
  final TextEditingController _quantity = TextEditingController();

  /// `0` is the product itself, which is every simple product.
  int _variantId = 0;

  String? _reason;

  /// Whether an adjustment ADDS units. The sign is composed from this, never
  /// typed — see the class note.
  bool _adding = false;

  bool _saving = false;
  String _error = '';

  bool get _isCount => widget.mode == StocktakeWriteMode.count;

  /// WHETHER THIS OPERATION CAN BE PERFORMED AT ALL.
  ///
  /// A count always can. An adjustment needs at least one reason the server will accept, and a
  /// server that sent none is saying it would refuse every adjustment — so the button is disabled
  /// and the sheet says why, rather than offering an empty picker that reads as a loading failure.
  bool get _impossible => !_isCount && widget.reasons.isEmpty;

  /// THE LINE BEING WRITTEN, which is the product's own or one variant's.
  ///
  /// Read from the server's answer and never recomputed, because its `recorded` is what travels
  /// back as `shown`.
  StocktakeLine get _line {
    if (_variantId <= 0) return widget.product.line;

    for (final StocktakeVariant variant in widget.product.variants) {
      if (variant.variantId == _variantId) return variant.line;
    }

    return widget.product.line;
  }

  @override
  void initState() {
    super.initState();

    /* A MATRIX PRODUCT OPENS ON ITS FIRST VARIANT AND NOT ON ITS PARENT, which is the one place this
       sheet differs from the warehouse one. A variant product sells from `product_variants.stock`,
       so the parent's own column is not the figure a shopper buys against — opening there would
       invite a merchant to count the shelf and write the number somewhere nothing sells from. */
    if (widget.product.variantProduct && widget.product.variants.isNotEmpty) {
      _variantId = widget.product.variants.first.variantId;
    }

    /* THE COUNT FIELD OPENS AT THE RECORDED FIGURE, so a merchant confirming a shelf that agrees
       types nothing, and one correcting it edits a number rather than recalling it. An ADJUSTMENT
       opens EMPTY: its field is a difference, and pre-filling it with the recorded figure would
       invite "remove 9" from a shelf of 9 that lost one. */
    _quantity.text = _isCount ? '${_line.recorded}' : '';

    if (widget.reasons.isNotEmpty) {
      _reason = widget.reasons.first;
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;
    final Color hint = isDark
        ? DarkThemeColor.cSecondaryText
        : AppColor.cDarkGreyFont;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 16.h),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              /* A MODAL SHEET REPLACES THE SCREEN WITHOUT REPLACING ITS APP BAR, so without a
                 heading landmark of its own there is nothing here to navigate to. */
              Semantics(
                header: true,
                child: Text(
                  _isCount ? 'record_a_count'.tr : 'adjust_the_figure'.tr,
                  style: pSemiBold16.copyWith(color: ink),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                widget.product.name,
                style: pRegular12.copyWith(color: hint),
              ),
              SizedBox(height: 16.h),

              if (_impossible) ...<Widget>[
                _stocktakeNotice(isDark: isDark, text: 'no_reason_to_adjust'.tr),
                SizedBox(height: 16.h),
              ] else ...<Widget>[
                if (widget.product.variantProduct &&
                    widget.product.variants.isNotEmpty) ...<Widget>[
                  _variantPicker(isDark),
                  SizedBox(height: 12.h),
                ],

                /* WHAT THE COUNT IS BEING TYPED AGAINST, SHOWN RATHER THAN ASSUMED. It is the value
                   that travels as `shown`, so a merchant who is refused with "the figure moved"
                   has seen the figure their count was compared with. */
                _recordedNow(isDark),
                SizedBox(height: 12.h),

                if (!_isCount) ...<Widget>[
                  _directionPicker(isDark),
                  SizedBox(height: 12.h),
                ],

                _quantityField(isDark),

                if (_isCount) ...<Widget>[
                  SizedBox(height: 6.h),
                  Text(
                    'zero_is_an_empty_shelf'.tr,
                    style: pRegular10.copyWith(color: hint),
                  ),
                ],

                if (!_isCount) ...<Widget>[
                  SizedBox(height: 12.h),
                  _reasonPicker(isDark),
                ],
              ],

              if (_error.isNotEmpty) ...<Widget>[
                SizedBox(height: 12.h),
                _stocktakeNotice(isDark: isDark, text: _error),
              ],

              SizedBox(height: 20.h),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        minimumSize: Size(44.w, kMinInteractiveDimension),
                      ),
                      child: Text(
                        'cancel'.tr,
                        style: pSemiBold14.copyWith(color: ink),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: (_saving || _impossible) ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        /* `kMinInteractiveDimension` AND NOT `44.h`: a `ScreenUtil` height resolves
                           to exactly 44.0 on one surface and under the guideline on another, which
                           this app's own suite has already caught once on a new control. */
                        minimumSize: Size(44.w, kMinInteractiveDimension),
                      ),
                      child: _saving
                          ? SizedBox(
                              height: 18.r,
                              width: 18.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isCount
                                  ? 'save_the_count'.tr
                                  : 'adjust_stock'.tr,
                              style: pSemiBold14.copyWith(color: Colors.white),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The recorded figure and what is free to sell out of it, which are two numbers and not one.
  Widget _recordedNow(bool isDark) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10.r),
        color: isDark ? DarkThemeColor.cBackGround : AppColor.cLight,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _figure(
              label: 'recorded_now'.tr,
              value: '${_line.recorded}',
              isDark: isDark,
            ),
          ),
          Expanded(
            child: _figure(
              label: 'free_to_reserve'.tr,
              value: '${_line.available}',
              isDark: isDark,
            ),
          ),
          if (_line.held > 0)
            Expanded(
              child: _figure(
                label: 'reserved_units'.tr,
                value: '${_line.held}',
                isDark: isDark,
              ),
            ),
        ],
      ),
    );
  }

  Widget _figure({
    required String label,
    required String value,
    required bool isDark,
  }) {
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

  Widget _variantPicker(bool isDark) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'which_variant'.tr,
          style: pRegular12.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        /* A DROPDOWN ANNOUNCES ITS VALUE AND NOT WHAT THE VALUE IS FOR -- the warehouse sheet and
           `stock_hold_place_dialog.dart` record the same measurement for the same widget, so the
           three forms name their pickers the same way rather than disagreeing about what an
           accessible name is. */
        Semantics(
          label: 'which_variant'.tr,
          child: DropdownButtonFormField<int>(
            initialValue: _variantId,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            style: pRegular14.copyWith(color: ink),
            items: <DropdownMenuItem<int>>[
              /* THE PRODUCT ITSELF IS AN OPTION AND NOT AN ABSENCE. A variant product still has its
                 own column, and the server treats an absent `variant_id` as naming it, so hiding the
                 choice would make one of the two figures uncorrectable from the phone. */
              DropdownMenuItem<int>(
                value: 0,
                child: Text('the_product_itself'.tr),
              ),
              ...widget.product.variants.map(
                (StocktakeVariant v) => DropdownMenuItem<int>(
                  value: v.variantId,
                  child: Text(v.label),
                ),
              ),
            ],
            onChanged: _saving
                ? null
                : (int? id) => setState(() {
                    _variantId = id ?? 0;
                    /* THE FIGURE FOLLOWS THE VARIANT. Leaving the old one would carry one variant's
                       `shown` into another's count, which the server would either refuse with
                       `figure_moved` or — if the two happened to agree — APPLY to the wrong row. */
                    if (_isCount) _quantity.text = '${_line.recorded}';
                  }),
          ),
        ),
      ],
    );
  }

  /// ADD OR REMOVE, as two radio-style buttons rather than a sign in the field.
  Widget _directionPicker(bool isDark) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'add_or_remove'.tr,
          style: pRegular12.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        /* `SegmentedButton` AND NOT TWO `GestureDetector`s: it is announced as a radio group with a
           selected state, which a pair of tappable boxes is not, and this is the control that
           decides whether two units arrive or leave. */
        SegmentedButton<bool>(
          segments: <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.remove, size: 16.r),
              label: Text('remove_units'.tr, style: pRegular12.copyWith(color: ink)),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: Icon(Icons.add, size: 16.r),
              label: Text('add_units'.tr, style: pRegular12.copyWith(color: ink)),
            ),
          ],
          selected: <bool>{_adding},
          showSelectedIcon: false,
          onSelectionChanged: _saving
              ? null
              : (Set<bool> picked) =>
                    setState(() => _adding = picked.first),
        ),
      ],
    );
  }

  Widget _reasonPicker(bool isDark) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'why_the_figure_is_changing'.tr,
          style: pRegular12.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        Semantics(
          label: 'why_the_figure_is_changing'.tr,
          child: DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: 'why_the_figure_is_changing'.tr,
              floatingLabelBehavior: FloatingLabelBehavior.never,
            ),
            style: pRegular14.copyWith(color: ink),
            /* BUILT FROM THE SERVER'S OWN SET, so the picker cannot offer a reason the write door
               refuses. Only the LABEL is local. */
            items: widget.reasons
                .map(
                  (String reason) => DropdownMenuItem<String>(
                    value: reason,
                    child: Text(stocktakeReasonLabel(reason)),
                  ),
                )
                .toList(),
            onChanged: _saving
                ? null
                : (String? reason) => setState(() => _reason = reason),
          ),
        ),
      ],
    );
  }

  Widget _quantityField(bool isDark) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;
    final String label = _isCount
        ? 'how_many_did_you_count'.tr
        : 'how_many_units'.tr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: pRegular12.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        TextField(
          controller: _quantity,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          /* DIGITS ONLY, which also keeps a minus sign out. On a COUNT a negative is refused by the
             server with its own sentence; on an ADJUSTMENT the sign comes from the direction control
             above, and a field that accepted one too would give a merchant two ways to say "remove"
             that could contradict each other. */
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          style: pRegular14.copyWith(color: ink),
          /* NO `textDirection` AND NO PHYSICAL ALIGNMENT: the field inherits the document direction,
             so the same widget reads right-to-left in Arabic without a second code path. */
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: label,
            floatingLabelBehavior: FloatingLabelBehavior.never,
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final int? quantity = int.tryParse(_quantity.text.trim());

    if (quantity == null) {
      setState(() => _error = 'enter_a_whole_number'.tr);
      return;
    }

    if (!_isCount && quantity <= 0) {
      /* AN ADJUSTMENT OF NONE IS NOT A PARSE FAILURE. The server refuses it with its own sentence;
         saying "that is not a whole number" about `0` would be false. */
      setState(() => _error = 'say_how_many_units_to_adjust'.tr);
      return;
    }

    if (!_isCount && (_reason == null || _reason!.isEmpty)) {
      /* NOT "that is not a whole number": the figure was fine and the REASON was missing. */
      setState(() => _error = 'choose_a_reason'.tr);
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    /* THE SIGN IS COMPOSED HERE AND THE FIELD NEVER CARRIES IT. `shown` is the server's own figure
       carried back unchanged, and it is sent on an adjustment too even though that door ignores it:
       one call signature for both writes, and a value the server does not read cannot be wrong. */
    final bool accepted = await widget.onSave(
      variantId: _variantId,
      quantity: _isCount ? quantity : (_adding ? quantity : -quantity),
      shown: _line.recorded,
      reason: _reason ?? '',
    );

    if (!mounted) return;

    if (accepted) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _saving = false;
      /* THE SERVER'S OWN SENTENCE WHERE THERE IS ONE. Several different refusals reach this line and
         a single generic message for all of them is the defect the class note describes. */
      _error =
          widget.failureReason?.call() ??
          (_isCount ? 'stocktake_count_failed'.tr : 'stocktake_adjust_failed'.tr);

      if (_error.isEmpty) {
        _error = _isCount
            ? 'stocktake_count_failed'.tr
            : 'stocktake_adjust_failed'.tr;
      }

      /* A STALE COUNT LEAVES THE SHEET OPEN ON THE NEW FIGURE. The controller has already repainted
         the page from the refusal's own line, and `_line` reads through to it, so re-seeding the
         field here is what turns "the figure moved" into an answerable message rather than a dead
         end the merchant has to close and reopen. */
      if (_isCount &&
          widget.lastOutcome?.call() == StocktakeWriteResult.figureMoved) {
        _quantity.text = '${_line.recorded}';
      }
    });
  }
}

/// A NOTICE THAT IS ANNOUNCED, NOT ONLY PAINTED.
///
/// Every sentence this sheet shows after a failed save arrives here — the three it composes itself
/// and the server's own, which is the whole point of `failureReason`. A `Text` that appears below a
/// field is silent to a screen reader, so a blind merchant would press Save, hear nothing, and have
/// no way to know the write was refused rather than accepted. It also carries the no-reason state,
/// where it is the only thing explaining why the button is disabled.
Widget _stocktakeNotice({required bool isDark, required String text}) {
  return Semantics(
    liveRegion: true,
    child: Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: AppColor.cRed.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline, size: 18.r, color: AppColor.cRed),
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
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/warehouse_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';

/// `INV-001` / `INV-003` — SET A FIGURE, OR MOVE UNITS, FROM THE PHONE.
///
/// -------------------------------------------------------------------------------------------
/// ONE SHEET, TWO OPERATIONS, AND THEY ARE NOT THE SAME THING WEARING A FLAG
/// -------------------------------------------------------------------------------------------
///
/// [WarehouseWriteMode.set] asks for ONE warehouse and a figure — the shape for a merchant
/// correcting a count on a screen that already shows it. [WarehouseWriteMode.move] asks for TWO
/// warehouses and a quantity — the shape for a lorry, where the merchant knows how many left and
/// should not have to work out what each side's new figure must be. The server declares them as two
/// doors for exactly that reason, and a move is one transaction there: expressing it as two SETs
/// would be two requests with nothing between them, so a failure after the first leaves the units in
/// neither place.
///
/// **THE DEFAULT WAREHOUSE IS OFFERED FOR A MOVE AND WITHHELD FOR A SET, AND THAT ASYMMETRY IS THE
/// SERVER'S.** Its figure is the DERIVED remainder (`total − Σ explicit`), so a stored row for it
/// would sit inside the sum that derives it — measured at *total 100, 30 allocated, breakdown summing
/// to 70* when the service was first written. A MOVE needs no row of its own, because the remainder
/// changes on its own as the explicit side does. So the SET picker omits it and says why
/// ([_defaultNotice]) rather than offering it and letting the merchant meet a refusal, while the MOVE
/// pickers offer every warehouse the store has.
///
/// -------------------------------------------------------------------------------------------
/// `0` IS A REAL FIGURE HERE AND AN EMPTY FIELD IS NOT
/// -------------------------------------------------------------------------------------------
///
/// A SET of `0` clears the allocation and the server answers success. So the field starts at the
/// figure the warehouse currently holds, `0` passes validation, and only a BLANK or unparseable
/// field is refused locally. The server parses with `FILTER_VALIDATE_INT` rather than the coercion
/// its read doors use for precisely this reason; a client that treated `0` as "nothing to send"
/// would leave a shelf claiming units it does not hold.
///
/// A MOVE of `0` is refused by the server with its own sentence, and is refused here too — but as
/// *"enter a whole number above zero"* rather than as a parse failure, because `0` IS a number and
/// saying otherwise is a lie about the merchant's input.
///
/// -------------------------------------------------------------------------------------------
/// [onSave] AND [failureReason] ARE INJECTED
/// -------------------------------------------------------------------------------------------
///
/// The sheet reaches for no controller. A widget that resolves its own dependency cannot be driven
/// without a container, and this one is driven in four locale/theme combinations. [failureReason] is
/// a GETTER and not a string because the value does not exist when the sheet is built — it is
/// written by the save this sheet has not yet made. Without a reader for it, every refusal (the
/// permission, a foreign warehouse, the derived default, a figure above the total, a depot that does
/// not hold that many, a dropped connection) would print one generic sentence: the shape this
/// project's own denial census exists to catch, and the shape the membership-tier sheet shipped with
/// before its guard refused it.
enum WarehouseWriteMode { set, move }

Future<bool?> showWarehouseWriteSheet({
  required BuildContext context,
  required WarehouseWriteMode mode,
  required WarehouseProductStock product,
  required List<Warehouse> warehouses,
  required int? defaultWarehouseId,
  required Future<bool> Function({
    required int warehouseId,
    required int toWarehouseId,
    required int quantity,
    required int variantId,
  })
  onSave,
  String Function()? failureReason,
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
      child: _WarehouseWriteEditor(
        mode: mode,
        product: product,
        warehouses: warehouses,
        defaultWarehouseId: defaultWarehouseId,
        onSave: onSave,
        failureReason: failureReason,
      ),
    ),
  );
}

class _WarehouseWriteEditor extends StatefulWidget {
  const _WarehouseWriteEditor({
    required this.mode,
    required this.product,
    required this.warehouses,
    required this.defaultWarehouseId,
    required this.onSave,
    this.failureReason,
  });

  final WarehouseWriteMode mode;
  final WarehouseProductStock product;
  final List<Warehouse> warehouses;
  final int? defaultWarehouseId;
  final Future<bool> Function({
    required int warehouseId,
    required int toWarehouseId,
    required int quantity,
    required int variantId,
  })
  onSave;
  final String Function()? failureReason;

  @override
  State<_WarehouseWriteEditor> createState() => _WarehouseWriteEditorState();
}

class _WarehouseWriteEditorState extends State<_WarehouseWriteEditor> {
  final TextEditingController _quantity = TextEditingController();

  int? _warehouseId;
  int? _toWarehouseId;

  /// `0` is the product itself, which is every simple product.
  int _variantId = 0;

  bool _saving = false;
  String _error = '';

  bool get _isMove => widget.mode == WarehouseWriteMode.move;

  /// WHETHER THIS OPERATION CAN BE PERFORMED AT ALL ON THIS STORE'S WAREHOUSES.
  ///
  /// A SET needs one warehouse that is not the derived default; a MOVE needs TWO, because the server
  /// refuses a move to the same warehouse with its own constant. **This was found by the sheet's own
  /// test rather than reasoned out:** with one warehouse the MOVE sheet left its "to" picker
  /// unselected and then answered *"enter a whole number"* for a figure that was a perfectly good
  /// number — a refusal about the wrong thing, which is the defect class this project's refusal
  /// assertions exist to catch. Saying so plainly, and disabling the button, is the honest answer.
  bool get _impossible =>
      _isMove ? _selectable.length < 2 : _selectable.isEmpty;

  /// THE WAREHOUSES THIS OPERATION MAY NAME.
  ///
  /// Inactive ones are kept: a merchant has to be able to empty a shelf they have taken out of use,
  /// and hiding it would strand whatever it still holds. Only the DERIVED default is withheld, and
  /// only from a SET.
  List<Warehouse> get _selectable => _isMove
      ? widget.warehouses
      : widget.warehouses
            .where((Warehouse w) => w.id != widget.defaultWarehouseId)
            .toList();

  @override
  void initState() {
    super.initState();

    final List<Warehouse> options = _selectable;

    if (options.isNotEmpty) {
      _warehouseId = options.first.id;
    }

    if (_isMove && options.length > 1) {
      _toWarehouseId = options[1].id;
    }

    _quantity.text = _isMove ? '' : '${_heldBy(_warehouseId)}';
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  /// What the chosen warehouse records for the dimension being edited, so a SET opens at the figure
  /// it is about to replace rather than at an empty field. Read from the breakdown the server sent;
  /// nothing is computed here.
  int _heldBy(int? warehouseId) {
    if (warehouseId == null) return 0;

    final List<WarehouseAllocation> rows = _variantId > 0
        ? widget.product.variants
              .where((WarehouseVariantStock v) => v.id == _variantId)
              .map((WarehouseVariantStock v) => v.breakdown)
              .expand((List<WarehouseAllocation> b) => b)
              .toList()
        : widget.product.breakdown;

    for (final WarehouseAllocation row in rows) {
      if (row.warehouseId == warehouseId) return row.quantity;
    }

    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;
    final List<Warehouse> options = _selectable;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 16.h),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              /* A MODAL SHEET REPLACES THE SCREEN WITHOUT REPLACING ITS APP BAR, so without a
                 heading landmark of its own there is nothing here to navigate to -- the same
                 reason both membership sheets carry one. */
              Semantics(
                header: true,
                child: Text(
                  _isMove
                      ? 'move_stock_between_warehouses'.tr
                      : 'set_stock_at_a_warehouse'.tr,
                  style: pSemiBold16.copyWith(color: ink),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                widget.product.name,
                style: pRegular12.copyWith(
                  color: isDark
                      ? DarkThemeColor.cSecondaryText
                      : AppColor.cDarkGreyFont,
                ),
              ),
              SizedBox(height: 16.h),

              if (_impossible) ...<Widget>[
                /* SAID PLAINLY RATHER THAN SHOWN AS AN EMPTY PICKER, which would read as a
                   loading failure. A SET has only the derived default to name; a MOVE has nowhere
                   to move to. */
                _writeNotice(
                  isDark: isDark,
                  text: _isMove
                      ? 'pick_two_different_warehouses'.tr
                      : 'no_warehouse_to_set'.tr,
                ),
                SizedBox(height: 16.h),
              ] else ...<Widget>[
                if (widget.product.variantProduct &&
                    widget.product.variants.isNotEmpty) ...<Widget>[
                  _variantPicker(isDark),
                  SizedBox(height: 12.h),
                ],
                _warehousePicker(
                  label: _isMove ? 'move_from'.tr : 'which_warehouse'.tr,
                  value: _warehouseId,
                  options: options,
                  isDark: isDark,
                  onChanged: (int? id) => setState(() {
                    _warehouseId = id;
                    if (!_isMove) _quantity.text = '${_heldBy(id)}';
                  }),
                ),
                if (_isMove) ...<Widget>[
                  SizedBox(height: 12.h),
                  _warehousePicker(
                    label: 'move_to'.tr,
                    value: _toWarehouseId,
                    options: options,
                    isDark: isDark,
                    onChanged: (int? id) => setState(() => _toWarehouseId = id),
                  ),
                ],
                SizedBox(height: 12.h),
                _quantityField(isDark),
                if (!_isMove) ...<Widget>[
                  SizedBox(height: 6.h),
                  Text(
                    'zero_clears_this_shelf'.tr,
                    style: pRegular10.copyWith(
                      color: isDark
                          ? DarkThemeColor.cSecondaryText
                          : AppColor.cDarkGreyFont,
                    ),
                  ),
                ],
                if (!_isMove && widget.defaultWarehouseId != null) ...<Widget>[
                  SizedBox(height: 10.h),
                  Text(
                    'default_holds_the_remainder'.tr,
                    style: pRegular10.copyWith(
                      color: isDark
                          ? DarkThemeColor.cSecondaryText
                          : AppColor.cDarkGreyFont,
                    ),
                  ),
                ],
              ],

              if (_error.isNotEmpty) ...<Widget>[
                SizedBox(height: 12.h),
                _writeNotice(isDark: isDark, text: _error),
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
                              _isMove ? 'move_stock'.tr : 'set_stock_here'.tr,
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
        /* A DROPDOWN ANNOUNCES ITS VALUE AND NOT WHAT THE VALUE IS FOR -- `stock_hold_place_dialog.dart`
           records the same measurement for the same widget, so the two forms name their pickers the same
           way rather than disagreeing about what an accessible name is. The visible `Text` above is the
           sighted label; this is the one read out alongside the value. */
        Semantics(
          label: 'which_variant'.tr,
          child: DropdownButtonFormField<int>(
            initialValue: _variantId,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            style: pRegular14.copyWith(color: ink),
            items: <DropdownMenuItem<int>>[
              /* THE PRODUCT ITSELF IS AN OPTION AND NOT AN ABSENCE. A variant product still has its
                 own dimension, and the server treats an absent `variant_id` as naming it, so hiding
                 the choice would make one of the two dimensions unreachable from the phone. */
              DropdownMenuItem<int>(
                value: 0,
                child: Text('the_product_itself'.tr),
              ),
              ...widget.product.variants.map(
                (WarehouseVariantStock v) =>
                    DropdownMenuItem<int>(value: v.id, child: Text(v.label)),
              ),
            ],
            onChanged: _saving
                ? null
                : (int? id) => setState(() {
                    _variantId = id ?? 0;
                    if (!_isMove) {
                      _quantity.text = '${_heldBy(_warehouseId)}';
                    }
                  }),
          ),
        ),
      ],
    );
  }

  Widget _warehousePicker({
    required String label,
    required int? value,
    required List<Warehouse> options,
    required bool isDark,
    required void Function(int?) onChanged,
  }) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        /* A VISIBLE LABEL, NOT A PLACEHOLDER DOING A LABEL'S WORK — and on a MOVE the two pickers
           are otherwise indistinguishable from one another. */
        Text(
          label,
          style: pRegular12.copyWith(
            color: isDark
                ? DarkThemeColor.cSecondaryText
                : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        /* AND ON A MOVE THERE ARE TWO OF THESE. `labelText` is the accessible name a `TextField`
           announces, but a `DropdownButtonFormField` reads its SELECTED ITEM -- so without this the
           source and the destination announce as two identical warehouse names with nothing saying
           which is which, and this is the one place on the sheet where a wrong read loses stock. */
        Semantics(
          label: label,
          child: DropdownButtonFormField<int>(
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: label,
              floatingLabelBehavior: FloatingLabelBehavior.never,
            ),
            style: pRegular14.copyWith(color: ink),
            items: options
                .map(
                  (Warehouse w) => DropdownMenuItem<int>(
                    value: w.id,
                    child: Text(
                      w.isDefault
                          ? '${w.name} · ${'default_warehouse'.tr}'
                          : w.name,
                    ),
                  ),
                )
                .toList(),
            onChanged: _saving ? null : onChanged,
          ),
        ),
      ],
    );
  }

  Widget _quantityField(bool isDark) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'how_many_units'.tr,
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
          /* DIGITS ONLY, which also keeps a minus sign out: a negative figure is refused by the
             server with its own sentence, and offering a keyboard that can type one invites a
             refusal rather than preventing a mistake. */
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          style: pRegular14.copyWith(color: ink),
          /* NO `textDirection` AND NO PHYSICAL ALIGNMENT: the field inherits the document direction,
             so the same widget reads right-to-left in Arabic without a second code path. */
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: 'how_many_units'.tr,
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

    if (_isMove && quantity <= 0) {
      /* A MOVE OF NONE IS NOT A PARSE FAILURE. The server refuses it with REFUSED_NEGATIVE and its
         own sentence; saying "that is not a whole number" about `0` would be false. */
      setState(() => _error = 'warehouse_transfer_failed'.tr);
      return;
    }

    if (_warehouseId == null || (_isMove && _toWarehouseId == null)) {
      /* NOT "that is not a whole number": the figure was fine and the PLACES were not. */
      setState(
        () => _error = _isMove
            ? 'pick_two_different_warehouses'.tr
            : 'no_warehouse_to_set'.tr,
      );
      return;
    }

    if (_isMove && _warehouseId == _toWarehouseId) {
      /* MIRRORED FROM THE SERVER, NEVER INSTEAD OF IT. `REFUSED_SAME_WAREHOUSE` is the authority;
         this only saves the merchant a round trip, and the save below still renders whatever the
         server answers. */
      setState(() => _error = 'pick_two_different_warehouses'.tr);
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    final bool accepted = await widget.onSave(
      warehouseId: _warehouseId!,
      toWarehouseId: _toWarehouseId ?? _warehouseId!,
      quantity: quantity,
      variantId: _variantId,
    );

    if (!mounted) return;

    if (accepted) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _saving = false;
      /* THE SERVER'S OWN SENTENCE WHERE THERE IS ONE. Six different refusals reach this line and a
         single generic message for all of them is the defect the class note describes. */
      _error =
          widget.failureReason?.call() ??
          (_isMove
              ? 'warehouse_transfer_failed'.tr
              : 'warehouse_allocate_failed'.tr);

      if (_error.isEmpty) {
        _error = _isMove
            ? 'warehouse_transfer_failed'.tr
            : 'warehouse_allocate_failed'.tr;
      }
    });
  }
}

/// THE REFUSAL IS ANNOUNCED, NOT ONLY PAINTED.
///
/// Every sentence this sheet shows after a failed save arrives here -- the four it composes
/// itself and the server's own, which is the whole point of `failureReason`. A `Text` that
/// appears below a field is silent to a screen reader, so a blind merchant would press Save,
/// hear nothing, and have no way to know the write was refused rather than accepted. The notice
/// is also used for the one-warehouse MOVE state, where it is the only thing explaining why the
/// button is disabled.
Widget _writeNotice({required bool isDark, required String text}) {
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

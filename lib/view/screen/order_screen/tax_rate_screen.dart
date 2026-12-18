import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/tax_rate_controller.dart';
import '../../../core/model/tax_rate_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `TAX-RATES` — THE STORE'S TAX CLASSES AND THEIR RATES: what each class charges and where it applies.
/// =================================================================================================
///
/// Reached from the settings hub's "Manage Tax" tile. It reads `api/admin/tax-rates` — the admin-app
/// twin of the web `taxes.index` + `taxes.show` screens, rendered in one list, onto the SAME
/// store-scoped tax tables, so the two surfaces cannot disagree.
///
/// THE RATE WRITES LIVE HERE (create / edit / delete a tax method); the tax CLASSES themselves are
/// still managed on the web panel. A write posts to `DashboardController::AddTaxMethod` /
/// `UpdateTaxMethod` / `DeleteTaxMethod`, which re-check ownership, the F263 `tax_id`-through-store
/// rule and the AUD-4 jurisdiction rule server-side; this screen invents none of that and re-reads
/// the list after every write so it shows the server's state, not an optimistic guess.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - A RATE IS A PERCENTAGE, NOT MONEY. No price, order total or currency is shown or sent, because
///     none travels.
///   - A NULL JURISDICTION IS "EVERYWHERE", shown as a word, not a blank. The form carries a rate's
///     region ids UNSEEN so an edit cannot silently reset a regional rate to "everywhere"; there is
///     no region PICKER yet, so a region is still SET on the web.
///   - EVERYTHING FAILS CLOSED, and a refusal is surfaced verbatim, never swallowed.
///
/// A collection: loading, a readable-but-empty state (no tax class configured), and an
/// error-with-retry on an unreadable/refused read. RTL/LTR is the app's `Directionality`; light/dark
/// read from `Theme.of(context).brightness`.
class TaxRateScreen extends StatefulWidget {
  const TaxRateScreen({super.key});

  @override
  State<TaxRateScreen> createState() => _TaxRateScreenState();
}

class _TaxRateScreenState extends State<TaxRateScreen> {
  late final TaxRateController _controller = TaxRateController();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  void _reload() => _controller.load();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffold = isDark ? const Color(0xFF0F1A2E) : const Color(0xFFF5F7FA);
    final Color primaryText = isDark ? Colors.white : const Color(0xFF0F1A2E);
    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Scaffold(
      backgroundColor: scaffold,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF18263F) : Colors.white,
        foregroundColor: primaryText,
        elevation: 0,
        title: Semantics(
          header: true,
          child: Text('tax_rates_title'.tr, key: const Key('tax-rates-title')),
        ),
      ),
      body: Obx(() {
        final TaxRatesView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('tax-rates-loading'),
            child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(accent)),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          return ErrorState(
            key: const Key('tax-rates-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, TaxRatesView view, bool isDark, Color primaryText, Color accent) {
    if (view.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          key: const Key('tax-rates-list'),
          children: <Widget>[
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.7,
              child: EmptyState(
                key: const Key('tax-rates-empty'),
                message: 'tax_rates_empty'.tr,
                icon: Icons.percent_outlined,
              ),
            ),
          ],
        ),
      );
    }

    final List<Widget> children = <Widget>[
      _note(primaryText),
      if (!view.taxEnabled) ...<Widget>[
        const SizedBox(height: 8),
        _taxOffNotice(isDark, primaryText),
      ],
      const SizedBox(height: 10),
    ];

    for (final TaxClassView taxClass in view.classes) {
      children.add(_classCard(taxClass, isDark, primaryText, accent));
    }

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('tax-rates-list'),
        padding: const EdgeInsets.all(16),
        children: children,
      ),
    );
  }

  Widget _note(Color primaryText) {
    return Text(
      'tax_rates_manage_note'.tr,
      style: TextStyle(
        color: primaryText.withValues(alpha: 0.6),
        fontSize: 11,
        fontStyle: FontStyle.italic,
      ),
    );
  }

  Widget _taxOffNotice(bool isDark, Color primaryText) {
    const Color tone = Color(0xFFE0A800);
    return Container(
      key: const Key('tax-rates-off-notice'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.info_outline, size: 16, color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'tax_rates_disabled_notice'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.8), fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _classCard(TaxClassView taxClass, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: Key('tax-class-${taxClass.id}'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    taxClass.name,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  'tax_rates_method_count'.trParams({'count': '${taxClass.methodCount}'}),
                  style: TextStyle(color: subtle, fontSize: 12),
                ),
                const SizedBox(width: 4),
                IconButton(
                  key: Key('tax-class-add-${taxClass.id}'),
                  tooltip: 'tax_rates_add_rate'.tr,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: Icon(Icons.add_circle_outline, size: 22, color: accent),
                  onPressed: () => _openForm(taxClass: taxClass),
                ),
              ],
            ),
            if (taxClass.methods.isEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text('tax_rates_no_methods'.tr, style: TextStyle(color: subtle, fontSize: 12)),
            ] else
              ...taxClass.methods.map((m) => _methodRow(m, isDark, primaryText, accent, subtle)),
          ],
        ),
      ),
    );
  }

  Widget _methodRow(TaxMethodView method, bool isDark, Color primaryText, Color accent, Color subtle) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  method.name,
                  style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                'tax_rates_percent'.trParams({'rate': method.taxRate}),
                style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              IconButton(
                key: Key('tax-method-edit-${method.id}'),
                tooltip: 'tax_rates_edit_rate'.tr,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(Icons.edit_outlined, size: 19, color: subtle),
                onPressed: () => _openForm(method: method),
              ),
              IconButton(
                key: Key('tax-method-delete-${method.id}'),
                tooltip: 'tax_rates_delete_rate'.tr,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: const Icon(Icons.delete_outline, size: 19, color: Color(0xFFD64550)),
                onPressed: () => _confirmDelete(method),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _badge('tax_rates_jurisdiction'.trParams({'where': _jurisdiction(method)}), subtle),
              _badge('tax_rates_priority'.trParams({'priority': '${method.priority}'}), subtle),
              if (method.shippingTaxed) _badge('tax_rates_shipping_taxed'.tr, accent),
            ],
          ),
        ],
      ),
    );
  }

  /// The jurisdiction as a readable string, most specific first; "everywhere" when the method names
  /// none (the server sends null for each, the web screen's `*`).
  String _jurisdiction(TaxMethodView method) {
    final parts = <String>[
      if (method.city != null) method.city!,
      if (method.state != null) method.state!,
      if (method.country != null) method.country!,
    ];
    return parts.isEmpty ? 'tax_rates_everywhere'.tr : parts.join(', ');
  }

  Widget _badge(String label, Color tone) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label, style: TextStyle(color: tone, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  /// Open the rate form. Pass [taxClass] to CREATE a rate under it, or [method] to EDIT one. The
  /// sheet collects name, rate, priority and the shipping toggle; on EDIT it also carries the
  /// method's jurisdiction ids UNSEEN so the write cannot reset a regional rate to "everywhere".
  Future<void> _openForm({TaxClassView? taxClass, TaxMethodView? method}) async {
    final bool isEdit = method != null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _TaxMethodForm(
        controller: _controller,
        isEdit: isEdit,
        method: method,
        jurisdictionLabel: isEdit ? _jurisdiction(method) : null,
        onSubmit: ({
          required String name,
          required String rate,
          required int priority,
          required bool shippingTaxed,
        }) {
          if (isEdit) {
            return _controller.updateMethod(
              taxMethodId: method.id,
              name: name,
              taxRate: rate,
              priority: priority,
              shippingTaxed: shippingTaxed,
              countryId: method.countryId,
              stateId: method.stateId,
              cityId: method.cityId,
            );
          }
          return _controller.createMethod(
            taxClassId: taxClass!.id,
            name: name,
            taxRate: rate,
            priority: priority,
            shippingTaxed: shippingTaxed,
          );
        },
      ),
    );
  }

  /// Confirm-then-delete. The destructive action is never one tap: the dialog names the rate, and
  /// only its own Delete button fires the write.
  Future<void> _confirmDelete(TaxMethodView method) async {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('tax-method-delete-dialog'),
        backgroundColor: isDark ? const Color(0xFF18263F) : Colors.white,
        title: Text('tax_rates_delete_confirm_title'.tr),
        content: Text('tax_rates_delete_confirm_body'.trParams({'name': method.name})),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('tax_rates_form_cancel'.tr),
          ),
          TextButton(
            key: const Key('tax-method-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'tax_rates_delete_confirm_delete'.tr,
              style: const TextStyle(color: Color(0xFFD64550), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.deleteMethod(taxMethodId: method.id);
    }
  }
}

/// Signature of the form's submit, so the create and edit paths differ only in which controller
/// method they call (chosen in [_TaxRateScreenState._openForm]).
typedef _TaxMethodSubmit = Future<bool> Function({
  required String name,
  required String rate,
  required int priority,
  required bool shippingTaxed,
});

/// THE RATE FORM — a bottom sheet for creating or editing one tax method.
///
/// Its own [StatefulWidget] so the text controllers live and die with the sheet, and so the submit
/// button can show a spinner from [TaxRateController.isSaving] without rebuilding the whole screen.
/// Validation is local and mirrors the server's: a non-empty name, a rate in 0..100, a priority of 0
/// or more. The server re-validates; this only spares a round trip on the obvious cases.
class _TaxMethodForm extends StatefulWidget {
  const _TaxMethodForm({
    required this.controller,
    required this.isEdit,
    required this.method,
    required this.jurisdictionLabel,
    required this.onSubmit,
  });

  final TaxRateController controller;
  final bool isEdit;
  final TaxMethodView? method;
  final String? jurisdictionLabel;
  final _TaxMethodSubmit onSubmit;

  @override
  State<_TaxMethodForm> createState() => _TaxMethodFormState();
}

class _TaxMethodFormState extends State<_TaxMethodForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.method?.name ?? '');
  late final TextEditingController _rate =
      TextEditingController(text: widget.method?.taxRate ?? '');
  late final TextEditingController _priority =
      TextEditingController(text: widget.isEdit ? '${widget.method?.priority ?? 0}' : '1');
  late bool _shippingTaxed = widget.method?.shippingTaxed ?? false;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _priority.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final bool ok = await widget.onSubmit(
      name: _name.text.trim(),
      rate: _rate.text.trim(),
      priority: int.tryParse(_priority.text.trim()) ?? 0,
      shippingTaxed: _shippingTaxed,
    );

    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color surface = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color primaryText = isDark ? Colors.white : const Color(0xFF0F1A2E);
    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final Color subtle = primaryText.withValues(alpha: 0.6);

    // Lift the sheet above the keyboard.
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const Key('tax-method-form'),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: subtle.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                widget.isEdit ? 'tax_rates_form_edit_title'.tr : 'tax_rates_form_new_title'.tr,
                style: TextStyle(color: primaryText, fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              _field(
                key: const Key('tax-method-field-name'),
                controller: _name,
                label: 'tax_rates_field_name'.tr,
                primaryText: primaryText,
                subtle: subtle,
                accent: accent,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'tax_rates_validation_name'.tr : null,
              ),
              const SizedBox(height: 12),
              _field(
                key: const Key('tax-method-field-rate'),
                controller: _rate,
                label: 'tax_rates_field_rate'.tr,
                primaryText: primaryText,
                subtle: subtle,
                accent: accent,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n < 0 || n > 100) {
                    return 'tax_rates_validation_rate'.tr;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _field(
                key: const Key('tax-method-field-priority'),
                controller: _priority,
                label: 'tax_rates_field_priority'.tr,
                primaryText: primaryText,
                subtle: subtle,
                accent: accent,
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 0) {
                    return 'tax_rates_validation_priority'.tr;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                key: const Key('tax-method-field-shipping'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: accent,
                title: Text(
                  'tax_rates_field_shipping'.tr,
                  style: TextStyle(color: primaryText, fontSize: 14),
                ),
                value: _shippingTaxed,
                onChanged: (v) => setState(() => _shippingTaxed = v),
              ),
              if (widget.isEdit &&
                  widget.jurisdictionLabel != null &&
                  widget.jurisdictionLabel != 'tax_rates_everywhere'.tr) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  'tax_rates_region_locked_note'.trParams({'where': widget.jurisdictionLabel!}),
                  key: const Key('tax-method-region-note'),
                  style: TextStyle(color: subtle, fontSize: 11, fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('tax_rates_form_cancel'.tr, style: TextStyle(color: subtle)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(() {
                      final bool saving = widget.controller.isSaving.value;
                      return ElevatedButton(
                        key: const Key('tax-method-form-save'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: saving ? null : _submit,
                        child: saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text('tax_rates_form_save'.tr),
                      );
                    }),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    required Color primaryText,
    required Color subtle,
    required Color accent,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(color: primaryText, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: subtle),
        isDense: true,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: subtle.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent),
        ),
      ),
    );
  }
}

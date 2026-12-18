import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/repository/geo_repository.dart';
import '../../../core/controller/order_controller/tax_rate_controller.dart';
import '../../../core/model/geo_region_model.dart';
import '../../../core/model/tax_rate_model.dart';
import '../../../network/result.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/common_drop_down_widget.dart';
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
///   - A NULL JURISDICTION IS "EVERYWHERE", shown as a word, not a blank. The form offers a
///     country → state → city picker (seeded from the rate's own region on an edit), so a merchant
///     both KEEPS a regional rate's scope across an edit and SETS one when creating. The cascade
///     enforces the AUD-4 shape on the client (a state needs its country, a city its state) and the
///     server re-checks it; the region options are read from `/countries`, `/getStatesByCountry`
///     and `/getCitiesByState` — the same tables the web form picks from.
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
  /// sheet collects name, rate, priority, the shipping toggle and the jurisdiction the merchant
  /// picks; the chosen region ids are handed back through [onSubmit] so create and edit differ only
  /// in which controller write they call.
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
        onSubmit: ({
          required String name,
          required String rate,
          required int priority,
          required bool shippingTaxed,
          int? countryId,
          int? stateId,
          int? cityId,
        }) {
          if (isEdit) {
            return _controller.updateMethod(
              taxMethodId: method.id,
              name: name,
              taxRate: rate,
              priority: priority,
              shippingTaxed: shippingTaxed,
              countryId: countryId,
              stateId: stateId,
              cityId: cityId,
            );
          }
          return _controller.createMethod(
            taxClassId: taxClass!.id,
            name: name,
            taxRate: rate,
            priority: priority,
            shippingTaxed: shippingTaxed,
            countryId: countryId,
            stateId: stateId,
            cityId: cityId,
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
/// method they call (chosen in [_TaxRateScreenState._openForm]). The region ids are nullable:
/// null means "applies everywhere", which is exactly what the server reads for an absent id.
typedef _TaxMethodSubmit = Future<bool> Function({
  required String name,
  required String rate,
  required int priority,
  required bool shippingTaxed,
  int? countryId,
  int? stateId,
  int? cityId,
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
    required this.onSubmit,
  });

  final TaxRateController controller;
  final bool isEdit;
  final TaxMethodView? method;
  final _TaxMethodSubmit onSubmit;

  @override
  State<_TaxMethodForm> createState() => _TaxMethodFormState();
}

class _TaxMethodFormState extends State<_TaxMethodForm> {
  /// The sentinel id for the "no selection" option in each dropdown. The geo tables never use 0 as
  /// a primary key, so it cannot collide with a real country/state/city; it maps back to a null id
  /// on submit, which the server reads as "applies everywhere".
  static const int _anyId = 0;

  final _formKey = GlobalKey<FormState>();
  final GeoRepository _geo = GeoRepository();

  late final TextEditingController _name =
      TextEditingController(text: widget.method?.name ?? '');
  late final TextEditingController _rate =
      TextEditingController(text: widget.method?.taxRate ?? '');
  late final TextEditingController _priority =
      TextEditingController(text: widget.isEdit ? '${widget.method?.priority ?? 0}' : '1');
  late bool _shippingTaxed = widget.method?.shippingTaxed ?? false;

  /// The chosen jurisdiction, seeded from the edited rate. Null at each level is "everywhere" / the
  /// whole parent, and a deeper level is only reachable once its parent is set — the AUD-4 shape.
  late int? _countryId = widget.method?.countryId;
  late int? _stateId = widget.method?.stateId;
  late int? _cityId = widget.method?.cityId;

  /// The option lists. On an edit they are seeded from the rate's own display names so the picker
  /// reads correctly before the network answers; the loads then replace them with the full sets
  /// (which contain the same ids, so the int-keyed selection survives by value equality).
  late List<GeoRegion> _countries = <GeoRegion>[
    if (widget.method?.countryId != null)
      GeoRegion(id: widget.method!.countryId!, name: widget.method!.country ?? ''),
  ];
  late List<GeoRegion> _states = <GeoRegion>[
    if (widget.method?.stateId != null)
      GeoRegion(
        id: widget.method!.stateId!,
        name: widget.method!.state ?? '',
        countryId: widget.method!.countryId,
      ),
  ];
  late List<GeoRegion> _cities = <GeoRegion>[
    if (widget.method?.cityId != null)
      GeoRegion(
        id: widget.method!.cityId!,
        name: widget.method!.city ?? '',
        countryId: widget.method!.countryId,
        stateId: widget.method!.stateId,
      ),
  ];

  bool _loadingCountries = false;
  bool _loadingStates = false;
  bool _loadingCities = false;
  bool _geoFailed = false;

  @override
  void initState() {
    super.initState();
    _loadCountries();
    // Seed the lower levels so an edited regional rate shows its state and city, not a bare id.
    if (_countryId != null) {
      _loadStates(_countryId!);
      _loadCities(_countryId!);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _priority.dispose();
    super.dispose();
  }

  /// Read one geo door through the whole-app refusal discipline (`apiRefused` before `['data']`),
  /// hand the parsed regions to [onLoaded], and flip the matching loading flag. A refusal or a
  /// transport failure sets [_geoFailed] rather than throwing: the picker degrades to "everywhere"
  /// and the merchant can still save a rate.
  Future<void> _read(
    Future<Result<Map<String, dynamic>>> call,
    void Function(List<GeoRegion> regions) onLoaded,
    void Function() done,
  ) async {
    final result = await call;
    if (!mounted) {
      return;
    }
    result.fold(
      onSuccess: (data) {
        if (apiRefused(data)) {
          setState(() {
            _geoFailed = true;
            done();
          });
          return;
        }
        setState(() {
          onLoaded(GeoRegion.listFrom(apiValueAt(data, <String>['data'])));
          done();
        });
      },
      onFailure: (reason, message, validationErrors) {
        if (!mounted) {
          return;
        }
        setState(() {
          _geoFailed = true;
          done();
        });
      },
    );
  }

  Future<void> _loadCountries() async {
    setState(() => _loadingCountries = true);
    await _read(
      _geo.countries(),
      (regions) => _countries = regions,
      () => _loadingCountries = false,
    );
  }

  Future<void> _loadStates(int countryId) async {
    setState(() => _loadingStates = true);
    await _read(
      _geo.statesOf(countryId),
      (regions) => _states = regions,
      () => _loadingStates = false,
    );
  }

  Future<void> _loadCities(int countryId) async {
    setState(() => _loadingCities = true);
    await _read(
      _geo.citiesOf(countryId),
      // The door returns every city of the COUNTRY; the city dropdown filters to the chosen state.
      (regions) => _cities = regions,
      () => _loadingCities = false,
    );
  }

  void _onCountryChanged(int? id) {
    setState(() {
      _countryId = (id == null || id == _anyId) ? null : id;
      // A new country invalidates any state and city below it.
      _stateId = null;
      _cityId = null;
      _states = <GeoRegion>[];
      _cities = <GeoRegion>[];
    });
    if (_countryId != null) {
      _loadStates(_countryId!);
      _loadCities(_countryId!);
    }
  }

  void _onStateChanged(int? id) {
    setState(() {
      _stateId = (id == null || id == _anyId) ? null : id;
      _cityId = null; // a new state invalidates the city
    });
  }

  void _onCityChanged(int? id) {
    setState(() => _cityId = (id == null || id == _anyId) ? null : id);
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
      countryId: _countryId,
      // A state/city is only sent when its parent is set, so a stale deeper id can never travel.
      stateId: _countryId == null ? null : _stateId,
      cityId: _stateId == null ? null : _cityId,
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
      // A Material (not a plain DecoratedBox) carries the sheet's surface colour, so the
      // SwitchListTile below has the Material ancestor it paints its background and ink on — a bare
      // coloured Container between the two trips a framework assertion.
      child: Material(
        key: const Key('tax-method-form'),
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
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
              const SizedBox(height: 14),
              _regionSection(primaryText, subtle, accent),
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
      ),
    );
  }

  /// THE JURISDICTION PICKER — country → state → city, each level reachable only once its parent is
  /// chosen (the AUD-4 shape the server re-checks). "Everywhere" (country) and "Anywhere"
  /// (state / city) are the null option at each level. It reuses the app's shared, a11y-blessed
  /// dropdown so the label association, RTL chevron and hint contrast match every other form, and
  /// degrades to "everywhere" if the geo read fails rather than blocking the save.
  Widget _regionSection(Color primaryText, Color subtle, Color accent) {
    final List<int> countryIds = _optionIds(_countries, current: _countryId);
    final List<GeoRegion> statesForCountry = _states;
    final List<int> stateIds = _optionIds(statesForCountry, current: _stateId);
    final List<GeoRegion> citiesForState =
        _cities.where((c) => _stateId != null && c.stateId == _stateId).toList();
    final List<int> cityIds = _optionIds(citiesForState, current: _cityId);

    return Column(
      key: const Key('tax-method-region-picker'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'tax_rates_region_section'.tr,
              style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w700),
            ),
            if (_loadingCountries || _loadingStates || _loadingCities) ...<Widget>[
              const SizedBox(width: 8),
              Semantics(
                label: 'tax_rates_region_loading'.tr,
                child: SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          _geoFailed ? 'tax_rates_region_failed'.tr : 'tax_rates_region_hint'.tr,
          style: TextStyle(color: subtle, fontSize: 11),
        ),
        const SizedBox(height: 10),
        // Country is always present; its own key is stable because only the merchant changes it.
        commonDropdownButtonWidget<int>(
          value: _countryId ?? _anyId,
          labelText: 'tax_rates_region_country'.tr,
          list: countryIds,
          itemLabel: (id) => id == _anyId ? 'tax_rates_everywhere'.tr : _nameFor(_countries, id),
          onChanged: _onCountryChanged,
        ),
        if (_countryId != null) ...<Widget>[
          const SizedBox(height: 12),
          // Keyed by the country, so changing country rebuilds this fresh at "Anywhere" rather than
          // keeping a stale state value the FormField would otherwise hold past an initialValue change.
          KeyedSubtree(
            key: ValueKey<String>('tax-state-$_countryId'),
            child: commonDropdownButtonWidget<int>(
              value: _stateId ?? _anyId,
              labelText: 'tax_rates_region_state'.tr,
              list: stateIds,
              itemLabel: (id) =>
                  id == _anyId ? 'tax_rates_region_any'.tr : _nameFor(statesForCountry, id),
              onChanged: _onStateChanged,
            ),
          ),
        ],
        if (_stateId != null) ...<Widget>[
          const SizedBox(height: 12),
          KeyedSubtree(
            key: ValueKey<String>('tax-city-$_countryId-$_stateId'),
            child: commonDropdownButtonWidget<int>(
              value: _cityId ?? _anyId,
              labelText: 'tax_rates_region_city'.tr,
              list: cityIds,
              itemLabel: (id) =>
                  id == _anyId ? 'tax_rates_region_any'.tr : _nameFor(citiesForState, id),
              onChanged: _onCityChanged,
            ),
          ),
        ],
      ],
    );
  }

  /// The dropdown's option ids: the "any" sentinel first, then each region's id, plus the currently
  /// selected id if a seed value is not yet in the loaded list — so the dropdown never holds a value
  /// absent from its items, which Flutter asserts against.
  List<int> _optionIds(List<GeoRegion> regions, {required int? current}) {
    final ids = <int>[_anyId, ...regions.map((r) => r.id)];
    if (current != null && current != _anyId && !ids.contains(current)) {
      ids.add(current);
    }
    return ids;
  }

  /// A region's display name by id, falling back to the id only while a seeded value's full row is
  /// still loading (brief, and never on an edit, where the name is seeded from the rate itself).
  String _nameFor(List<GeoRegion> regions, int id) {
    for (final r in regions) {
      if (r.id == id) {
        return r.name.isEmpty ? '#$id' : r.name;
      }
    }
    return '#$id';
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

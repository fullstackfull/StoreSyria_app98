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
/// READ twin of the web `taxes.index` + `taxes.show` screens, rendered in one list, onto the SAME
/// store-scoped tax tables, so the two surfaces cannot disagree.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - IT IS READ ONLY. Every tax write (a class, a rate method) stays on the web panel. This screen
///     edits nothing.
///   - A RATE IS A PERCENTAGE, NOT MONEY. No price, order total or currency is shown, because none
///     travels.
///   - A NULL JURISDICTION IS "EVERYWHERE", shown as a word, not a blank.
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
      'tax_rates_read_only_note'.tr,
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
}

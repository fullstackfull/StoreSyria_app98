import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/merchant_analytics_controller.dart';
import '../../../core/model/merchant_analytics_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `ANA-SUMMARY` — THE MERCHANT ANALYTICS HEADLINE: the store's operational KPIs over a period, each
/// stated with the caveats that keep it honest.
/// =================================================================================================
///
/// Reached from the Settings hub on the `Manage Reports` name. It reads `api/admin/merchant-analytics`
/// — the admin-app READ twin of the web `/analytics` dashboard — onto the SAME reader
/// (`MerchantAnalyticsFigures::forStore`), so the two surfaces cannot disagree about a figure.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - IT IS READ ONLY. No figure is edited here; the dashboard's write controls (saved periods,
///     schedules, thresholds) stay on the web panel.
///   - NO MONEY. Only the five operational KPIs travel — orders, visits, conversion, customers,
///     retention; the payments/profit tiles stay on the web dashboard.
///   - A FIGURE THAT DOES NOT STAND SAYS SO. When a KPI is not authoritative, or carries caveats, the
///     tile shows a "qualified" marker rather than a confident bare number — the whole point of the
///     server's truthful indicators.
///
/// A single record (not a list): loading, and an error-with-retry on an unreadable/refused read; no
/// empty state, because the five tiles always exist (a figure with no value shows a dash). RTL/LTR is
/// the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class MerchantAnalyticsScreen extends StatefulWidget {
  const MerchantAnalyticsScreen({super.key});

  @override
  State<MerchantAnalyticsScreen> createState() => _MerchantAnalyticsScreenState();
}

class _MerchantAnalyticsScreenState extends State<MerchantAnalyticsScreen> {
  late final MerchantAnalyticsController _controller = MerchantAnalyticsController();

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
          child: Text('merchant_analytics_title'.tr, key: const Key('merchant-analytics-title')),
        ),
      ),
      body: Obx(() {
        final MerchantAnalyticsView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('merchant-analytics-loading'),
            child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(accent)),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          return ErrorState(
            key: const Key('merchant-analytics-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(MerchantAnalyticsView view, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('merchant-analytics-body'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _periodCard(view.period, isDark, primaryText, accent),
          const SizedBox(height: 12),
          _note(primaryText),
          const SizedBox(height: 10),
          ...view.tiles.map((t) => _kpiCard(t, isDark, primaryText, accent)),
        ],
      ),
    );
  }

  Widget _periodCard(MerchantAnalyticsPeriod period, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final String range = (period.from.isEmpty || period.to.isEmpty)
        ? '—'
        : '${period.from} → ${period.to}';

    return Container(
      key: const Key('merchant-analytics-period'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'merchant_analytics_period_heading'.tr,
            style: TextStyle(color: subtle, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(range, style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700)),
          if (period.clamped) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'merchant_analytics_period_clamped'.tr,
              style: TextStyle(color: accent, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _note(Color primaryText) {
    return Text(
      'merchant_analytics_read_only_note'.tr,
      style: TextStyle(
        color: primaryText.withValues(alpha: 0.6),
        fontSize: 11,
        fontStyle: FontStyle.italic,
      ),
    );
  }

  Widget _kpiCard(MerchantAnalyticsTile tile, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final MerchantAnalyticsKpi kpi = tile.kpi;
    final bool qualified = !kpi.authoritative || kpi.caveats.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: Key('merchant-analytics-kpi-${tile.labelKey}'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tile.labelKey.tr, style: TextStyle(color: subtle, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(
                    kpi.hasValue ? kpi.value! : '—',
                    style: TextStyle(color: primaryText, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            if (qualified)
              Semantics(
                label: 'merchant_analytics_qualified'.tr,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.info_outline, size: 14, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        'merchant_analytics_qualified'.tr,
                        style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

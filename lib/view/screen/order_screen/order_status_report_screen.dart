import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/order_controller.dart';
import '../../../core/model/order_status_report.dart';
import '../../../utils/store_syria_brand.dart';
import '../../new_widgets/order_status_badge.dart';
import '../../widget/error_empty_state.dart';

/// `ANA-002` — ORDER COUNT BY STATUS: HOW MANY OF THE STORE'S ORDERS SIT IN EACH STATE.
/// =================================================================================================
///
/// The merchant web panel has shown this report since `ANA-002`; this is its admin-app twin, reading
/// `api/admin/order-status-report`. The server's `OrderStatusAnalytics` reader is the authority on the
/// count — the SAME reader the web screen renders — so the two surfaces cannot disagree. This screen
/// DISPLAYS; it computes nothing and there is no money to show, because a status is an operational
/// fact, not a figure.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
///
/// THE PERIOD IS OPT-IN. "All time" sends no period; a window narrows the count. The status LABELS are
/// the app's own [StatusBadgeHelper] map (the admin API does not run `SetLocate`, so the server sends
/// raw integers and the phone labels them), and the server's out-of-range "other" bucket is named on
/// its own. RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class OrderStatusReportScreen extends StatefulWidget {
  const OrderStatusReportScreen({super.key});

  @override
  State<OrderStatusReportScreen> createState() => _OrderStatusReportScreenState();
}

class _OrderStatusReportScreenState extends State<OrderStatusReportScreen> {
  final OrderController _orders = Get.find<OrderController>();

  /// The period key the screen is reading, or empty for all time. One of the server's
  /// `AnalyticsPeriod` preset keys.
  String _period = '';

  /// The windows offered, each a server `AnalyticsPeriod` preset key (empty = all time). The label
  /// for each is resolved by [_periodLabel] through a LITERAL `.tr`, so every translation call on
  /// this screen is statically verifiable (`every_tr_key_resolves_test`).
  static const List<String> _periods = <String>[
    '',
    'last_7_days',
    'last_30_days',
    'last_90_days',
    'this_month',
    'last_month',
    'this_year',
  ];

  @override
  void initState() {
    super.initState();
    // After the first frame so the toast on a refused load has a context to show in.
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    _orders.loadOrderStatusReport(period: _period.isEmpty ? null : _period);
  }

  void _selectPeriod(String key) {
    if (_period == key) return;
    setState(() => _period = key);
    _reload();
  }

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
        // `Semantics(header: true)` because this screen draws its own Material AppBar rather than the
        // shared `simpleAppBar` — so a screen-reader user can jump to it with the next-heading gesture.
        // Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('order_status_report_title'.tr, key: const Key('order-status-report-title')),
        ),
      ),
      body: Column(
        children: <Widget>[
          _periodBar(isDark, primaryText, accent),
          Expanded(
            child: Obx(() {
              final OrderStatusReport? report = _orders.statusReport.value;

              if (_orders.isLoadingStatusReport.value && report == null) {
                return Center(
                  key: const Key('order-status-loading'),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                );
              }

              if (report == null || !report.readable) {
                // The read failed outright — an error with a retry, never a falsely calm "no orders".
                // `ErrorState` announces itself to a screen reader (`liveRegion`).
                return ErrorState(
                  key: const Key('order-status-failed'),
                  message: 'order_status_report_failed'.tr,
                  onRetry: _reload,
                );
              }

              if (report.isEmpty) {
                return EmptyState(
                  key: const Key('order-status-empty'),
                  message: 'order_status_report_empty'.tr,
                  icon: Icons.bar_chart_outlined,
                );
              }

              return _reportBody(context, report, isDark, primaryText, accent);
            }),
          ),
        ],
      ),
    );
  }

  Widget _periodBar(bool isDark, Color primaryText, Color accent) {
    final Color barColor = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      color: barColor,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _periods.map((key) {
            final bool selected = _period == key;
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(_periodLabel(key)),
                selected: selected,
                onSelected: (_) => _selectPeriod(key),
                selectedColor: accent,
                backgroundColor: isDark ? const Color(0xFF0F1A2E) : const Color(0xFFEEF2F7),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : primaryText,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _reportBody(
    BuildContext context,
    OrderStatusReport report,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('order-status-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _totalCard(report, isDark, primaryText, accent),
          const SizedBox(height: 16),
          ...report.counts.map((row) => _statusRow(context, row, isDark, primaryText)),
        ],
      ),
    );
  }

  Widget _totalCard(OrderStatusReport report, bool isDark, Color primaryText, Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'order_status_report_total'.tr,
                style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                '${report.total}',
                key: const Key('order-status-total'),
                style: TextStyle(color: primaryText, fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Text(
            report.period.allTime ? 'period_all_time'.tr : _periodLabel(report.period.key),
            style: TextStyle(color: accent, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(BuildContext context, OrderStatusCount row, bool isDark, Color primaryText) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                row.label,
                style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
            Text(
              '${row.count}',
              style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  /// The merchant-language label for a period key, resolved through a LITERAL `.tr` per case so the
  /// translation census can verify every key statically. An unknown key falls to all-time.
  String _periodLabel(String key) {
    switch (key) {
      case 'last_7_days':
        return 'period_last_7_days'.tr;
      case 'last_30_days':
        return 'period_last_30_days'.tr;
      case 'last_90_days':
        return 'period_last_90_days'.tr;
      case 'this_month':
        return 'period_this_month'.tr;
      case 'last_month':
        return 'period_last_month'.tr;
      case 'this_year':
        return 'period_this_year'.tr;
      case '':
      default:
        return 'period_all_time'.tr;
    }
  }
}

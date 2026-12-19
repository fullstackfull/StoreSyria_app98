import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/order_controller.dart';
import '../../../core/model/order_returns.dart';
import '../../../core/permissions/merchant_permissions.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';
import 'return_policy_screen.dart';

/// `RET-002` — THE RETURN-INSPECTION WORKLIST: EVERY RETURNED LINE OF THE STORE, ACROSS ORDERS.
/// =================================================================================================
///
/// The one screen a merchant uses to work through returns waiting to be inspected. It reads the
/// store's worklist from `api/admin/order-returns` — the server's `ReturnInspectionQueue` builder is
/// the authority on which orders appear (its tenancy predicate), which lines each carries, and the
/// verdict/condition of each. This screen DISPLAYS; it decides nothing and computes no money, and
/// there is no money to show — a line carries identifiers, a quantity, a name and its condition.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
///
/// RECORDING A VERDICT IS A GATED WRITE, and this screen offers it per line through the verdict
/// control (`api/admin/order-return-inspection`). The screen DECIDES NOTHING: it sends the merchant's
/// choice and reads back the condition the server recorded — whether the line may return to sale is
/// the engine's answer, never recomputed here, and there is still no money to show. A refused write
/// (a staff member without `Manage Order`, another tenant's order, an unknown verdict) surfaces the
/// server's own sentence and changes nothing; a recorded one reloads the current view. RTL/LTR is the
/// app's own `Directionality` and light/dark read from `Theme.of(context).brightness`, the posture
/// every other order screen takes.
class OrderReturnsScreen extends StatefulWidget {
  const OrderReturnsScreen({super.key});

  @override
  State<OrderReturnsScreen> createState() => _OrderReturnsScreenState();
}

class _OrderReturnsScreenState extends State<OrderReturnsScreen> {
  final OrderController _orders = Get.find<OrderController>();

  /// The state the worklist is filtered to, or null for all. 1 = requested, 2 = approved.
  int? _state;

  /// The 1-based page the worklist is showing.
  int _page = 1;

  @override
  void initState() {
    super.initState();
    // After the first frame so the toast on a refused load has a context to show in.
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    _orders.loadOrderReturns(returnState: _state, page: _page);
  }

  void _filter(int? state) {
    if (_state == state) return;
    setState(() {
      _state = state;
      _page = 1;
    });
    _reload();
  }

  void _goToPage(int page) {
    setState(() => _page = page);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffold = isDark ? const Color(0xFF0F1A2E) : const Color(0xFFF5F7FA);
    final Color primaryText = isDark ? Colors.white : const Color(0xFF0F1A2E);

    return Scaffold(
      backgroundColor: scaffold,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF18263F) : Colors.white,
        foregroundColor: primaryText,
        elevation: 0,
        // `Semantics(header: true)` because this screen draws its own Material AppBar rather than the
        // shared `simpleAppBar` (whose title is already a heading) — so a screen-reader user can jump
        // to "where am I" with the next-heading gesture. Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('returns_title'.tr, key: const Key('returns-screen-title')),
        ),
        actions: <Widget>[
          // RET-02 — the return window, READ ONLY. Offered on `Manage Setting` (the same permission
          // its server door requires; the server is the control). A merchant inspecting returns can
          // check the policy each one is measured against. `mayOffer`, not `may`: a client shipped
          // ahead of its backend receives no permission list and must still offer the screen.
          if (MerchantPermissions.current.mayOffer(Permissions.manageSetting))
            IconButton(
              key: const Key('returns-policy-entry'),
              tooltip: 'return_policy_entry'.tr,
              icon: const Icon(Icons.rule_folder_outlined),
              onPressed: () => Get.to(() => const ReturnPolicyScreen()),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          _filterBar(isDark, primaryText),
          Expanded(
            child: Obx(() {
              final OrderReturnWorklist? worklist = _orders.returnWorklist.value;

              if (_orders.isLoadingReturns.value && worklist == null) {
                return Center(
                  key: const Key('returns-loading'),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue,
                    ),
                  ),
                );
              }

              if (worklist == null) {
                // The read failed outright — an error with a retry, never a falsely calm "nothing to
                // inspect". `ErrorState` announces itself to a screen reader (`liveRegion`).
                return ErrorState(
                  key: const Key('returns-failed'),
                  message: 'returns_failed'.tr,
                  onRetry: _reload,
                );
              }

              if (!worklist.available) {
                // The inspection records are not installed on this server — not an error, just a
                // surface this store does not have yet.
                return EmptyState(
                  key: const Key('returns-unavailable'),
                  message: 'returns_not_available'.tr,
                  icon: Icons.inventory_2_outlined,
                );
              }

              if (worklist.isEmpty) {
                return EmptyState(
                  key: const Key('returns-empty'),
                  message: 'returns_empty'.tr,
                  icon: Icons.assignment_turned_in_outlined,
                );
              }

              return _worklist(worklist, isDark, primaryText);
            }),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  //  THE STATE FILTER
  // ============================================================================

  Widget _filterBar(bool isDark, Color primaryText) {
    final Color bar = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      color: bar,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        key: const Key('returns-filter'),
        children: <Widget>[
          _filterChip('returns_filter_all'.tr, null, isDark, primaryText),
          const SizedBox(width: 8),
          _filterChip('returns_state_requested'.tr, ReturnState.requested, isDark, primaryText),
          const SizedBox(width: 8),
          _filterChip('returns_state_approved'.tr, ReturnState.approved, isDark, primaryText),
        ],
      ),
    );
  }

  Widget _filterChip(String label, int? state, bool isDark, Color primaryText) {
    final bool selected = _state == state;
    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return ChoiceChip(
      key: Key('returns-filter-${state ?? 'all'}'),
      label: Text(label),
      selected: selected,
      onSelected: (_) => _filter(state),
      selectedColor: accent,
      backgroundColor: isDark ? const Color(0xFF0F1A2E) : const Color(0xFFEDF1F7),
      labelStyle: TextStyle(
        color: selected ? Colors.white : primaryText,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
    );
  }

  // ============================================================================
  //  THE WORKLIST
  // ============================================================================

  Widget _worklist(OrderReturnWorklist worklist, bool isDark, Color primaryText) {
    return ListView(
      key: const Key('returns-list'),
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (worklist.inspectionRequired)
          _banner('returns_inspection_required'.tr, isDark),
        for (final OrderReturnRow order in worklist.orders)
          _orderCard(order, isDark, primaryText),
        const SizedBox(height: 8),
        _pager(worklist, isDark, primaryText),
      ],
    );
  }

  Widget _orderCard(OrderReturnRow order, bool isDark, Color primaryText) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color secondary = isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C);

    return Container(
      key: Key('returns-order-${order.orderId}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  order.orderReference.isEmpty
                      ? '#${order.orderId}'
                      : order.orderReference,
                  style: TextStyle(
                    color: primaryText,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              _statePill(order.stateLabel, isDark),
            ],
          ),
          if (order.awaiting > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'returns_awaiting_count'.trParams({'count': '${order.awaiting}'}),
                style: TextStyle(color: secondary, fontSize: 12),
              ),
            ),
          const SizedBox(height: 10),
          if (!order.readable)
            Text(
              'returns_lines_unreadable'.tr,
              key: Key('returns-order-${order.orderId}-unreadable'),
              style: TextStyle(color: secondary, fontStyle: FontStyle.italic, fontSize: 12),
            )
          else
            for (final OrderReturnLine line in order.lines)
              _lineRow(order, line, isDark, primaryText, secondary),
        ],
      ),
    );
  }

  Widget _lineRow(
      OrderReturnRow order, OrderReturnLine line, bool isDark, Color primaryText, Color secondary) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            line.name ?? 'returns_line_unnamed'.tr,
                            style: TextStyle(color: primaryText, fontSize: 14),
                          ),
                        ),
                        if (line.shopperFlagged)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 6),
                            child: Icon(Icons.flag,
                                size: 14,
                                color: isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue),
                          ),
                      ],
                    ),
                    if (line.variantName != null)
                      Text(line.variantName!, style: TextStyle(color: secondary, fontSize: 12)),
                    Text(
                      'returns_line_qty'.trParams({'qty': '${line.quantity}'}),
                      style: TextStyle(color: secondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              _conditionBadge(line.condition, line.conditionLabel, isDark),
            ],
          ),
          _verdictControl(order, line, isDark, secondary),
        ],
      ),
    );
  }

  // ============================================================================
  //  THE VERDICT CONTROL — RECORD ONE LINE'S CONDITION
  // ============================================================================

  /// The buttons that record a verdict for a line. The server is the authority on what a verdict
  /// means (whether the line may return to sale); these only offer the keys `ReturnVerdict` holds, so
  /// a key the engine would reject is never sent. The resellable choice reads in the brand accent and
  /// the three withholding choices in a muted tone, so "back on sale" is the visibly distinct action.
  /// While a write is in flight every button is disabled, so a verdict cannot be double-sent.
  Widget _verdictControl(OrderReturnRow order, OrderReturnLine line, bool isDark, Color secondary) {
    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8, start: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'returns_verdict_record'.tr,
            style: TextStyle(color: secondary, fontSize: 11, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Obx(() {
            final bool busy = _orders.isRecordingReturnVerdict.value;
            return Wrap(
              key: Key('returns-verdict-${order.orderId}-${line.productId}-${line.variantId}'),
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final String verdict in ReturnVerdict.all)
                  _verdictButton(order, line, verdict, verdict == ReturnVerdict.resellable, accent,
                      secondary, busy),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _verdictButton(OrderReturnRow order, OrderReturnLine line, String verdict,
      bool isResellable, Color accent, Color secondary, bool busy) {
    final Color border = isResellable ? accent : secondary;
    final Color fg = isResellable ? accent : secondary;

    return OutlinedButton(
      key: Key('returns-verdict-${order.orderId}-${line.productId}-${line.variantId}-$verdict'),
      onPressed: busy ? null : () => _record(order, line, verdict),
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(ReturnVerdict.labelFor(verdict), style: const TextStyle(fontSize: 12)),
    );
  }

  Future<void> _record(OrderReturnRow order, OrderReturnLine line, String verdict) async {
    final RecordedReturnVerdict? recorded = await _orders.recordReturnInspection(
      orderId: order.orderId,
      productId: line.productId,
      verdict: verdict,
      variantId: line.variantId,
    );

    // The engine recorded it; reload the current view so the line's new condition appears. On a
    // refusal the controller has already shown the server's sentence and nothing changed.
    if (recorded != null && mounted) {
      _reload();
    }
  }

  // ============================================================================
  //  BADGES & PAGINATION
  // ============================================================================

  Widget _statePill(String label, bool isDark) {
    final Color bg = isDark ? const Color(0xFF0F1A2E) : const Color(0xFFEDF1F7);
    final Color fg = isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Widget _conditionBadge(String condition, String label, bool isDark) {
    late final Color bg;
    late final Color fg;

    switch (condition) {
      case ReturnLineCondition.resellable:
        bg = isDark ? const Color(0xFF123524) : const Color(0xFFE3F5EA);
        fg = isDark ? const Color(0xFF59D896) : const Color(0xFF1E7B4B);
        break;
      case ReturnLineCondition.withheld:
        bg = isDark ? const Color(0xFF3A1720) : const Color(0xFFFBE4E8);
        fg = isDark ? const Color(0xFFF07A92) : const Color(0xFFB4283F);
        break;
      case ReturnLineCondition.awaiting:
      default:
        bg = isDark ? const Color(0xFF3A3017) : const Color(0xFFFBF2DD);
        fg = isDark ? const Color(0xFFE2B457) : const Color(0xFF9A6B10);
        break;
    }

    return Container(
      key: Key('returns-condition-$condition'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Widget _pager(OrderReturnWorklist worklist, bool isDark, Color primaryText) {
    if (worklist.pages <= 1) return const SizedBox.shrink();

    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Row(
      key: const Key('returns-pager'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        TextButton(
          key: const Key('returns-prev'),
          onPressed: worklist.page > 1 ? () => _goToPage(worklist.page - 1) : null,
          style: TextButton.styleFrom(foregroundColor: accent),
          child: Text('returns_prev'.tr),
        ),
        Text(
          'returns_page_of'.trParams({
            'page': '${worklist.page}',
            'pages': '${worklist.pages}',
          }),
          style: TextStyle(color: primaryText, fontSize: 13),
        ),
        TextButton(
          key: const Key('returns-next'),
          onPressed: worklist.page < worklist.pages ? () => _goToPage(worklist.page + 1) : null,
          style: TextButton.styleFrom(foregroundColor: accent),
          child: Text('returns_next'.tr),
        ),
      ],
    );
  }

  Widget _banner(String message, bool isDark) {
    final Color bg = isDark ? const Color(0xFF3A3017) : const Color(0xFFFBF2DD);
    final Color fg = isDark ? const Color(0xFFE2B457) : const Color(0xFF9A6B10);

    return Container(
      key: const Key('returns-inspection-banner'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: fg, fontSize: 12))),
        ],
      ),
    );
  }

}

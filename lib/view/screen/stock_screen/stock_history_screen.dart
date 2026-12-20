import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/stock_controller/stock_history_controller.dart';
import '../../../core/model/stock_history_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `INV-003` — ONE PRODUCT'S STOCK-MOVEMENT HISTORY: the time-ordered answer to *"why is this 7 and
/// not 9"*.
/// =================================================================================================
///
/// Reached from the stock-levels catalogue (a product card's "view history" action). It reads
/// `api/admin/inventory-history?product=<id>` — the admin-app twin of the web
/// `InventoryController::history` screen, onto the SAME `StockHistory::forProduct` reader, so the two
/// surfaces cannot disagree.
///
/// FOUR PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - IT COMPUTES NO BALANCE AND NO TOTAL. D-15 forbids inferring stock from anything but the
///     recorded column; a running total on a screen is that inference in a merchant-friendly costume.
///   - ABSENCE IS ABSENCE: when NEITHER record table exists it says "no record is kept for this
///     product", not "nothing has changed" — the distinction the server's three-state reader keeps.
///   - THE TWO KINDS STAY DISTINGUISHABLE: a movement shows a direction and a quantity; a correction
///     shows a before and an after. They are never one signed number.
///   - NO MONEY is shown, because none travels.
///
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class StockHistoryScreen extends StatefulWidget {
  const StockHistoryScreen({super.key, required this.productId, this.productName});

  final int productId;
  final String? productName;

  @override
  State<StockHistoryScreen> createState() => _StockHistoryScreenState();
}

class _StockHistoryScreenState extends State<StockHistoryScreen> {
  // Instantiated directly (not via Get.put) because the controller is per-product: a tag collision
  // between two products' histories would otherwise hand one product's rows to the other's screen.
  late final StockHistoryController _controller = StockHistoryController(
    productId: widget.productId,
    productName: widget.productName,
  );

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
        // `Semantics(header: true)` because this screen draws its own Material AppBar rather than the
        // shared `simpleAppBar`. Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('stock_history_title'.tr, key: const Key('stock-history-title')),
        ),
      ),
      body: Obx(() {
        final StockHistoryView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('stock-history-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          // The read failed (or was refused) outright — an error with a retry, never a falsely calm
          // "no history". `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('stock-history-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, StockHistoryView view, bool isDark, Color primaryText, Color accent) {
    final String heading = view.productName.isNotEmpty
        ? view.productName
        : (widget.productName ?? '').isNotEmpty
            ? widget.productName!
            : 'stock_history_unnamed'.tr;

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('stock-history-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _header(heading, view, primaryText, accent),
          const SizedBox(height: 16),
          if (view.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('stock-history-empty'),
                // "No record is kept" vs "nothing has been recorded yet" are different facts, and the
                // server's `records_available` decides which is true. A merchant must not read an
                // installation that keeps no history as a product that has never moved.
                message: view.noRecordKept
                    ? 'stock_history_no_record_kept'.tr
                    : 'stock_history_empty'.tr,
                icon: Icons.history_toggle_off_outlined,
              ),
            )
          else
            ...view.entries.map((entry) => _entryRow(entry, view, isDark, primaryText, accent)),
        ],
      ),
    );
  }

  Widget _header(String heading, StockHistoryView view, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            heading,
            key: const Key('stock-history-product-name'),
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            '${'stock_history_recorded_now'.tr} ${view.productStock}',
            style: TextStyle(color: subtle, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            'stock_history_no_total_note'.tr,
            style: TextStyle(color: subtle, fontSize: 11, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _entryRow(StockHistoryEntry entry, StockHistoryView view, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final String variantLabel = _variantLabel(entry, view);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: Key('stock-history-row-${entry.kind}-${entry.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(_icon(entry), color: accent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _sentence(entry),
                    style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(entry.at, style: TextStyle(color: subtle, fontSize: 12)),
                  if (entry.orderId != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text('${'stock_history_order'.tr} #${entry.orderId}', style: TextStyle(color: subtle, fontSize: 12)),
                  ],
                  if (variantLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text('${'stock_history_variant'.tr} $variantLabel', style: TextStyle(color: subtle, fontSize: 12)),
                  ],
                  if ((entry.note ?? '').isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(entry.note!, style: TextStyle(color: subtle, fontSize: 12, fontStyle: FontStyle.italic)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _icon(StockHistoryEntry entry) {
    if (entry.isCorrection) {
      return Icons.edit_outlined;
    }
    return entry.direction == 'in' ? Icons.add_circle_outline : Icons.remove_circle_outline;
  }

  /// A plain sentence per row. A movement names a direction and a count; a correction names the two
  /// counts. The two are never flattened into one signed number.
  String _sentence(StockHistoryEntry entry) {
    if (entry.isMovement) {
      final String verb = entry.direction == 'in'
          ? 'stock_history_added'.tr
          : 'stock_history_took'.tr;
      return '$verb ${entry.quantity ?? 0} ${'stock_history_units'.tr}';
    }
    if (entry.isCorrection) {
      return '${'stock_history_changed_from'.tr} ${entry.before ?? 0} ${'stock_history_to'.tr} ${entry.after ?? 0}';
    }
    // An unknown kind renders neutrally rather than being dropped.
    return entry.kind;
  }

  String _variantLabel(StockHistoryEntry entry, StockHistoryView view) {
    if (entry.variantId == null) {
      return '';
    }
    for (final StockHistoryVariant v in view.variants) {
      if (v.id == entry.variantId) {
        return v.label;
      }
    }
    return '#${entry.variantId}';
  }
}

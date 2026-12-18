import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/stock_controller/inventory_controller.dart';
import '../../../core/model/inventory_model.dart';
import '../../../core/model/stock_hold_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';
import 'stock_history_screen.dart';

/// `INV-002` / `INV-009` — THE STOCK-LEVELS CATALOGUE: the store's products and variants, each with
/// the three quantities a reorder decision needs.
/// =================================================================================================
///
/// The merchant web panel has shown this since `INV-002`; this is its admin-app twin, reading
/// `api/admin/inventory`. The server's one figure engine is the authority — the SAME source the web
/// screen renders and the stock-holds screen reads — so the three surfaces cannot disagree. This
/// screen DISPLAYS; it computes no figure and writes no stock column (the stocktake and hold write
/// surfaces are their own screens). The `available` figure is the server's clamp (`INV-009`): a
/// negative `recorded` reads as `0` available, with the negative kept beside it as the oversell signal.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final InventoryController _controller = Get.put(InventoryController());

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
        // shared `simpleAppBar` — so a screen-reader user can jump to it with the next-heading gesture.
        // Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('inventory_title'.tr, key: const Key('inventory-title')),
        ),
      ),
      body: Obx(() {
        final InventoryCatalogue page = _controller.catalogue.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('inventory-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no products".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('inventory-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, page, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, InventoryCatalogue page, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('inventory-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _subtitleBanner(isDark, primaryText, accent),
          const SizedBox(height: 16),
          if (page.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('inventory-empty'),
                message: 'inventory_empty'.tr,
                icon: Icons.inventory_2_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(page, primaryText),
            const SizedBox(height: 8),
            ...page.products.map((row) => _productCard(context, row, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// A read-only view of stock levels, so a merchant does not look for an edit control this surface
  /// deliberately does not carry (stocktakes and holds are their own screens).
  Widget _subtitleBanner(bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Container(
      key: const Key('inventory-subtitle-banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bannerColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'inventory_subtitle'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.8), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(InventoryCatalogue page, Color primaryText) {
    return Text(
      '${page.total} ${'inventory_items'.tr}',
      key: const Key('inventory-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _productCard(BuildContext context, InventoryProductRow row, bool isDark, Color primaryText, Color accent) {
    final StockHoldLine line = row.product;
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    line.name.isNotEmpty ? line.name : 'inventory_unnamed'.tr,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                // The available figure is the headline — the server's clamp, never below zero.
                Text(
                  '${line.available}',
                  key: Key('inventory-available-${line.productId}'),
                  style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 4),
                Text('inventory_available'.tr, style: TextStyle(color: subtle, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 8),
            _figureChips(line, primaryText, accent, subtle),
            if (!line.tracked) ...<Widget>[
              const SizedBox(height: 6),
              Text('inventory_not_tracked'.tr, style: TextStyle(color: subtle, fontSize: 12, fontStyle: FontStyle.italic)),
            ],
            if (line.overCommittedSentence != null) ...<Widget>[
              const SizedBox(height: 8),
              _overCommittedBanner(line.overCommittedSentence!, isDark),
            ],
            if (row.promisedUntil != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                '${'inventory_promised_until'.tr} ${row.promisedUntil}',
                style: TextStyle(color: subtle, fontSize: 12),
              ),
            ],
            if (row.hasVariants) ...<Widget>[
              const SizedBox(height: 10),
              Text('inventory_variants'.tr, style: TextStyle(color: subtle, fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              ...row.variants.map((variant) => _variantRow(variant, primaryText, accent, subtle)),
            ],
            // `INV-003`: drill into this product's stock-movement history — the time-ordered answer
            // to "why is this 7 and not 9". A read-only drill-down; it changes no figure here.
            if (line.productId > 0) ...<Widget>[
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: Key('inventory-history-${line.productId}'),
                  onPressed: () => Get.to(
                    () => StockHistoryScreen(productId: line.productId, productName: line.name),
                  ),
                  icon: Icon(Icons.history_outlined, size: 18, color: accent),
                  label: Text(
                    'inventory_view_history'.tr,
                    style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _figureChips(StockHoldLine line, Color primaryText, Color accent, Color subtle) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _chip(Icons.inventory_outlined, '${'inventory_recorded'.tr} ${line.recorded}', subtle),
        _chip(Icons.lock_outline, '${'inventory_held'.tr} ${line.held}', line.held > 0 ? accent : subtle),
        _chip(Icons.event_available_outlined, '${'inventory_reserved'.tr} ${line.reserved}', subtle),
        _chip(Icons.warehouse_outlined, '${'inventory_on_hand'.tr} ${line.onHand}', subtle),
      ],
    );
  }

  Widget _variantRow(StockHoldLine variant, Color primaryText, Color accent, Color subtle) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8, bottom: 6),
      child: Row(
        children: <Widget>[
          Icon(Icons.subdirectory_arrow_right, color: subtle, size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              variant.name.isNotEmpty ? variant.name : 'inventory_unnamed'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.85), fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${variant.available}',
            key: Key('inventory-variant-available-${variant.variantId}'),
            style: TextStyle(color: accent, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          Text('inventory_available'.tr, style: TextStyle(color: subtle, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _overCommittedBanner(String sentence, bool isDark) {
    final Color warn = isDark ? const Color(0xFFFFB4A2) : const Color(0xFFB23A2E);
    final Color bg = isDark ? const Color(0xFF3A1E1A) : const Color(0xFFFCE8E6);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.warning_amber_outlined, color: warn, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(sentence, style: TextStyle(color: warn, fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

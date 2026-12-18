import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/price_list_controller.dart';
import '../../../core/model/price_list_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `PRICE-002(b)` — THE STORE'S CONFIGURED PRICE LISTS: per-product base prices, each optionally
/// targeted at a customer segment and a market, with a priority and an active flag.
/// =================================================================================================
///
/// The merchant web panel has shown this since `PRICE-002`; this is its admin-app twin, reading
/// `api/admin/price-lists`. The server's `PriceListDirectory::forStore()` reader is the authority —
/// the SAME source the web screen renders — so the two surfaces cannot disagree. This screen
/// DISPLAYS; it computes NO money. The `unit_price` it shows is the string the server already trimmed,
/// rendered verbatim; this screen cannot create, edit, re-price, activate or delete a row (the write
/// half stays with the web screen's `Manage Product`-gated handlers).
///
/// IT NAMES "EVERY" IN WORDS. A row with no segment applies to every customer and a row with no market
/// applies in every market; the screen prints the word rather than a blank, so a merchant is never
/// left wondering whether a cell is "all" or "missing".
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class PriceListScreen extends StatefulWidget {
  const PriceListScreen({super.key});

  @override
  State<PriceListScreen> createState() => _PriceListScreenState();
}

class _PriceListScreenState extends State<PriceListScreen> {
  final PriceListController _controller = Get.put(PriceListController());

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
          child: Text('price_lists_title'.tr, key: const Key('price-lists-title')),
        ),
      ),
      body: Obx(() {
        final PriceListPage page = _controller.page.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('price-lists-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no price lists".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('price-lists-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, page, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, PriceListPage page, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('price-lists-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _subtitleBanner(isDark, primaryText, accent),
          const SizedBox(height: 16),
          if (page.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('price-lists-empty'),
                message: 'price_lists_empty'.tr,
                icon: Icons.sell_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(page, primaryText),
            const SizedBox(height: 8),
            ...page.rows.map((row) => _priceRow(context, row, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// The plain statement of what this screen is, above the list — a read-only view of the configured
  /// prices, so a merchant does not look for an edit control this surface deliberately does not carry.
  Widget _subtitleBanner(bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Container(
      key: const Key('price-lists-subtitle-banner'),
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
              'price_lists_subtitle'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.8), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(PriceListPage page, Color primaryText) {
    return Text(
      '${page.total} ${'price_lists_items'.tr}',
      key: const Key('price-lists-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _priceRow(BuildContext context, PriceListRow row, bool isDark, Color primaryText, Color accent) {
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
                    row.productName.isNotEmpty ? row.productName : 'price_lists_unknown_product'.tr,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                // The configured price, rendered verbatim from the server's already-trimmed string.
                Text(
                  row.unitPrice,
                  key: Key('price-lists-unit-price-${row.id}'),
                  style: TextStyle(color: accent, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _chip(
                  Icons.group_outlined,
                  row.appliesToEveryCustomer
                      ? 'price_lists_every_customer'.tr
                      : (row.segmentName?.isNotEmpty == true ? row.segmentName! : 'price_lists_unknown_target'.tr),
                  accent,
                ),
                _chip(
                  Icons.public_outlined,
                  row.appliesToEveryMarket
                      ? 'price_lists_every_market'.tr
                      : (row.marketName?.isNotEmpty == true ? row.marketName! : 'price_lists_unknown_target'.tr),
                  accent,
                ),
                _chip(
                  row.isActive ? Icons.check_circle_outline : Icons.pause_circle_outline,
                  row.isActive ? 'price_lists_active'.tr : 'price_lists_inactive'.tr,
                  row.isActive ? accent : subtle,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${'price_lists_priority'.tr} ${row.priority}',
              style: TextStyle(color: subtle, fontSize: 12),
            ),
          ],
        ),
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

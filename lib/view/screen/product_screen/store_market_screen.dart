import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/store_market_controller.dart';
import '../../../core/model/store_market_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `PRICE-002(c)` — THE STORE'S MARKETS: the regions a store sells into and names for itself, which
/// one is the default a shopper is priced in, and how many price rows each one carries.
/// =================================================================================================
///
/// The merchant web panel has shown this since `PRICE-002`; this is its admin-app twin, reading
/// `api/admin/store-markets`. The server's `MarketDirectory::forStore()` reader is the authority —
/// the SAME source the web screen renders — so the two surfaces cannot disagree. This screen
/// DISPLAYS; it carries NO money and no write control: it cannot create, rename, (de)activate or
/// delete a market or move the default (the write half stays with the web screen's handlers). The
/// only number on a row is the count of the store's own price rows that target the market.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id and names no market; an operator who has selected no store is told so by the
/// server's own sentence. RTL/LTR is the app's `Directionality`; light/dark read from
/// `Theme.of(context).brightness`.
class StoreMarketScreen extends StatefulWidget {
  const StoreMarketScreen({super.key});

  @override
  State<StoreMarketScreen> createState() => _StoreMarketScreenState();
}

class _StoreMarketScreenState extends State<StoreMarketScreen> {
  final StoreMarketController _controller = Get.put(StoreMarketController());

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
          child: Text('store_markets_title'.tr, key: const Key('store-markets-title')),
        ),
      ),
      body: Obx(() {
        final StoreMarketPage page = _controller.page.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('store-markets-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no markets".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('store-markets-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, page, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, StoreMarketPage page, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('store-markets-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _subtitleBanner(isDark, primaryText, accent),
          const SizedBox(height: 16),
          if (page.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('store-markets-empty'),
                message: 'store_markets_empty'.tr,
                icon: Icons.public_off_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(page, primaryText),
            const SizedBox(height: 8),
            ...page.markets.map((market) => _marketRow(context, market, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// The plain statement of what this screen is, above the list — a read-only view of the store's
  /// markets, so a merchant does not look for an edit control this surface deliberately does not carry.
  Widget _subtitleBanner(bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Container(
      key: const Key('store-markets-subtitle-banner'),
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
              'store_markets_subtitle'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.8), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(StoreMarketPage page, Color primaryText) {
    return Text(
      '${page.total} ${'store_markets_items'.tr}',
      key: const Key('store-markets-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _marketRow(BuildContext context, StoreMarketRow market, bool isDark, Color primaryText, Color accent) {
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
                    market.name.isNotEmpty ? market.name : 'store_markets_unnamed'.tr,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                if (market.code.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 12),
                  Text(
                    market.code,
                    key: Key('store-markets-code-${market.id}'),
                    style: TextStyle(color: subtle, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                if (market.isDefault)
                  _chip(Icons.star_outline, 'store_markets_default'.tr, accent),
                _chip(
                  market.isActive ? Icons.check_circle_outline : Icons.pause_circle_outline,
                  market.isActive ? 'store_markets_active'.tr : 'store_markets_inactive'.tr,
                  market.isActive ? accent : subtle,
                ),
                // The count of the store's own price rows targeting this market — a visibility
                // figure so a merchant sees a market is not an empty label, not a shopper charge.
                _chip(
                  Icons.sell_outlined,
                  '${market.priceCount} ${'store_markets_prices'.tr}',
                  subtle,
                ),
              ],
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

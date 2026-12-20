import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/shipping_zone_controller.dart';
import '../../../core/model/shipping_zone_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `SHIP-ZONES(a)` — THE STORE'S SHIPPING ZONES: the regions a store ships to and the methods each
/// region offers.
/// =================================================================================================
///
/// The merchant web panel has shown this since the platform shipped; this is its admin-app twin,
/// reading `api/admin/shipping-zones`. The server's own `shipping_zones` rows are the authority — the
/// SAME source the web screen renders — so the two surfaces cannot disagree. This screen DISPLAYS; it
/// carries NO money and no write control: it cannot create, rename or delete a zone, nor add, remove
/// or re-price a method (the write half, and every charge, stay with the web screen's handlers). The
/// only number on a row is the COUNT of methods the zone offers; the method NAMES travel, never their
/// charges.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id and names no zone; an operator who has selected no store is told so by the
/// server's own sentence. RTL/LTR is the app's `Directionality`; light/dark read from
/// `Theme.of(context).brightness`.
class ShippingZoneScreen extends StatefulWidget {
  const ShippingZoneScreen({super.key});

  @override
  State<ShippingZoneScreen> createState() => _ShippingZoneScreenState();
}

class _ShippingZoneScreenState extends State<ShippingZoneScreen> {
  final ShippingZoneController _controller = Get.put(ShippingZoneController());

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
          child: Text('shipping_zones_title'.tr, key: const Key('shipping-zones-title')),
        ),
      ),
      body: Obx(() {
        final ShippingZonePage page = _controller.page.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('shipping-zones-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no zones".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('shipping-zones-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, page, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, ShippingZonePage page, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('shipping-zones-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _subtitleBanner(isDark, primaryText, accent),
          const SizedBox(height: 16),
          if (page.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('shipping-zones-empty'),
                message: 'shipping_zones_empty'.tr,
                icon: Icons.local_shipping_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(page, primaryText),
            const SizedBox(height: 8),
            ...page.zones.map((zone) => _zoneCard(context, zone, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// A read-only view of the store's shipping zones, so a merchant does not look for an edit control
  /// this surface deliberately does not carry (creating zones and setting charges are web handlers).
  Widget _subtitleBanner(bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Container(
      key: const Key('shipping-zones-subtitle-banner'),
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
              'shipping_zones_subtitle'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.8), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(ShippingZonePage page, Color primaryText) {
    return Text(
      '${page.total} ${'shipping_zones_items'.tr}',
      key: const Key('shipping-zones-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _zoneCard(BuildContext context, ShippingZoneRow zone, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final String? region = zone.regionLine;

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
                    zone.zoneName.isNotEmpty ? zone.zoneName : 'shipping_zones_unnamed'.tr,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${zone.methodCount}',
                  key: Key('shipping-zones-method-count-${zone.id}'),
                  style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 4),
                Text('shipping_zones_methods'.tr, style: TextStyle(color: subtle, fontSize: 11)),
              ],
            ),
            if (region != null) ...<Widget>[
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(Icons.place_outlined, color: subtle, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(region, style: TextStyle(color: subtle, fontSize: 12)),
                  ),
                ],
              ),
            ] else ...<Widget>[
              const SizedBox(height: 6),
              Text('shipping_zones_everywhere'.tr, style: TextStyle(color: subtle, fontSize: 12, fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: 10),
            if (zone.methodNames.isEmpty)
              Text('shipping_zones_no_methods'.tr, style: TextStyle(color: subtle, fontSize: 12, fontStyle: FontStyle.italic))
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: zone.methodNames
                    .map((name) => _chip(Icons.local_shipping_outlined, name, subtle))
                    .toList(),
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

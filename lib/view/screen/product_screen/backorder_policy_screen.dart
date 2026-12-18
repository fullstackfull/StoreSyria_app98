import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/backorder_policy_controller.dart';
import '../../../core/model/backorder_policy_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `INV-006(b)` — THE BACKORDER POLICY: which of a store's products permit ordering beyond available
/// stock, and the promised-restock date each one carries.
/// =================================================================================================
///
/// The merchant web panel has shown this since `INV-006`; this is its admin-app twin, reading
/// `api/admin/backorder-policy`. The server's `BackorderPromises` reader plus the store's own product
/// rows are the authority — the SAME source the web screen renders — so the two surfaces cannot
/// disagree. This screen DISPLAYS; it computes nothing and there is NO MONEY to show, because a
/// backorder choice is a permission and a promised date is a calendar fact, not a figure.
///
/// IT STATES THE STORE DEFAULT, IN WORDS. A product left at the strict default (`not_allow`) is not a
/// backorder product and is not listed; the banner says what a new product lands on, so a merchant
/// reading a short list is not left to wonder whether the rest refuse or were simply never set.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class BackorderPolicyScreen extends StatefulWidget {
  const BackorderPolicyScreen({super.key});

  @override
  State<BackorderPolicyScreen> createState() => _BackorderPolicyScreenState();
}

class _BackorderPolicyScreenState extends State<BackorderPolicyScreen> {
  final BackorderPolicyController _controller = Get.put(BackorderPolicyController());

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
          child: Text('backorder_policy_title'.tr, key: const Key('backorder-policy-title')),
        ),
      ),
      body: Obx(() {
        final BackorderPolicyPage page = _controller.page.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('backorder-policy-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no backorders".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('backorder-policy-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, page, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, BackorderPolicyPage page, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('backorder-policy-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _defaultBanner(page, isDark, primaryText, accent),
          const SizedBox(height: 16),
          if (page.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('backorder-policy-empty'),
                message: 'backorder_policy_empty'.tr,
                icon: Icons.inventory_2_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(page, primaryText),
            const SizedBox(height: 8),
            ...page.products.map((row) => _productRow(context, row, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// The plain statement of the store default, above the list. Always shown — the honest frame for a
  /// list that holds only the products a merchant has explicitly opened to backorders.
  Widget _defaultBanner(BackorderPolicyPage page, bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    return Container(
      key: const Key('backorder-policy-default-banner'),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'backorder_policy_default_label'.tr,
                  style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  page.storeDefaultLabel,
                  key: const Key('backorder-policy-default-value'),
                  style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(BackorderPolicyPage page, Color primaryText) {
    return Text(
      '${page.total} ${'backorder_policy_items'.tr}',
      key: const Key('backorder-policy-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _productRow(BuildContext context, BackorderProduct row, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              row.stockOrderStatus == 'allow'
                  ? Icons.all_inclusive_outlined
                  : Icons.notifications_active_outlined,
              color: accent,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    row.name,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          row.choiceLabel,
                          style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  if (row.hasPromisedDate) ...<Widget>[
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Icon(Icons.event_outlined, color: subtle, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${'backorder_policy_promised'.tr} ${row.promisedDate}',
                          style: TextStyle(color: subtle, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

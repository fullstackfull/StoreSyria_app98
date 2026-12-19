import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/price_explanation_controller.dart';
import '../../../core/model/price_explanation_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `PRICE-006` — "EXPLAIN HOW THIS PRICE WAS CALCULATED", ON A PHONE.
/// =================================================================================================
///
/// The merchant web panel has shown this breakdown since `PRICE-006`; this is its admin-app twin,
/// reading `api/admin/product-price-explanation`. The server's `PriceExplanation` engine is the
/// authority on both the charge and the breakdown — the SAME engine the web preview renders and the
/// SAME one the checkout charges — so the three cannot disagree. This screen DISPLAYS; it computes
/// no figure and reconciles nothing. The amounts ARE shown, because a price breakdown with the money
/// removed explains nothing; that is the one way this screen differs from the return and status ones.
///
/// THE RECONCILIATION FLAG IS THE SERVER'S AND IS OBEYED. When the server reports the breakdown does
/// not add up to the charge it sends `reconciled: false` and a named residual; this screen then shows
/// a warning and does not present the breakdown as the reason for the price. It never hides the
/// residual — the server signs and labels it precisely so a merchant can see the gap.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class PriceExplanationScreen extends StatefulWidget {
  /// The product whose price is being explained. Passed from the product detail screen so there is
  /// no second list to keep in step; the server authorises it from the id and the principal.
  final int productId;

  final String productName;

  const PriceExplanationScreen({
    super.key,
    required this.productId,
    this.productName = '',
  });

  @override
  State<PriceExplanationScreen> createState() => _PriceExplanationScreenState();
}

class _PriceExplanationScreenState extends State<PriceExplanationScreen> {
  late final String _tag = widget.productId.toString();

  late final PriceExplanationController controller = Get.put(
    PriceExplanationController(productId: widget.productId),
    tag: _tag,
  );

  @override
  void dispose() {
    Get.delete<PriceExplanationController>(tag: _tag);
    super.dispose();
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
        // shared `simpleAppBar`, so a screen-reader user can jump to it with the next-heading gesture.
        title: Semantics(
          header: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'price_explanation_title'.tr,
                key: const Key('price-explanation-title'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              if (widget.productName.trim().isNotEmpty)
                Text(
                  widget.productName,
                  style: TextStyle(fontSize: 12, color: primaryText.withValues(alpha: 0.7)),
                ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value && !controller.result.value.readable) {
            return Center(
              key: const Key('price-explanation-loading'),
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            );
          }

          if (controller.errorMessage.value.isNotEmpty && !controller.result.value.readable) {
            // The read failed or was refused — the server's own sentence with a retry, never a
            // falsely calm empty breakdown. `ErrorState` announces itself to a screen reader.
            return ErrorState(
              key: const Key('price-explanation-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final PriceExplanationResult result = controller.result.value;

          if (!result.readable || !result.explanation.hasCharge) {
            // Readable but the engine could not price the line (a refused foreign product priced at
            // the contractual floor, a price-list engine that returned nothing). Say so plainly.
            return EmptyState(
              key: const Key('price-explanation-unavailable'),
              message: 'price_explanation_unavailable'.tr,
              icon: Icons.receipt_long_outlined,
            );
          }

          return _body(context, result, isDark, primaryText, accent);
        }),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    PriceExplanationResult result,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    final PriceExplanation ex = result.explanation;
    final Color cardColor = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color muted = primaryText.withValues(alpha: 0.7);

    return RefreshIndicator(
      onRefresh: () async => controller.load(),
      child: ListView(
        key: const Key('price-explanation-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _chargeCard(ex, cardColor, primaryText, muted, accent),
          const SizedBox(height: 16),
          if (!ex.reconciled) ...<Widget>[
            _reconciliationWarning(primaryText),
            const SizedBox(height: 16),
          ],
          _sectionHeading('price_explanation_components'.tr, primaryText),
          const SizedBox(height: 8),
          ...ex.components.map((c) => _componentRow(c, cardColor, primaryText, muted)),
          const SizedBox(height: 8),
          _totalRow(ex, cardColor, primaryText, accent),
          if (result.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            _sectionHeading('price_explanation_notes'.tr, primaryText),
            const SizedBox(height: 8),
            ...result.notes.map((n) => _noteRow(n, cardColor, muted)),
          ],
        ],
      ),
    );
  }

  Widget _chargeCard(
    PriceExplanation ex,
    Color cardColor,
    Color primaryText,
    Color muted,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'price_explanation_charged'.tr,
            style: TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            _money(ex.unitCharged),
            key: const Key('price-explanation-unit-charged'),
            style: TextStyle(color: primaryText, fontSize: 26, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text('price_explanation_unit'.tr, style: TextStyle(color: muted, fontSize: 12)),
          const Divider(height: 24),
          _factRow('price_explanation_engine'.tr, ex.engineLabel, primaryText, muted),
          const SizedBox(height: 6),
          _factRow('price_explanation_qty'.tr, '${ex.qty}', primaryText, muted),
          const SizedBox(height: 6),
          _factRow('price_explanation_line'.tr, _money(ex.lineCharged), primaryText, muted),
        ],
      ),
    );
  }

  Widget _factRow(String label, String value, Color primaryText, Color muted) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(child: Text(label, style: TextStyle(color: muted, fontSize: 13))),
        const SizedBox(width: 12),
        Text(value, style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _reconciliationWarning(Color primaryText) {
    return Container(
      key: const Key('price-explanation-not-reconciled'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFB54708).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFB54708).withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFB54708), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'price_explanation_not_reconciled'.tr,
              style: TextStyle(color: primaryText, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _componentRow(PriceComponent c, Color cardColor, Color primaryText, Color muted) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(10),
          border: c.isUnexplained
              ? Border.all(color: const Color(0xFFB54708).withValues(alpha: 0.4))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    c.label,
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _money(c.amount),
                  style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            if (c.detail.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(c.detail, style: TextStyle(color: muted, fontSize: 12, height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _totalRow(PriceExplanation ex, Color cardColor, Color primaryText, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            'price_explanation_total'.tr,
            style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
          ),
          Text(
            _money(ex.componentsTotal),
            key: const Key('price-explanation-components-total'),
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _noteRow(PriceNote n, Color cardColor, Color muted) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(Icons.info_outline, size: 15, color: muted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(n.text, style: TextStyle(color: muted, fontSize: 12.5, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(String text, Color primaryText) {
    return Text(
      text,
      style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
    );
  }

  /// The server's own figure, shown to two places. No currency symbol travels on this door, so none
  /// is invented; a null charge is shown as a dash rather than a confident zero.
  String _money(double? value) => value == null ? '—' : value.toStringAsFixed(2);
}

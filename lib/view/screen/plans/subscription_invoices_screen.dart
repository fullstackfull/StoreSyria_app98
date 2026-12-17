import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/saas_controller/subscription_invoice_controller.dart';
import '../../../core/model/subscription_invoice.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `SAAS-001` — THE SUBSCRIPTION INVOICES: the immutable record of every settled plan payment.
/// =================================================================================================
///
/// The merchant web billing screen has listed these since `SAAS-001`; this is its admin-app twin,
/// reading `api/admin/subscription-invoices`. The server's `SubscriptionInvoices` repository is the
/// authority — the SAME record the web screen reads — so the two surfaces cannot disagree about a
/// document a merchant may file with an authority. This screen DISPLAYS; it computes nothing. Money
/// is quoted exactly as the server sent it (a two-place string), never re-parsed, because an invoice
/// is a statement.
///
/// TAPPING A ROW OPENS IT IN FULL via `api/admin/subscription-invoice?number=` — the issuer identity,
/// the merchant snapshot and the tax treatment the list row omits — in a bottom sheet.
///
/// THE ACCOUNT IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this
/// screen sends no owner id. RTL/LTR is the app's `Directionality`; light/dark read from
/// `Theme.of(context).brightness`.
class SubscriptionInvoicesScreen extends StatefulWidget {
  const SubscriptionInvoicesScreen({super.key});

  @override
  State<SubscriptionInvoicesScreen> createState() => _SubscriptionInvoicesScreenState();
}

class _SubscriptionInvoicesScreenState extends State<SubscriptionInvoicesScreen> {
  final SubscriptionInvoiceController _controller = Get.put(SubscriptionInvoiceController());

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
        // `Semantics(header: true)` because this screen draws its own Material AppBar; pinned by
        // `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('subscription_invoices_title'.tr, key: const Key('subscription-invoices-title')),
        ),
      ),
      body: Obx(() {
        final SubscriptionInvoiceList list = _controller.invoices.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('subscription-invoices-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no invoices".
          return ErrorState(
            key: const Key('subscription-invoices-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, list, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(
    BuildContext context,
    SubscriptionInvoiceList list,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('subscription-invoices-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (list.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('subscription-invoices-empty'),
                message: 'subscription_invoices_empty'.tr,
                icon: Icons.receipt_long_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(list, primaryText),
            const SizedBox(height: 8),
            ...list.invoices.map((row) => _invoiceRow(context, row, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  Widget _totalLine(SubscriptionInvoiceList list, Color primaryText) {
    return Text(
      '${list.total} ${'subscription_invoices_count'.tr}',
      key: const Key('subscription-invoices-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _invoiceRow(
    BuildContext context,
    SubscriptionInvoice row,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openInvoice(context, row.number, isDark, primaryText, accent),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF18263F) : Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.receipt_long_outlined, color: accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      row.number,
                      style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      row.planName,
                      style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 12),
                    ),
                    if (row.issuedAt.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        row.issuedAt,
                        style: TextStyle(color: primaryText.withValues(alpha: 0.5), fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${row.netAmount} ${row.currencyCode}',
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  if (row.hasDiscount) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      '${'subscription_invoice_discount'.tr}: ${row.discountAmount}',
                      style: TextStyle(color: accent, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openInvoice(
    BuildContext context,
    String number,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    _controller.openInvoice(number);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? const Color(0xFF18263F) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      isScrollControlled: true,
      builder: (sheetContext) {
        return Obx(() {
          if (_controller.isLoadingDetail.value) {
            return SizedBox(
              height: 220,
              child: Center(
                key: const Key('subscription-invoice-detail-loading'),
                child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(accent)),
              ),
            );
          }

          if (_controller.detailError.value.isNotEmpty) {
            return SizedBox(
              height: 220,
              child: ErrorState(
                key: const Key('subscription-invoice-detail-failed'),
                message: _controller.detailError.value,
                onRetry: () => _controller.openInvoice(number),
              ),
            );
          }

          final SubscriptionInvoice? invoice = _controller.selected.value;
          if (invoice == null) {
            return const SizedBox(height: 120);
          }

          return _detailSheet(invoice, isDark, primaryText, accent);
        });
      },
    );
  }

  Widget _detailSheet(SubscriptionInvoice invoice, bool isDark, Color primaryText, Color accent) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          key: const Key('subscription-invoice-detail'),
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                invoice.number,
                style: TextStyle(color: primaryText, fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              invoice.issuerName,
              style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 13),
            ),
            const SizedBox(height: 16),
            _line('subscription_invoice_plan'.tr, invoice.planName, primaryText),
            _line('subscription_invoice_period'.tr, _period(invoice), primaryText),
            _line('subscription_invoice_gross'.tr, '${invoice.grossAmount} ${invoice.currencyCode}', primaryText),
            if (invoice.hasDiscount)
              _line('subscription_invoice_discount'.tr, '${invoice.discountAmount} ${invoice.currencyCode}', primaryText),
            if (invoice.hasCoupon) _line('subscription_invoice_coupon'.tr, invoice.couponCode, primaryText),
            _line('subscription_invoice_net'.tr, '${invoice.netAmount} ${invoice.currencyCode}', primaryText, accent: accent),
            if (invoice.paymentType.isNotEmpty)
              _line('subscription_invoice_payment'.tr, invoice.paymentType, primaryText),
            if (invoice.taxNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                invoice.taxNote,
                style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 12, height: 1.4),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, Color primaryText, {Color? accent}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: accent ?? primaryText,
              fontSize: 14,
              fontWeight: accent == null ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _period(SubscriptionInvoice invoice) {
    if (invoice.periodStart.isEmpty && invoice.periodEnd.isEmpty) {
      return '—';
    }
    return '${invoice.periodStart} → ${invoice.periodEnd}';
  }
}

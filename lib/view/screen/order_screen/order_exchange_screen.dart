import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/order_controller.dart';
import '../../../core/model/order_detail_model.dart';
import '../../../core/model/order_exchange.dart';
import '../../../utils/colors.dart';
import '../../../utils/store_syria_brand.dart';
import '../../new_widgets/app_txt_field.dart';
import '../../widget/common_button.dart';
import '../../widget/common_snak_bar_widget.dart';

/// `RET-003` / `RET-004` — THE EXCHANGE SCREEN: SEE WHAT HAS BEEN EXCHANGED, AND RECORD ONE.
/// =================================================================================================
///
/// A merchant serving a return across a counter picks a RETURNED line, quotes the price of the item
/// going out in its place, and records the exchange. The screen reads the order's exchange position
/// from `api/admin/order-exchanges` and records through `api/admin/order-exchange` — the
/// `OrderExchange` engine owns the refund entitlement, the difference, the settlement and every
/// refusal, so this screen computes no money and decides no eligibility. It stops a submit only for
/// what a request plainly cannot carry (no line chosen, no quoted price); everything else is the
/// server's sentence, shown verbatim.
///
/// THE RETURNED LINES COME FROM THE ORDER DETAIL, not from a second fetch: the detail payload already
/// carries each line's `productReturn` flag, and the engine refuses a line that was not returned —
/// so the picker is pre-filtered to returned lines as an affordance, and the server is still the
/// authority. `productId`/`variantId` are sent as the order's own line carries them.
///
/// THE REPLACEMENT-VARIANT PICKER IS PARKED (`O3`). There is deliberately NO screen to choose a
/// replacement product or variant: exposing or fencing that limb is the owner's money-path decision.
/// A recorded exchange here keeps the returned item's own product as the replacement unless the
/// owner later opens that limb; the transport already carries it (`ExchangeRecordRequest`).
///
/// RTL/LTR is the app's own `Directionality` (GetX drives it from the locale); light and dark read
/// from `Theme.of(context).brightness`, the posture every other order screen takes.
class OrderExchangeScreen extends StatefulWidget {
  const OrderExchangeScreen({
    super.key,
    required this.orderId,
    required this.lines,
  });

  final int orderId;

  /// The order's product lines, as the detail payload carried them. Filtered to returned lines here.
  final List<Product> lines;

  @override
  State<OrderExchangeScreen> createState() => _OrderExchangeScreenState();
}

class _OrderExchangeScreenState extends State<OrderExchangeScreen> {
  final OrderController _orders = Get.find<OrderController>();
  final TextEditingController _price = TextEditingController();
  final TextEditingController _shipping = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  /// The returned line the merchant has chosen to exchange, by its position in [_returnedLines].
  int? _chosen;

  late final List<Product> _returnedLines = widget.lines
      .where((Product p) => p.productReturn == true)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    // After the first frame so the toast on a refused load has a context to show in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _orders.loadOrderExchanges(widget.orderId);
    });
  }

  @override
  void dispose() {
    _price.dispose();
    _shipping.dispose();
    _notes.dispose();
    super.dispose();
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
        // shared `simpleAppBar` (whose title is already a heading), so the screen's name is reachable
        // by the next-heading gesture. Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('exchanges'.tr, key: const Key('exchange-screen-title')),
        ),
      ),
      body: Obx(() {
        if (_orders.isLoadingExchanges.value && _orders.exchangePosition.value == null) {
          return Center(
            key: const Key('exchange-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue,
              ),
            ),
          );
        }

        final ExchangePosition? position = _orders.exchangePosition.value;

        if (position == null) {
          return _centeredNote('exchanges_failed'.tr, 'exchange-unavailable', isDark);
        }

        if (!position.available) {
          return _centeredNote(
            'exchange_not_available'.tr,
            'exchange-feature-off',
            isDark,
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _recordedSection(position, isDark, primaryText),
            const SizedBox(height: 20),
            _recordSection(position, isDark, primaryText),
          ],
        );
      }),
    );
  }

  // ============================================================================
  //  EXISTING EXCHANGES
  // ============================================================================

  Widget _recordedSection(ExchangePosition position, bool isDark, Color primaryText) {
    final Color secondary = isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C);

    return Column(
      key: const Key('exchange-recorded-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'exchanges_recorded'.tr,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: primaryText),
        ),
        const SizedBox(height: 10),
        if (!position.hasAny)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'exchanges_none_yet'.tr,
              key: const Key('exchange-none-yet'),
              style: TextStyle(fontSize: 14, color: secondary),
            ),
          )
        else
          ...position.exchanges.map((ExchangeRecord e) => _exchangeCard(e, isDark, primaryText, secondary)),
      ],
    );
  }

  Widget _exchangeCard(ExchangeRecord e, bool isDark, Color primaryText, Color secondary) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color border = isDark ? const Color(0xFF2E4266) : AppColor.cBorder;

    // The direction is the server's verdict; the figure is shown unsigned because the direction
    // word already says who owes whom. See ExchangeRecord.isRefund.
    final String amount = _unsigned(e.difference);
    final Color amountColor = e.isRefund
        ? (isDark ? const Color(0xFFF6A6A6) : const Color(0xFFB3261E))
        : e.isCollection
            ? (isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue)
            : secondary;

    return Container(
      key: Key('exchange-card-${e.exchangeId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  e.directionLabel,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: primaryText),
                ),
              ),
              Text(
                e.direction == ExchangeDirection.even ? _unsigned('0.00') : _withCurrency(amount, e.currencyCode),
                key: Key('exchange-difference-${e.exchangeId}'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: amountColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${'exchange_units'.tr}: ${e.units}',
            style: TextStyle(fontSize: 13, color: secondary),
          ),
          const SizedBox(height: 2),
          Text(
            '${'exchange_replacement_price'.tr}: ${_withCurrency(e.replacementPrice, e.currencyCode)}',
            style: TextStyle(fontSize: 13, color: secondary),
          ),
          const SizedBox(height: 2),
          Text(
            '${'exchange_settlement'.tr}: ${e.settlementLabel}',
            key: Key('exchange-settlement-${e.exchangeId}'),
            style: TextStyle(fontSize: 13, color: secondary),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  //  RECORD A NEW EXCHANGE
  // ============================================================================

  Widget _recordSection(ExchangePosition position, bool isDark, Color primaryText) {
    final Color secondary = isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C);

    if (!position.mayWrite) {
      // The server said this caller may not record one; offer no form it would refuse.
      return _note('exchange_cannot_record'.tr, 'exchange-readonly', secondary);
    }

    if (_returnedLines.isEmpty) {
      // Nothing was returned, so there is nothing to exchange. The engine would refuse every line.
      return _note('exchange_no_returned_lines'.tr, 'exchange-no-returned-lines', secondary);
    }

    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color border = isDark ? const Color(0xFF2E4266) : AppColor.cBorder;

    return Container(
      key: const Key('exchange-record-section'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'exchange_record_title'.tr,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: primaryText),
          ),
          const SizedBox(height: 12),
          _label('exchange_returned_line'.tr, secondary),
          const SizedBox(height: 6),
          ..._returnedLines.asMap().entries.map(
                (MapEntry<int, Product> entry) =>
                    _lineOption(entry.key, entry.value, isDark, primaryText, secondary),
              ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _price,
            title: 'exchange_replacement_price'.tr,
            hint: 'exchange_replacement_price_hint'.tr,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 6),
          Text(
            'exchange_replacement_price_help'.tr,
            style: TextStyle(fontSize: 12, color: secondary),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _shipping,
            title: 'exchange_replacement_shipping'.tr,
            hint: 'exchange_replacement_shipping_hint'.tr,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _notes,
            title: 'exchange_notes'.tr,
            hint: 'exchange_notes_hint'.tr,
            maxLines: 3,
          ),
          const SizedBox(height: 18),
          Obx(
            () => CommonButton(
              key: const Key('exchange-submit'),
              title: 'exchange_record_button'.tr,
              isLoading: _orders.isRecordingExchange.value,
              btnColor: AppColor.themeNavyBlueColor,
              onPressed: _orders.isRecordingExchange.value ? null : _submit,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'exchange_server_decides'.tr,
            style: TextStyle(fontSize: 12, color: secondary),
          ),
        ],
      ),
    );
  }

  Widget _lineOption(int index, Product line, bool isDark, Color primaryText, Color secondary) {
    final bool selected = _chosen == index;
    final Color selectedBg = isDark
        ? StoreSyriaBrand.blue.withValues(alpha: .20)
        : StoreSyriaBrand.blue.withValues(alpha: .08);

    return InkWell(
      key: Key('exchange-line-$index'),
      onTap: () => setState(() => _chosen = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? selectedBg : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? (isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue)
                : (isDark ? const Color(0xFF2E4266) : AppColor.cBorder),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: selected
                  ? (isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue)
                  : secondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    (line.name ?? '').trim().isEmpty ? 'exchange_line'.tr : line.name!.trim(),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: primaryText),
                  ),
                  if ((line.variantName ?? '').trim().isNotEmpty)
                    Text(
                      line.variantName!.trim(),
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  //  SUBMIT
  // ============================================================================

  Future<void> _submit() async {
    final int? chosen = _chosen;

    if (chosen == null) {
      // A request with no line cannot possibly succeed; say so without a round trip.
      commonToast(type: AppSnackBarType.error, 'exchange_choose_a_line'.tr);
      return;
    }

    final String price = _price.text.trim();
    if (price.isEmpty) {
      commonToast(type: AppSnackBarType.error, 'exchange_quote_a_price'.tr);
      return;
    }

    final Product line = _returnedLines[chosen];
    final int productId = int.tryParse((line.productId ?? '').trim()) ?? 0;
    final int variantId = int.tryParse((line.variantId ?? '').trim()) ?? 0;

    if (productId <= 0) {
      commonToast(type: AppSnackBarType.error, 'exchange_line_unreadable'.tr);
      return;
    }

    final ExchangeRecord? recorded = await _orders.recordOrderExchange(
      ExchangeRecordRequest(
        orderId: widget.orderId,
        productId: productId,
        replacementPrice: price,
        variantId: variantId > 0 ? variantId : null,
        replacementShippingCharge: _shipping.text.trim().isEmpty ? null : _shipping.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      ),
    );

    if (recorded != null && mounted) {
      // Clear the form for the next one; the list has already refreshed in the controller.
      setState(() {
        _chosen = null;
        _price.clear();
        _shipping.clear();
        _notes.clear();
      });
    }
  }

  // ============================================================================
  //  SMALL PARTS
  // ============================================================================

  Widget _label(String text, Color color) => Text(
        text,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
      );

  Widget _note(String text, String key, Color color) => Padding(
        key: Key(key),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(text, style: TextStyle(fontSize: 14, color: color)),
      );

  Widget _centeredNote(String text, String key, bool isDark) => Center(
        key: Key(key),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: isDark ? const Color(0xFFA9B8D0) : const Color(0xFF66728C),
            ),
          ),
        ),
      );

  /// A money string without its sign — the direction word carries the meaning. A string operation,
  /// never a parse, so the server's fixed-point figure is preserved exactly.
  String _unsigned(String money) => money.startsWith('-') ? money.substring(1) : money;

  /// The figure with its currency code appended when the row carries one; the bare figure otherwise.
  String _withCurrency(String money, String? currency) {
    final String amount = _unsigned(money);
    final String code = (currency ?? '').trim();
    return code.isEmpty ? amount : '$amount $code';
  }
}

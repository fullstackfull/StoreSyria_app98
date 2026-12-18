import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/controller/product_controller/price_list_controller.dart';
import '../../../core/controller/product_controller/store_market_controller.dart';
import '../../../core/model/price_list_model.dart';
import '../../../core/model/product_model.dart';
import '../../../core/model/store_market_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../new_widgets/product_picker_bottom_sheet.dart';
import '../../widget/error_empty_state.dart';

/// `PRICE-002(b)` READ + `PRICE-002` WRITE — THE STORE'S CONFIGURED PRICE LISTS: per-product base
/// prices, each optionally targeted at a customer segment and a market, with a priority and an active
/// flag — now with create, re-price and remove from the phone.
/// =================================================================================================
///
/// The merchant web panel has shown this since `PRICE-002`; this is its admin-app twin, reading
/// `api/admin/price-lists` and writing through `POST api/admin/price-lists`,
/// `POST api/admin/price-lists/{priceList}` and `DELETE api/admin/price-lists/{priceList}`. The
/// server's `PriceListDirectory` is the authority for both halves — the SAME create/update/delete the
/// web `PriceListController` calls — so the two surfaces cannot disagree and no pricing rule is
/// invented here. This screen computes NO money: the `unit_price` it shows is the string the server
/// already trimmed, rendered verbatim, and the price it sends is the merchant's own typed value that
/// the server rounds to 2 dp and stores.
///
/// WHAT THE APP CAN AND CANNOT SET. Create chooses a product (the shared product picker) and may
/// target a market (the store's markets); re-price changes the price, market, priority and active
/// flag of an existing row — exactly the fields the web `update()` itself changes, never the product
/// or segment. CUSTOMER-SEGMENT TARGETING STAYS ON THE WEB: the admin API exposes no segment
/// catalogue, so a row created here applies to every customer. That is a narrower create than the web
/// screen, stated plainly rather than faked.
///
/// IT NAMES "EVERY" IN WORDS. A row with no segment applies to every customer and a row with no market
/// applies in every market; the screen prints the word rather than a blank, so a merchant is never
/// left wondering whether a cell is "all" or "missing".
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// Every refusal is HTTP 200 + `status: 0`, never a 401, and its sentence is shown in a snackbar.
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
        actions: <Widget>[
          IconButton(
            key: const Key('price-lists-add'),
            tooltip: 'price_lists_add'.tr,
            icon: const Icon(Icons.add),
            onPressed: () => _openForm(context, isDark: isDark),
          ),
        ],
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
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TextButton.icon(
                  key: Key('price-lists-edit-${row.id}'),
                  onPressed: () => _openForm(context, isDark: isDark, existing: row),
                  icon: Icon(Icons.edit_outlined, size: 16, color: accent),
                  label: Text('price_lists_edit'.tr, style: TextStyle(color: accent, fontSize: 12)),
                ),
                TextButton.icon(
                  key: Key('price-lists-remove-${row.id}'),
                  onPressed: () => _confirmRemove(context, row, isDark),
                  icon: const Icon(Icons.delete_outline, size: 16, color: Color(0xFFD64545)),
                  label: Text(
                    'price_lists_remove'.tr,
                    style: const TextStyle(color: Color(0xFFD64545), fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The confirm-then-remove dialog, then the controller's delete; the snackbar carries the server's
  /// own sentence (success or refusal), never a client-side guess.
  Future<void> _confirmRemove(BuildContext context, PriceListRow row, bool isDark) async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            key: const Key('price-lists-remove-dialog'),
            title: Text('price_lists_remove'.tr),
            content: Text(
              'price_lists_remove_confirm'.trParams(<String, String>{
                'name': row.productName.isNotEmpty ? row.productName : 'price_lists_unknown_product'.tr,
              }),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text('cancel'.tr),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text('price_lists_remove'.tr, style: const TextStyle(color: Color(0xFFD64545))),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    final bool ok = await _controller.deletePrice(id: row.id);
    _flash(ok);
  }

  /// Open the create/edit sheet. With [existing] null it creates; otherwise it re-prices that row.
  Future<void> _openForm(BuildContext context, {required bool isDark, PriceListRow? existing}) async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PriceForm(controller: _controller, isDark: isDark, existing: existing),
    );

    if (saved == true) {
      _flash(true);
    }
  }

  /// Show the controller's last write message as a snackbar, coloured by whether the write succeeded.
  void _flash(bool ok) {
    final String message = _controller.writeMessage.value;
    if (message.isEmpty) {
      return;
    }
    Get.snackbar(
      ok ? 'price_lists_saved_title'.tr : 'price_lists_failed_title'.tr,
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: ok ? const Color(0xFF1E7F4F) : const Color(0xFFD64545),
      colorText: Colors.white,
      margin: const EdgeInsets.all(12),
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

/// The create / re-price bottom sheet. With [existing] null it creates a new row (and shows the
/// product picker); otherwise it re-prices that row (the product is fixed and shown read-only, exactly
/// as the web `update()` cannot change the product). Customer-segment targeting is not offered — the
/// admin API exposes no segment catalogue — so a created row applies to every customer.
class _PriceForm extends StatefulWidget {
  const _PriceForm({required this.controller, required this.isDark, this.existing});

  final PriceListController controller;
  final bool isDark;
  final PriceListRow? existing;

  @override
  State<_PriceForm> createState() => _PriceFormState();
}

class _PriceFormState extends State<_PriceForm> {
  final StoreMarketController _markets = Get.put(StoreMarketController(), tag: 'price-list-markets');

  final TextEditingController _price = TextEditingController();
  final TextEditingController _priority = TextEditingController();

  /// The product chosen for a NEW row: id and name. Null on an edit (the product is fixed).
  int? _productId;
  String _productName = '';

  /// The selected market id, or null for "every market".
  int? _marketId;
  bool _isActive = true;
  String _localError = '';

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _markets.load();

    final PriceListRow? row = widget.existing;
    if (row != null) {
      _productId = row.productId;
      _productName = row.productName;
      _price.text = row.unitPrice;
      _priority.text = '${row.priority}';
      _marketId = row.marketId;
      _isActive = row.isActive;
    } else {
      _priority.text = '0';
    }
  }

  @override
  void dispose() {
    _price.dispose();
    _priority.dispose();
    // The market controller was `Get.put` under a tag for this sheet; drop it so a second open starts
    // fresh rather than reusing a disposed Rx.
    Get.delete<StoreMarketController>(tag: 'price-list-markets');
    super.dispose();
  }

  Future<void> _pickProduct() async {
    final ProductData? product = await ProductPickerBottomSheet.show(context);
    if (product != null && product.id != null) {
      setState(() {
        _productId = product.id;
        _productName = product.name ?? '';
      });
    }
  }

  Future<void> _submit() async {
    final String priceText = _price.text.trim();
    final double? price = double.tryParse(priceText);

    if (!_isEdit && _productId == null) {
      setState(() => _localError = 'price_lists_product_required'.tr);
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _localError = 'price_lists_price_invalid'.tr);
      return;
    }
    setState(() => _localError = '');

    final int priority = int.tryParse(_priority.text.trim()) ?? 0;

    final bool ok = _isEdit
        ? await widget.controller.updatePrice(
            id: widget.existing!.id,
            unitPrice: priceText,
            marketId: _marketId,
            priority: priority,
            isActive: _isActive,
          )
        : await widget.controller.createPrice(
            productId: _productId!,
            unitPrice: priceText,
            marketId: _marketId,
            priority: priority,
            isActive: _isActive,
          );

    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      // The server refused (e.g. a foreign product/market, or no permission). Surface its sentence
      // in-sheet so the merchant can correct and retry without losing their input.
      setState(() => _localError = widget.controller.writeMessage.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final Color sheet = isDark ? const Color(0xFF18263F) : Colors.white;
    final Color text = isDark ? Colors.white : const Color(0xFF0F1A2E);
    final Color accent = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const Key('price-lists-form'),
        decoration: BoxDecoration(
          color: sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: text.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                _isEdit ? 'price_lists_edit'.tr : 'price_lists_add'.tr,
                style: TextStyle(color: text, fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),

              // PRODUCT — a picker for a new row, read-only for an edit (the web update cannot change it).
              Text('price_lists_product'.tr, style: TextStyle(color: text.withValues(alpha: 0.7), fontSize: 13)),
              const SizedBox(height: 6),
              _isEdit
                  ? Text(
                      _productName.isNotEmpty ? _productName : 'price_lists_unknown_product'.tr,
                      key: const Key('price-lists-form-product-fixed'),
                      style: TextStyle(color: text, fontSize: 15, fontWeight: FontWeight.w600),
                    )
                  : OutlinedButton.icon(
                      key: const Key('price-lists-form-product-pick'),
                      onPressed: _pickProduct,
                      icon: Icon(Icons.inventory_2_outlined, size: 18, color: accent),
                      label: Text(
                        _productName.isNotEmpty ? _productName : 'price_lists_choose_product'.tr,
                        style: TextStyle(color: text),
                      ),
                    ),
              const SizedBox(height: 14),

              // UNIT PRICE
              Text('price_lists_unit_price'.tr, style: TextStyle(color: text.withValues(alpha: 0.7), fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                key: const Key('price-lists-form-price'),
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                style: TextStyle(color: text),
                decoration: _fieldDecoration(isDark, accent, 'price_lists_unit_price'.tr),
              ),
              const SizedBox(height: 14),

              // MARKET — the store's markets plus "every market".
              Text('price_lists_market'.tr, style: TextStyle(color: text.withValues(alpha: 0.7), fontSize: 13)),
              const SizedBox(height: 6),
              Obx(() {
                final StoreMarketPage page = _markets.page.value;
                final List<DropdownMenuItem<int?>> items = <DropdownMenuItem<int?>>[
                  DropdownMenuItem<int?>(value: null, child: Text('price_lists_every_market'.tr)),
                  ...page.markets.map(
                    (StoreMarketRow m) => DropdownMenuItem<int?>(value: m.id, child: Text(m.name)),
                  ),
                ];
                // If the row's current market is not in the loaded list (inactive/foreign), keep it as
                // a value so the dropdown shows it rather than silently snapping to "every market".
                final bool known = _marketId == null || page.markets.any((m) => m.id == _marketId);
                if (!known) {
                  items.add(DropdownMenuItem<int?>(value: _marketId, child: Text('#$_marketId')));
                }
                return DropdownButtonFormField<int?>(
                  key: const Key('price-lists-form-market'),
                  initialValue: _marketId,
                  isExpanded: true,
                  dropdownColor: sheet,
                  style: TextStyle(color: text),
                  decoration: _fieldDecoration(isDark, accent, 'price_lists_market'.tr),
                  items: items,
                  onChanged: (int? v) => setState(() => _marketId = v),
                );
              }),
              const SizedBox(height: 14),

              // PRIORITY
              Text('price_lists_priority'.tr, style: TextStyle(color: text.withValues(alpha: 0.7), fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                key: const Key('price-lists-form-priority'),
                controller: _priority,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(color: text),
                decoration: _fieldDecoration(isDark, accent, 'price_lists_priority'.tr),
              ),
              const SizedBox(height: 8),

              // ACTIVE
              SwitchListTile(
                key: const Key('price-lists-form-active'),
                contentPadding: EdgeInsets.zero,
                title: Text('price_lists_active'.tr, style: TextStyle(color: text)),
                value: _isActive,
                activeThumbColor: accent,
                onChanged: (bool v) => setState(() => _isActive = v),
              ),

              if (_localError.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _localError,
                  key: const Key('price-lists-form-error'),
                  style: const TextStyle(color: Color(0xFFD64545), fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),

              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: Text('cancel'.tr),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Obx(
                      () => ElevatedButton(
                        key: const Key('price-lists-form-save'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: widget.controller.isSaving.value ? null : _submit,
                        child: widget.controller.isSaving.value
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text('save'.tr),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(bool isDark, Color accent, String hint) {
    final Color fill = isDark ? const Color(0xFF0F1A2E) : const Color(0xFFF5F7FA);
    return InputDecoration(
      filled: true,
      fillColor: fill,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }
}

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
/// `api/admin/backorder-policy` and WRITING the two `Edit Products`-gated doors beside it — the store
/// default and a product's promised date. The server's `BackorderPromises` reader/writer plus the
/// store's own product rows are the authority — the SAME source the web screen renders and writes — so
/// the two surfaces cannot disagree. This screen gathers input and DISPLAYS; it computes no business
/// rule and validates no bound the server owns (past, horizon, calendar day, ownership), and there is
/// NO MONEY to show, because a backorder choice is a permission and a promised date is a calendar fact.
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

  /// Flash the server's own sentence after a write, success or refusal, then let the reactive [page]
  /// repaint the list. The sentence is the server's — the same vocabulary the web screen prints — so
  /// a refusal is never dressed up as anything but what the one authority said.
  void _flash(bool ok) {
    if (!mounted) {
      return;
    }
    final String text = _controller.writeMessage.value;
    if (text.isEmpty) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: Key(ok ? 'backorder-policy-saved' : 'backorder-policy-save-failed'),
        content: Text(text),
        backgroundColor: ok ? const Color(0xFF1B7F4B) : const Color(0xFFB00020),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Open the store-default editor: a single choice among the server's own vocabulary. The server
  /// re-reads the choice through the one authority, so the screen adopts whatever it confirms.
  Future<void> _openDefaultEditor(BackorderPolicyPage page) async {
    final String? chosen = await showDialog<String>(
      context: context,
      builder: (_) => _ChoiceDialog(choices: page.choices, current: page.storeDefault),
    );
    if (chosen == null || chosen == page.storeDefault) {
      return;
    }
    final bool ok = await _controller.setDefault(chosen, 'backorder_policy_save_failed'.tr);
    _flash(ok);
  }

  /// Open the per-product promise editor: a date to promise, or clear it. An empty return clears the
  /// promise; the server validates the calendar day, the past/horizon bounds and the product's store.
  Future<void> _openPromiseEditor(BackorderProduct row) async {
    final _PromiseResult? result = await showDialog<_PromiseResult>(
      context: context,
      builder: (_) => _PromiseDialog(productName: row.name, current: row.promisedDate),
    );
    if (result == null) {
      return;
    }
    final bool ok = await _controller.promise(row.id, result.date, 'backorder_policy_save_failed'.tr);
    _flash(ok);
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
          // The default is editable only once the server has published its choice vocabulary; a
          // fail-closed empty page carries none, so there is nothing to choose among.
          if (page.readable && page.choices.isNotEmpty)
            Obx(() => TextButton(
                  key: const Key('backorder-policy-default-edit'),
                  onPressed: _controller.isSaving.value ? null : () => _openDefaultEditor(page),
                  child: Text('backorder_policy_edit_default'.tr, style: TextStyle(color: accent)),
                )),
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
            // The promise editor for this product. Disabled while a save is in flight so a merchant
            // cannot fire two writes at the same row.
            Obx(() => IconButton(
                  key: Key('backorder-policy-row-edit-${row.id}'),
                  tooltip: 'backorder_policy_edit_date'.tr,
                  icon: Icon(Icons.edit_calendar_outlined, color: accent, size: 20),
                  onPressed: _controller.isSaving.value ? null : () => _openPromiseEditor(row),
                )),
          ],
        ),
      ),
    );
  }
}

/// The store-default editor: one choice among the server's own published vocabulary. Returns the
/// chosen code, or null if cancelled. It offers ONLY the words the server sent, so the client can
/// never post a choice the server does not recognise.
class _ChoiceDialog extends StatefulWidget {
  const _ChoiceDialog({required this.choices, required this.current});

  final List<String> choices;
  final String current;

  @override
  State<_ChoiceDialog> createState() => _ChoiceDialogState();
}

class _ChoiceDialogState extends State<_ChoiceDialog> {
  late String _selected = widget.current;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('backorder-choice-dialog'),
      title: Text('backorder_policy_edit_default'.tr),
      content: RadioGroup<String>(
        groupValue: _selected,
        onChanged: (v) => setState(() => _selected = v ?? _selected),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: widget.choices
              .map((choice) => RadioListTile<String>(
                    key: Key('backorder-choice-option-$choice'),
                    value: choice,
                    title: Text(backorderChoiceLabel(choice)),
                  ))
              .toList(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('backorder-choice-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text('cancel'.tr),
        ),
        ElevatedButton(
          key: const Key('backorder-choice-save'),
          onPressed: () => Navigator.of(context).pop(_selected),
          child: Text('save'.tr),
        ),
      ],
    );
  }
}

/// What the promise dialog returns: a date to promise (empty string to clear). Null is "cancelled".
class _PromiseResult {
  const _PromiseResult(this.date);

  final String date;
}

/// The per-product promise editor: pick a future date to promise, or clear the existing one. The
/// client does no past/horizon validation — the server owns those bounds and names the refusal — so
/// this dialog only gathers a `Y-m-d` string or an empty clear.
class _PromiseDialog extends StatefulWidget {
  const _PromiseDialog({required this.productName, required this.current});

  final String productName;
  final String current;

  @override
  State<_PromiseDialog> createState() => _PromiseDialogState();
}

class _PromiseDialogState extends State<_PromiseDialog> {
  DateTime? _picked;

  @override
  void initState() {
    super.initState();
    _picked = _parse(widget.current);
  }

  /// A stored `Y-m-d` as a DateTime, or null. Loose parsing is fine here because the server re-reads
  /// and re-validates the string it is sent; this is only to pre-fill the picker.
  DateTime? _parse(String raw) {
    if (raw.isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw);
  }

  String _format(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _pick() async {
    final DateTime now = DateTime.now();
    final DateTime initial = _picked ?? now.add(const Duration(days: 7));
    final DateTime picked = initial.isBefore(now) ? now : initial;
    final DateTime? chosen = await showDatePicker(
      context: context,
      initialDate: picked,
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (chosen != null) {
      setState(() => _picked = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? picked = _picked;

    return AlertDialog(
      key: const Key('backorder-promise-dialog'),
      title: Text('backorder_policy_edit_date'.tr),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('backorder-promise-field'),
            onPressed: _pick,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(picked == null ? 'backorder_policy_pick_date'.tr : _format(picked)),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('backorder-promise-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text('cancel'.tr),
        ),
        // CLEAR posts an empty date, which the server reads as "remove the promise".
        TextButton(
          key: const Key('backorder-promise-clear'),
          onPressed: () => Navigator.of(context).pop(const _PromiseResult('')),
          child: Text('backorder_policy_clear_date'.tr),
        ),
        ElevatedButton(
          key: const Key('backorder-promise-save'),
          onPressed: picked == null
              ? null
              : () => Navigator.of(context).pop(_PromiseResult(_format(picked))),
          child: Text('save'.tr),
        ),
      ],
    );
  }
}

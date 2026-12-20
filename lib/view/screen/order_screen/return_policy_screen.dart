import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/return_policy_controller.dart';
import '../../../core/model/return_policy_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `RET-02` — THE RETURN WINDOW: the figure the storefront refund gate enforces, and the reasons it
/// can never bound.
/// =================================================================================================
///
/// Reached from the orders screen (an app-bar action). It reads `api/admin/return-policy` and writes
/// it through `POST api/admin/return-policy` — the admin-app twin of the web Refund-tab control
/// (`ReturnPolicySettingController::update`), onto the SAME `App\Services\ReturnWindowPolicy`
/// authority the storefront refund gate uses, so the app shows and sets exactly what a shopper's
/// return request is measured against.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - THE WRITE IS THE SERVER'S. The edit form posts a whole number of days; the server's own
///     `integer|min:0|max:365` validator decides it, and the body comes back read through the one
///     authority, so the screen adopts the figure the gate will enforce — never the posted value. A
///     refused write (not permitted, no store, out of range) prints the server's own sentence and
///     changes nothing on screen.
///   - THE CARVE-OUT IS THE SERVER'S, AND THE WRITE CANNOT REMOVE IT. The protected reasons are the
///     exact stored strings the storefront form posts; the server consults them before any window, so
///     setting the window to 0 still takes back defective, incorrect or misdescribed goods. The app
///     shows the real rights rather than a second copy that could drift.
///   - NO MONEY is shown or sent, because none travels. A return window is a number of days and a
///     policy.
///
/// It is a single record, not a list, so it owns a loading state and an error-with-retry and has no
/// empty state — there is nothing to be empty of (a window of 0 is a legitimate value). RTL/LTR is the
/// app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class ReturnPolicyScreen extends StatefulWidget {
  const ReturnPolicyScreen({super.key});

  @override
  State<ReturnPolicyScreen> createState() => _ReturnPolicyScreenState();
}

class _ReturnPolicyScreenState extends State<ReturnPolicyScreen> {
  // Instantiated directly (not via Get.put) so the policy is read fresh each open and cannot alias a
  // stale view from a previous visit.
  late final ReturnPolicyController _controller = ReturnPolicyController();

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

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
        // shared `simpleAppBar`. Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('return_policy_title'.tr, key: const Key('return-policy-title')),
        ),
      ),
      body: Obx(() {
        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('return-policy-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          // The read failed (or was refused) outright — an error with a retry, never a defaulted
          // window a merchant might act on. `ErrorState` announces itself to a screen reader.
          return ErrorState(
            key: const Key('return-policy-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, _controller.view.value, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, ReturnPolicyView view, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('return-policy-content'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _windowCard(view, isDark, primaryText, accent),
          const SizedBox(height: 16),
          _carveOutCard(view, isDark, primaryText, accent),
        ],
      ),
    );
  }

  Widget _windowCard(ReturnPolicyView view, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Container(
      key: const Key('return-policy-window-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'return_policy_window_heading'.tr,
            style: TextStyle(color: subtle, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                '${view.windowDays}',
                key: const Key('return-policy-window-days'),
                style: TextStyle(color: accent, fontSize: 34, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 6),
              Text(
                'return_policy_days'.tr,
                style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'return_policy_basis'.tr,
            style: TextStyle(color: subtle, fontSize: 13),
          ),
          if (view.isDefault) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('return-policy-default-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'return_policy_on_default'.trParams({'days': '${view.defaultWindowDays}'}),
                style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('return-policy-edit'),
              onPressed: () => _openEditor(view),
              icon: const Icon(Icons.edit_outlined, size: 18),
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent.withValues(alpha: 0.5)),
              ),
              label: Text('return_policy_edit'.tr),
            ),
          ),
        ],
      ),
    );
  }

  /// Open the edit dialog, then flash the server's own sentence (the `saved` confirmation or a
  /// refusal). The write goes through the controller; the screen adopts whatever the server read back.
  Future<void> _openEditor(ReturnPolicyView view) async {
    // The fallback is resolved to a literal `.tr` HERE, at the call site, and handed to the controller
    // as a plain String — so every `.tr` on this surface stays a literal, which the
    // `.tr`-on-non-literal census pins.
    final String saveFailed = 'return_policy_save_failed'.tr;

    final int? days = await showDialog<int>(
      context: context,
      builder: (_) => _EditWindowDialog(
        current: view.windowDays,
        maxDays: view.maxWindowDays,
      ),
    );

    if (days == null || !mounted) {
      return; // Cancelled, or the screen went away while the dialog was open.
    }

    final bool ok = await _controller.save(days, saveFailed);

    if (!mounted) {
      return;
    }

    final String message = _controller.writeMessage.value;
    if (message.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: Key(ok ? 'return-policy-saved' : 'return-policy-save-failed'),
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _carveOutCard(ReturnPolicyView view, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.7);

    return Container(
      key: const Key('return-policy-carveout-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'return_policy_protected_heading'.tr,
            style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'return_policy_protected_note'.tr,
            style: TextStyle(color: subtle, fontSize: 12),
          ),
          const SizedBox(height: 12),
          if (view.protectedReasons.isEmpty)
            Text(
              'return_policy_protected_none'.tr,
              style: TextStyle(color: subtle, fontSize: 13),
            )
          else
            ...view.protectedReasons.map((reason) => _protectedRow(reason, primaryText, accent)),
        ],
      ),
    );
  }

  Widget _protectedRow(String reason, Color primaryText, Color accent) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.verified_user_outlined, size: 18, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              reason,
              style: TextStyle(color: primaryText, fontSize: 13, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

/// The edit form: a whole number of days in `0..maxDays`, validated LOCALLY before the request so a
/// malformed figure never leaves the phone, and validated AGAIN by the server (which is the authority
/// — this is a convenience, not the control). Pops the chosen day-count, or null on cancel.
class _EditWindowDialog extends StatefulWidget {
  const _EditWindowDialog({required this.current, required this.maxDays});

  final int current;
  final int maxDays;

  @override
  State<_EditWindowDialog> createState() => _EditWindowDialogState();
}

class _EditWindowDialogState extends State<_EditWindowDialog> {
  late final TextEditingController _field = TextEditingController(text: '${widget.current}');
  String? _error;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    final String raw = _field.text.trim();
    final int? days = int.tryParse(raw);

    // `int.tryParse` rejects a decimal or non-numeric outright, matching the server's `integer` rule
    // rather than a lenient cast. 0 is legitimate (the delivery day itself); the ceiling is the
    // server's own `max_window_days`, carried on the view.
    if (days == null || days < 0 || days > widget.maxDays) {
      setState(() {
        _error = 'return_policy_invalid'.trParams({'max': '${widget.maxDays}'});
      });
      return;
    }

    Navigator.of(context).pop(days);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('return-policy-edit-dialog'),
      title: Text('return_policy_edit'.tr),
      content: TextField(
        key: const Key('return-policy-days-field'),
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'return_policy_field_label'.tr,
          errorText: _error,
          helperText: 'return_policy_range_hint'.trParams({'max': '${widget.maxDays}'}),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('return-policy-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text('cancel'.tr),
        ),
        ElevatedButton(
          key: const Key('return-policy-save'),
          onPressed: _submit,
          child: Text('save'.tr),
        ),
      ],
    );
  }
}

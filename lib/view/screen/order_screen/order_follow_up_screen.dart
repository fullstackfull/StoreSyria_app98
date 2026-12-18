import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/order_follow_up_controller.dart';
import '../../../core/model/order_follow_up_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `ORD-009` — THE "NEEDS FOLLOW-UP" CENTRE: every order waiting on the merchant, grouped by WHY.
/// =================================================================================================
///
/// Reached from the orders screen (an app-bar action). It reads `api/admin/order-follow-up` — the
/// admin-app twin of the web `OrderFollowUpController::index` screen, onto the SAME
/// `App\Support\Orders\OrderFollowUp::reasonsFor` authority, so the two surfaces cannot disagree.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - IT INVENTS NO RULE. No age threshold and no reading of the free-text payment column: the
///     reasons, their headings and their next steps all come from the server, which refuses both
///     fabrications. The screen shows the order's date and the merchant decides.
///   - THE GROUPS ARE THE SERVER'S URGENCY ORDER. `view.reasons` is the whole vocabulary, most urgent
///     first, so the layout does not hard-code the set or the order; an order appears under EVERY
///     reason it carries, never collapsed to the first.
///   - NO MONEY is shown, because none travels.
///
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class OrderFollowUpScreen extends StatefulWidget {
  const OrderFollowUpScreen({super.key});

  @override
  State<OrderFollowUpScreen> createState() => _OrderFollowUpScreenState();
}

class _OrderFollowUpScreenState extends State<OrderFollowUpScreen> {
  // Instantiated directly (not via Get.put) so the centre is rebuilt fresh each open and cannot
  // alias a stale list from a previous visit.
  late final OrderFollowUpController _controller = OrderFollowUpController();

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
          child: Text('order_follow_up_title'.tr, key: const Key('order-follow-up-title')),
        ),
      ),
      body: Obx(() {
        final FollowUpView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('order-follow-up-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          // The read failed (or was refused) outright — an error with a retry, never a falsely calm
          // "nothing is waiting". `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('order-follow-up-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, FollowUpView view, bool isDark, Color primaryText, Color accent) {
    if (view.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          key: const Key('order-follow-up-list'),
          children: <Widget>[
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.7,
              child: EmptyState(
                key: const Key('order-follow-up-empty'),
                message: 'order_follow_up_empty'.tr,
                icon: Icons.check_circle_outline,
              ),
            ),
          ],
        ),
      );
    }

    // One section per reason that has at least one order, in the server's urgency order.
    final sections = <Widget>[
      _note(primaryText),
      const SizedBox(height: 8),
    ];

    for (final String reason in view.reasons) {
      if (view.countFor(reason) == 0) {
        continue;
      }

      final List<FollowUpOrder> orders = view.orders
          .where((o) => o.reasons.any((r) => r.key == reason))
          .toList();

      if (orders.isEmpty) {
        continue;
      }

      final FollowUpReason? label = _reasonObject(orders.first, reason);

      sections.add(_groupHeader(reason, label, view.countFor(reason), primaryText, accent));
      sections.addAll(orders.map((o) => _orderCard(o, reason, label, isDark, primaryText, accent)));
      sections.add(const SizedBox(height: 10));
    }

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('order-follow-up-list'),
        padding: const EdgeInsets.all(16),
        children: sections,
      ),
    );
  }

  Widget _note(Color primaryText) {
    return Text(
      'order_follow_up_no_age_note'.tr,
      style: TextStyle(
        color: primaryText.withValues(alpha: 0.6),
        fontSize: 11,
        fontStyle: FontStyle.italic,
      ),
    );
  }

  Widget _groupHeader(String reason, FollowUpReason? label, int count, Color primaryText, Color accent) {
    return Padding(
      key: Key('order-follow-up-group-$reason'),
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label?.label ?? reason,
              style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(
    FollowUpOrder order,
    String reason,
    FollowUpReason? label,
    bool isDark,
    Color primaryText,
    Color accent,
  ) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: Key('order-follow-up-order-${order.id}-$reason'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${'order_follow_up_order'.tr} ${order.reference}',
              style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              // An absent date is an absence, never a guessed one.
              order.orderDate != null && order.orderDate!.isNotEmpty
                  ? order.orderDate!
                  : 'order_follow_up_no_date'.tr,
              style: TextStyle(color: subtle, fontSize: 12),
            ),
            if ((label?.guidance ?? '').isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                label!.guidance,
                style: TextStyle(color: primaryText.withValues(alpha: 0.85), fontSize: 13),
              ),
            ],
            // When the order carries more than one reason, name the others so the merchant sees the
            // whole picture rather than only the group they are reading.
            if (order.reasons.length > 1) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: order.reasons
                    .where((r) => r.key != reason)
                    .map((r) => _reasonChip(r, accent))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _reasonChip(FollowUpReason reason, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        reason.label,
        style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  FollowUpReason? _reasonObject(FollowUpOrder order, String key) {
    for (final FollowUpReason r in order.reasons) {
      if (r.key == key) {
        return r;
      }
    }
    return null;
  }
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/marketing_controller/recovery_queue_controller.dart';
import '../../../core/model/recovery_queue.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `MKT-007` — THE RECOVERY QUEUE: the abandoned baskets and unfinished payments worth recovering.
/// =================================================================================================
///
/// The merchant web panel has shown this queue since `MKT-007`; this is its admin-app twin, reading
/// `api/admin/recovery-queue`. The server's `MarketingRecoveryCandidate::forStore` reader is the
/// authority — the SAME reader the web screen renders — so the two surfaces cannot disagree. This
/// screen DISPLAYS; it computes nothing and there is no money to show, because the table has no
/// amount column: a candidate is an operational fact, not a figure.
///
/// IT SAYS NOTHING IS SENT, IN WORDS. Automatic promotional sending is off by owner decision and
/// there is no send control on this screen. A banner states that plainly above the list, so a
/// merchant reading a queue that never empties is not left to infer that these have been chased.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class RecoveryQueueScreen extends StatefulWidget {
  const RecoveryQueueScreen({super.key});

  @override
  State<RecoveryQueueScreen> createState() => _RecoveryQueueScreenState();
}

class _RecoveryQueueScreenState extends State<RecoveryQueueScreen> {
  final RecoveryQueueController _controller = Get.put(RecoveryQueueController());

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
          child: Text('recovery_queue_title'.tr, key: const Key('recovery-queue-title')),
        ),
      ),
      body: Obx(() {
        final RecoveryQueue queue = _controller.queue.value;

        if (_controller.isLoading.value && !_controller.hasAnything && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('recovery-queue-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasAnything) {
          // The read failed outright — an error with a retry, never a falsely calm "no baskets".
          // `ErrorState` announces itself to a screen reader (`liveRegion`).
          return ErrorState(
            key: const Key('recovery-queue-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, queue, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, RecoveryQueue queue, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('recovery-queue-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _sendingBanner(queue.sending, isDark, primaryText),
          const SizedBox(height: 16),
          if (queue.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(
                key: const Key('recovery-queue-empty'),
                message: 'recovery_queue_empty'.tr,
                icon: Icons.shopping_cart_outlined,
              ),
            )
          else ...<Widget>[
            _totalLine(queue, primaryText),
            const SizedBox(height: 8),
            ...queue.candidates.map((row) => _candidateRow(context, row, isDark, primaryText, accent)),
          ],
        ],
      ),
    );
  }

  /// The plain statement that nothing is sent, above the list. Always shown — the honest frame for a
  /// queue that never empties while automatic sending is off.
  Widget _sendingBanner(RecoverySending sending, bool isDark, Color primaryText) {
    final Color bannerColor = isDark ? const Color(0xFF2A2138) : const Color(0xFFFFF4E5);
    final Color border = isDark ? const Color(0xFF5A4A2E) : const Color(0xFFE0B870);

    return Container(
      key: const Key('recovery-queue-sending-banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bannerColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, color: primaryText.withValues(alpha: 0.8), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'recovery_queue_nothing_sent'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.9), fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalLine(RecoveryQueue queue, Color primaryText) {
    return Text(
      '${queue.total} ${'recovery_queue_items'.tr}',
      key: const Key('recovery-queue-total'),
      style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13, fontWeight: FontWeight.w500),
    );
  }

  Widget _candidateRow(BuildContext context, RecoveryCandidate row, bool isDark, Color primaryText, Color accent) {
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
              row.kind == 'incomplete_payment' ? Icons.payment_outlined : Icons.remove_shopping_cart_outlined,
              color: accent,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    row.kindLabel,
                    style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    row.isGuest
                        ? 'recovery_queue_guest'.tr
                        : '${'recovery_queue_customer'.tr} #${row.customerId}',
                    style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 12),
                  ),
                  if (row.heldReasonLabel.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        row.heldReasonLabel,
                        style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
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

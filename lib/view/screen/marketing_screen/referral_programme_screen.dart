import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/marketing_controller/referral_programme_controller.dart';
import '../../../core/model/referral_programme_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `MKT-005(a)` — THE FIRST-PARTY REFERRAL PROGRAMME: the rule the plan sets and a summary of what it
/// has done.
/// =================================================================================================
///
/// The merchant web panel has shown this since `MKT-005`; this is its admin-app twin, reading
/// `api/admin/referral-programme`. The server's `ReferralProgramme::summaryFor` is the authority — the
/// SAME source the web screen renders — so the two surfaces cannot disagree. The sibling of
/// `LoyaltyProgrammeScreen`.
///
/// READ ONLY, AND REPORT ONLY. The rule lives in the vendored `affiliate_settings`, which even the web
/// screen only reports, so this screen carries no write control. The two money figures shown — the
/// payout threshold and the total granted — are strings the server composed; the percentage is a rate.
/// Unlike the web screen this one shows NO per-reward ledger row: the door sends the summary only, so
/// a merchant reads the per-reward detail on the web. The percentage/threshold read a dash when no
/// rule is configured.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class ReferralProgrammeScreen extends StatefulWidget {
  const ReferralProgrammeScreen({super.key});

  @override
  State<ReferralProgrammeScreen> createState() => _ReferralProgrammeScreenState();
}

class _ReferralProgrammeScreenState extends State<ReferralProgrammeScreen> {
  final ReferralProgrammeController _controller = Get.put(ReferralProgrammeController());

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
        title: Semantics(
          header: true,
          child: Text('referral_programme_title'.tr, key: const Key('referral-programme-title')),
        ),
      ),
      body: Obx(() {
        final ReferralView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('referral-programme-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          // The read failed outright — an error with a retry, never a falsely calm "programme off".
          return ErrorState(
            key: const Key('referral-programme-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, ReferralView view, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('referral-programme-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _statusBanner(view, isDark, primaryText, accent),
          const SizedBox(height: 16),
          _ruleCard(view.rule, isDark, primaryText, accent),
          const SizedBox(height: 16),
          _summaryCard(view.summary, isDark, primaryText, accent),
        ],
      ),
    );
  }

  /// WHY the programme is (or is not) live, in words — so a merchant does not read an off programme as
  /// a broken feature. The sentence is chosen by the server's `availability` word.
  Widget _statusBanner(ReferralView view, bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    final String message;
    final IconData icon;
    if (view.isActive) {
      message = 'referral_programme_state_active'.tr;
      icon = Icons.check_circle_outline;
    } else if (view.isUnavailable) {
      message = 'referral_programme_state_unavailable'.tr;
      icon = Icons.info_outline;
    } else {
      message = 'referral_programme_state_off'.tr;
      icon = Icons.info_outline;
    }

    return Container(
      key: const Key('referral-programme-status-banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bannerColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: accent, size: 20, key: Key('referral-programme-state-${view.availability}')),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: primaryText.withValues(alpha: 0.85), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ruleCard(ReferralRule rule, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    // A dash when no rule is configured, so a merchant reads "not set" rather than a misleading 0.
    final String percentage = rule.percentage == null ? '—' : '${_trimDouble(rule.percentage!)}%';
    final String threshold = rule.minimumPayout ?? '—';

    return _card(
      isDark,
      key: const Key('referral-programme-rule'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _sectionTitle('referral_programme_rule_title'.tr, primaryText),
          const SizedBox(height: 4),
          // The rule is set in the web panel (vendored), so the screen says where to change it.
          Text(
            'referral_programme_rule_note'.tr,
            style: TextStyle(color: subtle, fontSize: 12),
          ),
          const SizedBox(height: 12),
          _ruleLine('referral_programme_percentage'.tr, percentage, primaryText, subtle),
          _ruleLine('referral_programme_minimum_payout'.tr, threshold, primaryText, subtle),
        ],
      ),
    );
  }

  Widget _summaryCard(ReferralSummary summary, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return _card(
      isDark,
      key: const Key('referral-programme-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _sectionTitle('referral_programme_summary_title'.tr, primaryText),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              _stat('referral_programme_referrers'.tr, '${summary.referrers}', accent, subtle),
              _stat('referral_programme_referred'.tr, '${summary.referred}', accent, subtle),
              _stat('referral_programme_rewards'.tr, '${summary.rewards}', accent, subtle),
              _stat('referral_programme_granted'.tr, summary.granted, accent, subtle),
              _stat('referral_programme_reversals'.tr, '${summary.reversals}', accent, subtle),
            ],
          ),
          // The granted figure is a capped scan of the newest rows; say so rather than imply a total.
          if (summary.grantedIsPartial) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'referral_programme_granted_partial'.tr,
              key: const Key('referral-programme-granted-partial'),
              style: TextStyle(color: subtle, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _card(bool isDark, {required Widget child, Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String text, Color primaryText) {
    return Text(
      text,
      style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
    );
  }

  Widget _ruleLine(String label, String value, Color primaryText, Color subtle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: Text(label, style: TextStyle(color: subtle, fontSize: 13))),
          const SizedBox(width: 12),
          Text(value, style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color accent, Color subtle) {
    return Container(
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(value, style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: subtle, fontSize: 11)),
        ],
      ),
    );
  }

  /// A rate with no trailing `.0`, so `10.0` reads `10` and `2.5` stays `2.5`.
  String _trimDouble(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }
}

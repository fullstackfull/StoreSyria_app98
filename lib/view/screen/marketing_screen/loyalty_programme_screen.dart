import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/marketing_controller/loyalty_programme_controller.dart';
import '../../../core/model/loyalty_programme_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `MKT-005(a)` — THE FIRST-PARTY LOYALTY PROGRAMME: the merchant's rules and a summary of what the
/// programme has done.
/// =================================================================================================
///
/// The merchant web panel has shown this since `MKT-005`; this is its admin-app twin, reading
/// `api/admin/loyalty-programme`. The server's `LoyaltyProgramme` service is the authority — the SAME
/// source the web screen renders — so the two surfaces cannot disagree. This screen DISPLAYS; it
/// carries NO write control: it cannot switch the programme on or off, change a rule, or grant,
/// reverse or redeem a point (those stay with the web screen's handlers). The only money shown is the
/// merchant's OWN point value and the value of their OWN outstanding balance, each a string the
/// server composed — nothing is computed here.
///
/// NOT THE VENDORED REWARD-POINT SETTINGS (`loyality_setting_screen`). That targets the vendored
/// reward-club module; this is the first-party programme. Where the vendored module is installed this
/// programme stands down, and the server says so through `availability == 'vendored_elsewhere'`,
/// which this screen states in words rather than showing a broken-looking off screen.
///
/// THE STORE IS NOT CHOSEN HERE. The server resolves it from the signed-in principal, so this screen
/// sends no store id; an operator who has selected no store is told so by the server's own sentence.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class LoyaltyProgrammeScreen extends StatefulWidget {
  const LoyaltyProgrammeScreen({super.key});

  @override
  State<LoyaltyProgrammeScreen> createState() => _LoyaltyProgrammeScreenState();
}

class _LoyaltyProgrammeScreenState extends State<LoyaltyProgrammeScreen> {
  final LoyaltyProgrammeController _controller = Get.put(LoyaltyProgrammeController());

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
        // shared `simpleAppBar`, so a screen-reader user can jump to it with the next-heading gesture.
        // Pinned by `semantics_breadth_census_test`.
        title: Semantics(
          header: true,
          child: Text('loyalty_programme_title'.tr, key: const Key('loyalty-programme-title')),
        ),
      ),
      body: Obx(() {
        final LoyaltyView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('loyalty-programme-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          // The read failed outright — an error with a retry, never a falsely calm "programme off".
          return ErrorState(
            key: const Key('loyalty-programme-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, LoyaltyView view, bool isDark, Color primaryText, Color accent) {
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('loyalty-programme-list'),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _statusBanner(view, isDark, primaryText, accent),
          const SizedBox(height: 16),
          _rulesCard(view.rules, isDark, primaryText, accent),
          const SizedBox(height: 16),
          _summaryCard(view.summary, isDark, primaryText, accent),
        ],
      ),
    );
  }

  /// WHY the programme is (or is not) live, in words — so a merchant does not read an off programme as
  /// a broken feature. The sentence is chosen by the server's `availability` word.
  Widget _statusBanner(LoyaltyView view, bool isDark, Color primaryText, Color accent) {
    final Color bannerColor = isDark ? const Color(0xFF14233C) : const Color(0xFFE8F0FB);
    final Color border = isDark ? StoreSyriaBrand.cyanOnDark : StoreSyriaBrand.blue;

    final String message;
    final IconData icon;
    if (view.isActive) {
      message = 'loyalty_programme_state_active'.tr;
      icon = Icons.check_circle_outline;
    } else if (view.isVendoredElsewhere) {
      message = 'loyalty_programme_state_vendored'.tr;
      icon = Icons.info_outline;
    } else if (view.isUnavailable) {
      message = 'loyalty_programme_state_unavailable'.tr;
      icon = Icons.info_outline;
    } else {
      message = 'loyalty_programme_state_off'.tr;
      icon = Icons.info_outline;
    }

    return Container(
      key: const Key('loyalty-programme-status-banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bannerColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: accent, size: 20, key: Key('loyalty-programme-state-${view.availability}')),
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

  Widget _rulesCard(LoyaltyRules rules, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return _card(
      isDark,
      key: const Key('loyalty-programme-rules'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _sectionTitle('loyalty_programme_rules_title'.tr, primaryText),
          const SizedBox(height: 12),
          _ruleLine('loyalty_programme_points_per_unit'.tr, _trimDouble(rules.pointsPerUnit), primaryText, subtle),
          _ruleLine('loyalty_programme_point_value'.tr, rules.pointValue, primaryText, subtle),
          _ruleLine('loyalty_programme_min_redeem'.tr, '${rules.minRedeemPoints}', primaryText, subtle),
          _ruleLine('loyalty_programme_max_share'.tr, '${rules.maxOrderShare}%', primaryText, subtle),
          _ruleLine('loyalty_programme_coupon_days'.tr, '${rules.couponDays}', primaryText, subtle),
        ],
      ),
    );
  }

  Widget _summaryCard(LoyaltySummary summary, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return _card(
      isDark,
      key: const Key('loyalty-programme-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _sectionTitle('loyalty_programme_summary_title'.tr, primaryText),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              _stat('loyalty_programme_members'.tr, '${summary.members}', accent, subtle),
              _stat('loyalty_programme_earned'.tr, _trimDouble(summary.earned), accent, subtle),
              _stat('loyalty_programme_redeemed'.tr, _trimDouble(summary.redeemed), accent, subtle),
              _stat('loyalty_programme_outstanding'.tr, _trimDouble(summary.outstanding), accent, subtle),
              _stat('loyalty_programme_outstanding_value'.tr, summary.outstandingValue, accent, subtle),
              _stat('loyalty_programme_redemptions'.tr, '${summary.redemptions}', accent, subtle),
            ],
          ),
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

  /// A points figure with no trailing `.0`, so `2.0` reads `2` and `2.5` stays `2.5`.
  String _trimDouble(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }
}

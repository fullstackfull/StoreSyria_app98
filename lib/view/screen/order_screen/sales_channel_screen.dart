import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/sales_channel_controller.dart';
import '../../../core/model/sales_channel_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/error_empty_state.dart';

/// `CHAN-001` — THE SALES-CHANNEL LIST: every channel the store registered, whether it is in step or
/// failing, and the external orders claimed.
/// =================================================================================================
///
/// Reached from the dashboard's "more" grid. It reads `api/admin/sales-channels` — the admin-app READ
/// twin of the web `MerchantChannelController::index` screen, onto the SAME channel services, so the
/// two surfaces cannot disagree.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - IT IS READ ONLY. Every channel write (register, the switches, the rules, the imports) stays on
///     the web panel behind `OperatorCatalogueWrite`. This screen edits nothing.
///   - THREE STATES, NOT ONE BADGE. The sync tally shows in step / failed / held back separately,
///     because a channel with 40 in step and 2 failed is a different thing from one with 0 and 42.
///   - NO MONEY is shown, because none travels.
///
/// A collection: loading, a readable-but-empty state (no channels registered, OR the channel tables
/// not installed — two different sentences), and an error-with-retry on an unreadable/refused read.
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class SalesChannelScreen extends StatefulWidget {
  const SalesChannelScreen({super.key});

  @override
  State<SalesChannelScreen> createState() => _SalesChannelScreenState();
}

class _SalesChannelScreenState extends State<SalesChannelScreen> {
  late final SalesChannelController _controller = SalesChannelController();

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
        title: Semantics(
          header: true,
          child: Text('sales_channels_title'.tr, key: const Key('sales-channels-title')),
        ),
      ),
      body: Obx(() {
        final SalesChannelView view = _controller.view.value;

        if (_controller.isLoading.value && !_controller.hasData && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('sales-channels-loading'),
            child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(accent)),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasData) {
          return ErrorState(
            key: const Key('sales-channels-failed'),
            message: _controller.errorMessage.value,
            onRetry: _reload,
          );
        }

        return _body(context, view, isDark, primaryText, accent);
      }),
    );
  }

  Widget _body(BuildContext context, SalesChannelView view, bool isDark, Color primaryText, Color accent) {
    if (view.isEmpty) {
      // Two different empty sentences: the tables are not installed, or they are and no channel is
      // registered yet. Neither is an error.
      final String message = view.available
          ? 'sales_channels_empty'.tr
          : 'sales_channels_unavailable'.tr;

      return RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          key: const Key('sales-channels-list'),
          children: <Widget>[
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.7,
              child: EmptyState(
                key: const Key('sales-channels-empty'),
                message: message,
                icon: Icons.hub_outlined,
              ),
            ),
          ],
        ),
      );
    }

    final List<Widget> children = <Widget>[
      _note(primaryText),
      const SizedBox(height: 10),
    ];

    for (final SalesChannel channel in view.channels) {
      children.add(_channelCard(channel, view.syncAvailable, isDark, primaryText, accent));
    }

    if (view.imports.isNotEmpty) {
      children.add(const SizedBox(height: 16));
      children.add(_importsHeader(primaryText));
      children.addAll(view.imports.map((i) => _importRow(i, isDark, primaryText)));
    }

    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('sales-channels-list'),
        padding: const EdgeInsets.all(16),
        children: children,
      ),
    );
  }

  Widget _note(Color primaryText) {
    return Text(
      'sales_channels_read_only_note'.tr,
      style: TextStyle(
        color: primaryText.withValues(alpha: 0.6),
        fontSize: 11,
        fontStyle: FontStyle.italic,
      ),
    );
  }

  Widget _channelCard(SalesChannel channel, bool syncAvailable, bool isDark, Color primaryText, Color accent) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: Key('sales-channel-${channel.id}'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        channel.name,
                        style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      Text(channel.code, style: TextStyle(color: subtle, fontSize: 12)),
                    ],
                  ),
                ),
                _stateChip(
                  channel.isEnabled ? 'sales_channels_enabled'.tr : 'sales_channels_disabled'.tr,
                  channel.isEnabled,
                  accent,
                  primaryText,
                ),
                const SizedBox(width: 6),
                _stateChip(
                  channel.isReady ? 'sales_channels_ready'.tr : 'sales_channels_not_ready'.tr,
                  channel.isReady,
                  accent,
                  primaryText,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _infoBadge('sales_channels_authority'.trParams({'authority': channel.catalogueAuthority}), subtle),
                _infoBadge('sales_channels_rule_count'.trParams({'count': '${channel.ruleCount}'}), subtle),
              ],
            ),
            if (syncAvailable) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  _syncBadge('sales_channels_in_step'.trParams({'count': '${channel.sync.synced}'}),
                      StoreSyriaBrand.blue, primaryText),
                  _syncBadge('sales_channels_sync_failed'.trParams({'count': '${channel.sync.failed}'}),
                      channel.sync.failed > 0 ? const Color(0xFFD9534F) : primaryText.withValues(alpha: 0.4),
                      primaryText),
                  _syncBadge('sales_channels_held_back'.trParams({'count': '${channel.sync.refused}'}),
                      channel.sync.refused > 0 ? const Color(0xFFE0A800) : primaryText.withValues(alpha: 0.4),
                      primaryText),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stateChip(String label, bool on, Color accent, Color primaryText) {
    final Color tone = on ? accent : primaryText.withValues(alpha: 0.4);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label, style: TextStyle(color: tone, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _infoBadge(String label, Color subtle) {
    return Text(label, style: TextStyle(color: subtle, fontSize: 12));
  }

  Widget _syncBadge(String label, Color tone, Color primaryText) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(label, style: TextStyle(color: tone, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  Widget _importsHeader(Color primaryText) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        'sales_channels_imports_heading'.tr,
        style: TextStyle(color: primaryText, fontSize: 15, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _importRow(ChannelImport import, bool isDark, Color primaryText) {
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        key: Key('sales-channel-import-${import.channelCode}-${import.externalOrderId}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18263F) : Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${import.channelCode} · ${import.externalOrderId}',
              style: TextStyle(color: primaryText, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'sales_channels_import_shop'.trParams({'shop': import.channelStoreId}),
              style: TextStyle(color: subtle, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

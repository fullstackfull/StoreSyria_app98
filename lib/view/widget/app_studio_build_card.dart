import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/controller/app_studio_controller/app_studio_controller.dart';
import '../../core/model/app_studio_model.dart';

/// Status colours that stay readable on the workspace's white and navy cards (4.5:1 or better).
abstract final class AppStudioTone {
  static Color good(bool isDark) => isDark ? const Color(0xFF4CC38A) : const Color(0xFF1B7F4B);
  static Color caution(bool isDark) => isDark ? const Color(0xFFE0B341) : const Color(0xFF8A6D00);
  static Color bad(bool isDark) => isDark ? const Color(0xFFFF6B6B) : const Color(0xFFB00020);
}

/// `AB-04` — REQUEST A BUILD of the store's app, follow it, and see the earlier ones.
///
/// The source archive never reaches this app: handing it over is the platform's own step. While a
/// build is running the list is read again every [pollEvery], and only while this card is on screen.
class AppStudioBuildCard extends StatefulWidget {
  const AppStudioBuildCard({
    super.key,
    required this.controller,
    required this.isDark,
    required this.accent,
    required this.primaryText,
    this.pollEvery = const Duration(seconds: 15),
  });

  final AppStudioController controller;
  final bool isDark;
  final Color accent;
  final Color primaryText;
  final Duration pollEvery;

  @override
  State<AppStudioBuildCard> createState() => _AppStudioBuildCardState();
}

class _AppStudioBuildCardState extends State<AppStudioBuildCard> {
  Timer? _poll;
  Worker? _watch;

  @override
  void initState() {
    super.initState();
    _watch = ever<List<AppStudioExport>>(widget.controller.exports, (_) => _schedule());
    _schedule();
  }

  void _schedule() {
    final bool live = widget.controller.exports.any((e) => e.isLive);
    if (!live) {
      _poll?.cancel();
      _poll = null;
      return;
    }
    _poll ??= Timer.periodic(widget.pollEvery, (_) => widget.controller.loadExports());
  }

  @override
  void dispose() {
    _watch?.dispose();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _generate() async {
    final bool ok = await widget.controller.generate('app_studio_build_failed'.tr);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: Key(ok ? 'app-studio-build-queued' : 'app-studio-build-refused'),
        content: Text(ok ? 'app_studio_build_queued'.tr : widget.controller.generateMessage.value),
        backgroundColor: ok ? const Color(0xFF1B7F4B) : const Color(0xFFB00020),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('app-studio-build'),
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xFF18263F) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: widget.accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'app_studio_build_title'.tr,
              style: TextStyle(color: widget.primaryText, fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_build_subtitle'.tr,
            style: TextStyle(color: widget.primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Obx(() {
            final bool busy = widget.controller.isGenerating.value;
            final bool live = widget.controller.exports.any((e) => e.isLive);
            return SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                key: const Key('app-studio-build-button'),
                onPressed: busy || live ? null : _generate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  live ? 'app_studio_build_running'.tr : 'app_studio_build_cta'.tr,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Obx(() {
            final List<AppStudioExport> items = widget.controller.exports;
            if (widget.controller.exportsFailed.value) {
              return _note('app_studio_builds_failed'.tr, const Key('app-studio-builds-failed'));
            }
            if (items.isEmpty) {
              return _note('app_studio_builds_empty'.tr, const Key('app-studio-builds-empty'));
            }
            return Column(children: items.take(10).map(_row).toList());
          }),
        ],
      ),
    );
  }

  Widget _note(String text, Key key) => Padding(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: TextStyle(color: widget.primaryText.withValues(alpha: 0.7), fontSize: 13)),
      );

  Widget _row(AppStudioExport export) {
    final Color colour = export.isReady
        ? AppStudioTone.good(widget.isDark)
        : export.isFailed
            ? AppStudioTone.bad(widget.isDark)
            : widget.accent;
    final IconData icon = export.isReady
        ? Icons.check_circle_outline
        : export.isFailed
            ? Icons.error_outline
            : export.isLive
                ? Icons.hourglass_top
                : Icons.inventory_2_outlined;

    return Padding(
      key: Key('app-studio-build-${export.id}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colour, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _state(export),
                  style: TextStyle(color: widget.primaryText, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  '#${export.id} · ${_when(export.createdAt)}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: widget.primaryText.withValues(alpha: 0.7), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _state(AppStudioExport export) {
    if (export.isReady) return 'app_studio_build_state_ready'.tr;
    if (export.isFailed) {
      return export.failureClass == 'input_invalid'
          ? 'app_studio_build_state_input'.tr
          : 'app_studio_build_state_platform'.tr;
    }
    switch (export.state) {
      case 'queued':
        return 'app_studio_build_state_queued'.tr;
      case 'claimed':
      case 'running':
        return 'app_studio_build_state_running'.tr;
      case 'expired':
        return 'app_studio_build_state_expired'.tr;
    }
    return export.state;
  }

  String _when(String iso) {
    final DateTime? at = DateTime.tryParse(iso)?.toLocal();
    if (at == null) {
      return '—';
    }
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
  }
}

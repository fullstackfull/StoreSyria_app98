import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/controller/order_controller/custom_report_controller.dart';
import '../../../core/model/custom_report_model.dart';
import '../../../utils/colors.dart';
import '../../../utils/text_style.dart';
import '../../widget/error_empty_state.dart';
import '../../new_widgets/shimmer.dart';

/// `ANA-003` — CUSTOM REPORT DEFINITIONS ON THE PHONE. The admin-app twin of the web
/// `analytics/reports` screen, the sibling of the merchant-analytics and order-status screens.
/// =================================================================================================
///
/// A merchant LISTS their saved report definitions, BUILDS a new one (one grouping, one-to-five
/// measures, an optional order-state filter and a name) and DELETES one. A definition is METADATA —
/// choices and a name — so no figure is computed here and NO money travels; running a definition
/// into figures stays on the web dashboard.
///
/// THREE STATES kept apart: the request FAILED (error-with-retry, never a false "no reports"); the
/// store simply has NO reports yet (the ordinary empty state, with the build control still offered);
/// and loading. A bad save highlights the ONE field the server names (`name`, `dimension` or
/// `measures`) and shows the server's own refusal sentence; the per-store cap is surfaced before the
/// build sheet is even opened. RTL/LTR follows the ambient direction; light/dark read from
/// `Theme.of(context).brightness`.
class CustomReportScreen extends StatefulWidget {
  const CustomReportScreen({super.key});

  @override
  State<CustomReportScreen> createState() => _CustomReportScreenState();
}

class _CustomReportScreenState extends State<CustomReportScreen> {
  late final CustomReportController controller =
      Get.put(CustomReportController(), tag: 'custom-reports');

  @override
  void dispose() {
    Get.delete<CustomReportController>(tag: 'custom-reports');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryText = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Scaffold(
      backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: AppBar(
        backgroundColor: isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Semantics(
          header: true,
          child: Text(
            'custom_reports_title'.tr,
            style: pSemiBold18.copyWith(color: primaryText),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value && !controller.hasData) {
            return ShimmerList(
              trailing: true,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          if (controller.errorMessage.value.isNotEmpty && !controller.hasData) {
            return ErrorState(
              key: const Key('custom-reports-failed'),
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final CustomReportLibrary lib = controller.library.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: lib.reports.isEmpty
                ? _emptyState(context, lib, isDark, primaryText)
                : _reportList(lib, isDark, primaryText),
          );
        }),
      ),
      floatingActionButton: Obx(() {
        final CustomReportLibrary lib = controller.library.value;
        // No build control until the vocabulary is readable; hidden at the cap, where the list
        // already carries the "delete one to make room" notice.
        if (!lib.readable || lib.atCap) {
          return const SizedBox.shrink();
        }
        return FloatingActionButton.extended(
          key: const Key('custom-reports-new'),
          backgroundColor: isDark ? DarkThemeColor.cPrimary : AppColor.themeNavyBlueColor,
          onPressed: () => _openBuildSheet(context, lib, isDark),
          icon: const Icon(Icons.add, color: Colors.white),
          label: Text('custom_reports_new'.tr, style: pSemiBold14.copyWith(color: Colors.white)),
        );
      }),
    );
  }

  Widget _reportList(CustomReportLibrary lib, bool isDark, Color primaryText) {
    final Map<String, String> dimLabels = <String, String>{
      for (final e in lib.dimensions) e.key: e.label,
    };
    final Map<String, String> measureLabels = <String, String>{
      for (final e in lib.measures) e.key: e.label,
    };
    final Map<int, String> stateLabels = <int, String>{
      for (final s in lib.orderStates) s.key: s.label,
    };

    return ListView.separated(
      key: const Key('custom-reports-list'),
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 96.h),
      itemCount: lib.reports.length + (lib.atCap ? 1 : 0),
      separatorBuilder: (_, __) => SizedBox(height: 10.h),
      itemBuilder: (BuildContext context, int i) {
        if (lib.atCap && i == 0) {
          return _capNotice(isDark, primaryText);
        }
        final CustomReportDefinition d = lib.reports[i - (lib.atCap ? 1 : 0)];
        return _reportCard(d, dimLabels, measureLabels, stateLabels, isDark, primaryText);
      },
    );
  }

  Widget _capNotice(bool isDark, Color primaryText) {
    final Color tone = AppColor.cRed;
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: tone.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline, size: 18.r, color: tone),
          SizedBox(width: 8.w),
          Expanded(
            child: Text('custom_reports_at_cap'.tr, style: pRegular12.copyWith(color: primaryText)),
          ),
        ],
      ),
    );
  }

  Widget _reportCard(
    CustomReportDefinition d,
    Map<String, String> dimLabels,
    Map<String, String> measureLabels,
    Map<int, String> stateLabels,
    bool isDark,
    Color primaryText,
  ) {
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final String grouping = dimLabels[d.dimension] ?? d.dimension;
    final String columns = d.measures.map((m) => measureLabels[m] ?? m).join('، ');
    final String filter =
        d.orderState == null ? 'custom_reports_filter_any'.tr : (stateLabels[d.orderState] ?? '');

    return InkWell(
      key: Key('custom-report-open-${d.name}'),
      onTap: () => _openResults(d.name),
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder),
        ),
        padding: EdgeInsets.all(12.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(d.name, style: pSemiBold14.copyWith(color: primaryText)),
                ),
                SizedBox(width: 8.w),
                InkWell(
                  key: Key('custom-report-delete-${d.name}'),
                  onTap: () => _confirmDelete(d.name),
                  borderRadius: BorderRadius.circular(6.r),
                  child: Padding(
                    padding: EdgeInsets.all(4.r),
                    child: Semantics(
                      button: true,
                      label: 'custom_reports_delete'.tr,
                      child: Icon(Icons.delete_outline, size: 20.r, color: AppColor.cRed),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 6.h),
            _line('custom_reports_rows_label'.tr, grouping, subtle, primaryText),
            SizedBox(height: 4.h),
            _line('custom_reports_columns_label'.tr, columns, subtle, primaryText),
            SizedBox(height: 4.h),
            _line('custom_reports_filter_label'.tr, filter, subtle, primaryText),
            SizedBox(height: 6.h),
            Row(
              children: <Widget>[
                Icon(Icons.bar_chart, size: 14.r, color: subtle),
                SizedBox(width: 4.w),
                Text('custom_reports_tap_to_run'.tr, style: pRegular12.copyWith(color: subtle)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openResults(String name) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      builder: (BuildContext ctx) => _CustomReportResultSheet(
        reportName: name,
        run: () => controller.runReport(name),
      ),
    );
  }

  Widget _emptyState(BuildContext context, CustomReportLibrary lib, bool isDark, Color primaryText) {
    final String message =
        lib.readable ? 'custom_reports_empty'.tr : 'custom_reports_failed'.tr;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      children: <Widget>[
        SizedBox(
          height: MediaQuery.of(context).size.height * .55,
          child: Center(
            child: EmptyState(message: message, icon: Icons.insert_chart_outlined),
          ),
        ),
      ],
    );
  }

  Widget _line(String label, String value, Color subtle, Color primaryText) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('$label ', style: pRegular12.copyWith(color: subtle)),
        Expanded(
          child: Text(value, style: pRegular12.copyWith(color: primaryText), textAlign: TextAlign.end),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(String name) async {
    // Captured synchronously, before any await, so it is not a BuildContext used across an async gap.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        final bool isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
          title: Text('custom_reports_delete'.tr, style: pSemiBold16),
          content: Text('custom_reports_delete_confirm'.tr, style: pRegular14),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('custom_reports_cancel'.tr),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text('custom_reports_delete'.tr, style: TextStyle(color: AppColor.cRed)),
            ),
          ],
        );
      },
    );

    if (yes != true || !mounted) {
      return;
    }

    final CustomReportWriteResult result = await controller.remove(name);
    _report(messenger, result.ok ? 'custom_reports_deleted'.tr : _writeMessage(result), result.ok);
  }

  void _openBuildSheet(BuildContext context, CustomReportLibrary lib, bool isDark) {
    // Captured synchronously so the success toast is not a BuildContext used across the save await.
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? DarkThemeColor.cCardBackground : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      builder: (BuildContext ctx) => _CustomReportBuildSheet(
        library: lib,
        onSubmit: (CustomReportDefinition definition) async {
          final CustomReportWriteResult result = await controller.save(definition);
          if (result.ok) {
            if (ctx.mounted) {
              Navigator.of(ctx).pop();
            }
            _report(messenger, 'custom_reports_saved'.tr, true);
          }
          return result;
        },
      ),
    );
  }

  /// The server's own refusal sentence where it sent one, else a generic fallback; the sheet handles
  /// per-field highlighting, so this is only the toast copy.
  String _writeMessage(CustomReportWriteResult result) {
    if (result.message.isNotEmpty) {
      return result.message;
    }
    return 'custom_reports_failed'.tr;
  }

  void _report(ScaffoldMessengerState messenger, String message, bool ok) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ok ? AppColor.themeNavyBlueColor : AppColor.cRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// THE BUILD SHEET — a form, kept in this file so the surface is one census entry. Single-select
/// grouping, multi-select measures capped at the server's `max_measures`, an optional order-state
/// filter with an explicit "any state" choice, and a name. [onSubmit] returns the server's outcome
/// so the sheet can highlight the one field a bad save names without closing.
class _CustomReportBuildSheet extends StatefulWidget {
  const _CustomReportBuildSheet({required this.library, required this.onSubmit});

  final CustomReportLibrary library;
  final Future<CustomReportWriteResult> Function(CustomReportDefinition) onSubmit;

  @override
  State<_CustomReportBuildSheet> createState() => _CustomReportBuildSheetState();
}

class _CustomReportBuildSheetState extends State<_CustomReportBuildSheet> {
  final TextEditingController _name = TextEditingController();
  String? _dimension;
  final Set<String> _measures = <String>{};
  int? _orderState; // null = any state
  bool _saving = false;
  String _errorField = '';
  String _errorMessage = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryText = isDark ? DarkThemeColor.cText : AppColor.cText;
    final Color subtle = primaryText.withValues(alpha: 0.6);
    final CustomReportLibrary lib = widget.library;

    return Padding(
      padding: EdgeInsets.only(
        left: 16.w,
        right: 16.w,
        top: 16.h,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16.h,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text('custom_reports_new'.tr, style: pSemiBold18.copyWith(color: primaryText)),
            ),
            SizedBox(height: 14.h),

            // NAME
            Text('custom_reports_name_label'.tr, style: pSemiBold14.copyWith(color: primaryText)),
            SizedBox(height: 6.h),
            TextField(
              key: const Key('custom-report-name'),
              controller: _name,
              style: pRegular14.copyWith(color: primaryText),
              decoration: InputDecoration(
                hintText: 'custom_reports_name_hint'.tr,
                errorText: _errorField == 'name' ? _errorMessage : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            SizedBox(height: 14.h),

            // GROUPING (single-select)
            _fieldLabel('custom_reports_grouping_label'.tr, primaryText,
                error: _errorField == 'dimension' ? _errorMessage : null),
            SizedBox(height: 6.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: lib.dimensions
                  .map((e) => ChoiceChip(
                        label: Text(e.label),
                        selected: _dimension == e.key,
                        onSelected: (_) => setState(() => _dimension = e.key),
                      ))
                  .toList(),
            ),
            SizedBox(height: 14.h),

            // MEASURES (multi-select up to cap)
            _fieldLabel('custom_reports_columns_label'.tr, primaryText,
                error: _errorField == 'measures' ? _errorMessage : null),
            Text('custom_reports_columns_hint'.tr, style: pRegular12.copyWith(color: subtle)),
            SizedBox(height: 6.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: lib.measures
                  .map((e) => FilterChip(
                        label: Text(e.label),
                        selected: _measures.contains(e.key),
                        onSelected: (bool on) => _toggleMeasure(e.key, on, lib.maxMeasures),
                      ))
                  .toList(),
            ),
            SizedBox(height: 14.h),

            // ORDER-STATE FILTER (optional, single-select with an explicit "any")
            _fieldLabel('custom_reports_filter_label'.tr, primaryText),
            SizedBox(height: 6.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 6.h,
              children: <Widget>[
                ChoiceChip(
                  label: Text('custom_reports_filter_any'.tr),
                  selected: _orderState == null,
                  onSelected: (_) => setState(() => _orderState = null),
                ),
                ...lib.orderStates.map((s) => ChoiceChip(
                      label: Text(s.label),
                      selected: _orderState == s.key,
                      onSelected: (_) => setState(() => _orderState = s.key),
                    )),
              ],
            ),
            SizedBox(height: 20.h),

            // SAVE
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('custom-report-save'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? DarkThemeColor.cPrimary : AppColor.themeNavyBlueColor,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                ),
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? SizedBox(
                        height: 18.r,
                        width: 18.r,
                        child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text('custom_reports_save'.tr,
                        style: pSemiBold14.copyWith(color: Colors.white)),
              ),
            ),
            SizedBox(height: 6.h),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(String label, Color primaryText, {String? error}) {
    return Row(
      children: <Widget>[
        Text(label, style: pSemiBold14.copyWith(color: primaryText)),
        if (error != null && error.isNotEmpty) ...<Widget>[
          SizedBox(width: 8.w),
          Expanded(
            child: Text(error, style: pRegular12.copyWith(color: AppColor.cRed)),
          ),
        ],
      ],
    );
  }

  void _toggleMeasure(String key, bool on, int cap) {
    setState(() {
      if (on) {
        if (_measures.length < cap) {
          _measures.add(key);
        }
      } else {
        _measures.remove(key);
      }
    });
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _errorField = '';
      _errorMessage = '';
    });

    final CustomReportDefinition definition = CustomReportDefinition(
      name: _name.text.trim(),
      dimension: _dimension ?? '',
      measures: _measures.toList(),
      orderState: _orderState,
    );

    final CustomReportWriteResult result = await widget.onSubmit(definition);

    if (!mounted) {
      return;
    }

    setState(() {
      _saving = false;
      if (!result.ok) {
        _errorField = result.field;
        _errorMessage = result.message.isEmpty ? 'custom_reports_failed'.tr : result.message;
      }
    });
  }
}

/// THE RESULT SHEET — runs a saved definition and shows its table. Money cells arrive as composed
/// strings and counts as integers, both ready to print; a partial bucket is flagged; the totals row
/// carries each column's own meaning, and the server's caveats and notes are listed below, already
/// worded for the merchant. Read-only.
class _CustomReportResultSheet extends StatefulWidget {
  const _CustomReportResultSheet({required this.reportName, required this.run});

  final String reportName;
  final Future<CustomReportResult> Function() run;

  @override
  State<_CustomReportResultSheet> createState() => _CustomReportResultSheetState();
}

class _CustomReportResultSheetState extends State<_CustomReportResultSheet> {
  bool _loading = true;
  CustomReportResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final CustomReportResult r = await widget.run();
    if (!mounted) {
      return;
    }
    setState(() {
      _result = r;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primaryText = isDark ? DarkThemeColor.cText : AppColor.cText;
    final Color subtle = primaryText.withValues(alpha: 0.6);

    return Padding(
      padding: EdgeInsets.only(
        left: 16.w,
        right: 16.w,
        top: 16.h,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16.h,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(widget.reportName, style: pSemiBold18.copyWith(color: primaryText)),
              ),
              SizedBox(height: 14.h),
              if (_loading)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.h),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColor.themeNavyBlueColor),
                  ),
                )
              else if (_result == null || !_result!.readable)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  child: Text(
                    (_result?.error.isNotEmpty ?? false) ? _result!.error : 'custom_reports_run_failed'.tr,
                    style: pRegular14.copyWith(color: AppColor.cRed),
                  ),
                )
              else
                ..._body(_result!, isDark, primaryText, subtle),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(CustomReportResult r, bool isDark, Color primaryText, Color subtle) {
    if (r.columns.isEmpty || r.rows.isEmpty) {
      return <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(vertical: 24.h),
          child: Text('custom_reports_run_empty'.tr, style: pRegular14.copyWith(color: subtle)),
        ),
      ];
    }

    return <Widget>[
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20.w,
          headingTextStyle: pSemiBold12.copyWith(color: primaryText),
          dataTextStyle: pRegular12.copyWith(color: primaryText),
          columns: <DataColumn>[
            const DataColumn(label: Text('')),
            ...r.columns.map((c) => DataColumn(
                  label: Text(c.isMoney && r.currency.isNotEmpty ? '${c.label} (${r.currency})' : c.label),
                  numeric: true,
                )),
          ],
          rows: <DataRow>[
            ...r.rows.map((row) => DataRow(cells: <DataCell>[
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(row.label),
                      if (row.partial) ...<Widget>[
                        SizedBox(width: 4.w),
                        Icon(Icons.timelapse, size: 12.r, color: subtle),
                      ],
                    ],
                  )),
                  ...r.columns.map((c) => DataCell(Text(row.display(c.key)))),
                ])),
            DataRow(
              color: WidgetStateProperty.all(
                (isDark ? DarkThemeColor.cPrimary : AppColor.themeNavyBlueColor).withValues(alpha: 0.08),
              ),
              cells: <DataCell>[
                DataCell(Text('custom_reports_total'.tr, style: pSemiBold12.copyWith(color: primaryText))),
                ...r.columns.map((c) => DataCell(
                      Text(r.totalDisplay(c.key), style: pSemiBold12.copyWith(color: primaryText)),
                    )),
              ],
            ),
          ],
        ),
      ),
      if (r.rows.any((row) => row.partial)) ...<Widget>[
        SizedBox(height: 8.h),
        Row(
          children: <Widget>[
            Icon(Icons.timelapse, size: 12.r, color: subtle),
            SizedBox(width: 4.w),
            Expanded(child: Text('custom_reports_partial_note'.tr, style: pRegular12.copyWith(color: subtle))),
          ],
        ),
      ],
      SizedBox(height: 14.h),
      // The server's own disclosures, already worded for the merchant.
      ...r.caveats.map((s) => _note(s, subtle)),
      ...r.notes.map((s) => _note(s, subtle)),
      if (r.populationNote.isNotEmpty) _note(r.populationNote, subtle),
    ];
  }

  Widget _note(String text, Color subtle) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('•  ', style: pRegular12.copyWith(color: subtle)),
          Expanded(child: Text(text, style: pRegular12.copyWith(color: subtle))),
        ],
      ),
    );
  }
}

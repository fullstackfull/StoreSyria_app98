import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';

/// `MKT-004` — CREATE A MEMBERSHIP SEGMENT FROM THE PHONE. The create half of the segment lifecycle.
///
/// -----------------------------------------------------------------------------------------------
/// STATIC ONLY, AND THAT IS A SCOPE DECISION RATHER THAN AN OMISSION
/// -----------------------------------------------------------------------------------------------
///
/// The server accepts a `dynamic` segment too, but a dynamic one is a RULE, and this app has no
/// rule-builder — the server refuses a dynamic segment with no rule outright. Offering "dynamic" here
/// would hand a merchant a dead end (pick it, get *"A rule-based segment needs at least one rule."*),
/// so this sheet creates a `static` curated segment and the rule-based kind stays on the web, where
/// the rule editor lives. The body therefore always sends `kind: 'static'`.
///
/// -----------------------------------------------------------------------------------------------
/// THE TIER FIELDS ARE WRITTEN ON CREATE, WHICH IS THE SERVER'S OWN RULE
/// -----------------------------------------------------------------------------------------------
///
/// `CustomerSegmentTierApiController::store()` writes the four tier columns ONLY when the row is new —
/// re-saving a name must not silently take a published tier down. On a create they are all fresh, so
/// this sheet may offer them: a "show as a membership tier" switch and, under it, the public name a
/// shopper reads, the benefit sentence and the ladder rank. The published-with-no-name invariant is
/// mirrored here (so the merchant is told before a round trip) and ENFORCED on the server (which is
/// the authority): a published tier with a blank public name is refused on the merged state.
///
/// -----------------------------------------------------------------------------------------------
/// [onCreate] IS INJECTED, NOT A `Get.find()`
/// -----------------------------------------------------------------------------------------------
///
/// The sheet reaches for no controller, so a widget test drives it in four locale/theme combinations
/// without a container. It answers `true` on a saved create (the sheet then closes) and `false` on a
/// refusal, leaving the merchant's input in place with [failureReason]'s server sentence shown.
Future<bool?> showMembershipSegmentCreateSheet({
  required BuildContext context,
  required Future<bool> Function(Map<String, dynamic>) onCreate,
  String Function()? failureReason,
}) {
  return showModalBottomSheet<bool?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DarkThemeColor.cCardBackground
        : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
    ),
    builder: (BuildContext sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: _MembershipSegmentCreate(
        onCreate: onCreate,
        failureReason: failureReason,
      ),
    ),
  );
}

class _MembershipSegmentCreate extends StatefulWidget {
  const _MembershipSegmentCreate({required this.onCreate, this.failureReason});

  final Future<bool> Function(Map<String, dynamic>) onCreate;
  final String Function()? failureReason;

  @override
  State<_MembershipSegmentCreate> createState() =>
      _MembershipSegmentCreateState();
}

class _MembershipSegmentCreateState extends State<_MembershipSegmentCreate> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _publicName = TextEditingController();
  final TextEditingController _benefit = TextEditingController();
  final TextEditingController _rank = TextEditingController(text: '0');

  bool _published = false;
  bool _saving = false;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _publicName.dispose();
    _benefit.dispose();
    _rank.dispose();
    super.dispose();
  }

  /// The body the server's `store()` reads. `kind` is always `static` (see the class note); the tier
  /// fields are sent only when the merchant switched the tier on, because an unpublished segment is
  /// created private and the columns default so server-side.
  Map<String, dynamic> _body() {
    final Map<String, dynamic> body = <String, dynamic>{
      'name': _name.text.trim(),
      'kind': 'static',
    };

    if (_published) {
      body['tier_published'] = true;
      body['tier_public_name'] = _publicName.text.trim();

      final String benefit = _benefit.text.trim();
      if (benefit.isNotEmpty) {
        body['tier_benefit'] = benefit;
      }

      final int? rank = int.tryParse(_rank.text.trim());
      if (rank != null) {
        body['tier_rank'] = rank;
      }
    }

    return body;
  }

  /// What this sheet refuses before a round trip, in the server's own words. Null when there is
  /// nothing to say — the server remains the authority either way.
  String? _refusalSentence() {
    if (_name.text.trim().isEmpty) {
      return 'membership_segment_name_required'.tr;
    }

    // THE MERGED STATE: a published tier needs a shopper-facing name, the same invariant the server
    // checks and the editor sheet mirrors.
    if (_published && _publicName.text.trim().isEmpty) {
      return 'membership_tier_name_required'.tr;
    }

    return null;
  }

  Future<void> _submit() async {
    final String? refusal = _refusalSentence();

    if (refusal != null) {
      setState(() => _error = refusal);
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    final bool ok = await widget.onCreate(_body());

    if (!mounted) {
      return;
    }

    if (!ok) {
      // THE SERVER'S REFUSAL LEAVES THE SHEET OPEN WITH THE MERCHANT'S INPUT. The reason is read
      // through the getter for the editor sheet's reason: `onCreate`'s bool cannot carry a sentence,
      // and a transport failure leaves the getter blank, so the generic fallback is the last resort.
      final String reason = widget.failureReason?.call().trim() ?? '';

      setState(() {
        _saving = false;
        _error =
            reason.isEmpty ? 'membership_segment_create_failed'.tr : reason;
      });
      return;
    }

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 16.h),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  'membership_segment_create'.tr,
                  style: pSemiBold16.copyWith(color: ink),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'membership_segment_create_explained'.tr,
                style: pRegular12.copyWith(
                  color: isDark
                      ? DarkThemeColor.cSecondaryText
                      : AppColor.cDarkGreyFont,
                ),
              ),
              SizedBox(height: 16.h),
              if (_error.isNotEmpty) ...<Widget>[
                _createNotice(isDark: isDark, text: _error),
                SizedBox(height: 12.h),
              ],
              _field(
                key: const Key('segment-create-name'),
                controller: _name,
                label: 'membership_segment_name_label'.tr,
                hint: 'membership_segment_name_hint'.tr,
                isDark: isDark,
                enabled: !_saving,
                maxLength: 60,
              ),
              SizedBox(height: 12.h),
              /* A LABELLED SWITCH, for the editor sheet's reason: `SwitchListTile` carries the label
                 as the control's accessible name, so a screen reader announces what is switched. */
              SwitchListTile.adaptive(
                key: const Key('segment-create-publish'),
                contentPadding: EdgeInsets.zero,
                value: _published,
                onChanged: _saving
                    ? null
                    : (bool next) => setState(() => _published = next),
                title: Text(
                  'membership_tier_published_label'.tr,
                  style: pRegular14.copyWith(color: ink),
                ),
                subtitle: Text(
                  'membership_segment_publish_hint'.tr,
                  style: pRegular12.copyWith(
                    color: isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont,
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              _field(
                controller: _publicName,
                label: 'membership_tier_public_name_label'.tr,
                hint: 'membership_tier_public_name_hint'.tr,
                isDark: isDark,
                enabled: !_saving,
                maxLength: 60,
              ),
              SizedBox(height: 12.h),
              _field(
                controller: _benefit,
                label: 'membership_tier_benefit_label'.tr,
                hint: 'membership_tier_benefit_hint'.tr,
                isDark: isDark,
                enabled: !_saving,
                maxLength: 255,
                maxLines: 3,
              ),
              SizedBox(height: 12.h),
              _field(
                controller: _rank,
                label: 'membership_tier_rank_label'.tr,
                isDark: isDark,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
              ),
              SizedBox(height: 20.h),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        minimumSize: Size(44.w, kMinInteractiveDimension),
                      ),
                      child: Text(
                        'membership_tier_cancel'.tr,
                        style: pSemiBold14.copyWith(color: ink),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('segment-create-submit'),
                      onPressed: _saving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        minimumSize: Size(44.w, kMinInteractiveDimension),
                      ),
                      child: _saving
                          ? SizedBox(
                              height: 18.r,
                              width: 18.r,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'membership_segment_create_cta'.tr,
                              style: pSemiBold14.copyWith(color: Colors.white),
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

  Widget _field({
    required TextEditingController controller,
    required String label,
    required bool isDark,
    required bool enabled,
    Key? key,
    String? hint,
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    final Color ink = isDark ? DarkThemeColor.cText : AppColor.cText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: pRegular12.copyWith(
            color:
                isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        TextField(
          key: key,
          controller: controller,
          enabled: enabled,
          maxLength: maxLength,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: pRegular14.copyWith(color: ink),
          /* NO `textDirection`: the field inherits the document direction, so it reads
             right-to-left in Arabic without a second code path. */
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            border: const OutlineInputBorder(),
            labelText: label,
            floatingLabelBehavior: FloatingLabelBehavior.never,
          ),
        ),
      ],
    );
  }
}

Widget _createNotice({required bool isDark, required String text}) {
  return Container(
    padding: EdgeInsets.all(12.r),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10.r),
      border: Border.all(color: AppColor.cRed.withValues(alpha: 0.4)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.error_outline, size: 18.r, color: AppColor.cRed),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            text,
            style: pRegular12.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
        ),
      ],
    ),
  );
}

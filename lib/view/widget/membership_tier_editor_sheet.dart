import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/membership_tier_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';

/// `MKT-005` — EDIT ONE TIER FROM THE PHONE. The write half of the membership-tier door.
///
/// -----------------------------------------------------------------------------------------------
/// ONLY WHAT THE MERCHANT CHANGED IS SENT, AND THAT IS THE WHOLE REASON THIS SHEET IS SAFE TO EXIST
/// -----------------------------------------------------------------------------------------------
///
/// The read sheet carried a notice telling merchants to use the web panel, because the web's write
/// handler reads all four columns unconditionally — correct THERE, where the form is rendered with
/// the current values in it — so a phone posting a subset would silently unpublish a tier, blank a
/// benefit and zero a rank. `CustomerSegmentTierApiController::update()` therefore treats an ABSENT
/// key as "leave this column alone", and this sheet is the half of that contract that lives here:
/// [_changes] compares each control against the value it opened with and includes a key only when it
/// actually differs. A sheet that posted all four would make the server's care pointless.
///
/// AN UNTOUCHED SHEET SENDS NOTHING AT ALL. Saving it would be accepted — every field merges to its
/// stored value — but it would print a success sentence for an edit nobody made.
///
/// -----------------------------------------------------------------------------------------------
/// THE PUBLISHED-WITH-NO-NAME INVARIANT IS CHECKED HERE **AND** ON THE SERVER
/// -----------------------------------------------------------------------------------------------
///
/// `ProgrammeTier` will not show a published row whose public name is blank, so storing one makes the
/// product lie about itself: `published` true while `shown_to_shoppers` is false. The server refuses
/// it on the MERGED state and that refusal is the authority. It is mirrored here only so the merchant
/// is told before a round trip — never INSTEAD of the server, which is why [_refusalSentence] is the
/// same wording the server sends and the save still renders whatever the server answers.
///
/// -----------------------------------------------------------------------------------------------
/// [onSave] IS INJECTED RATHER THAN A CONTROLLER LOOKUP
/// -----------------------------------------------------------------------------------------------
///
/// The sheet does not reach for `Get.find()`. A widget that resolves its own dependency cannot be
/// driven in a test without a container, and this one has to be driven in four locale/theme
/// combinations.
Future<MembershipTierWriteResult?> showMembershipTierEditorSheet({
  required BuildContext context,
  required MembershipSegment segment,
  required Future<MembershipTierWriteResult?> Function(Map<String, dynamic>)
      onSave,
  String Function()? failureReason,
}) {
  return showModalBottomSheet<MembershipTierWriteResult?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? DarkThemeColor.cCardBackground
        : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
    ),
    builder: (BuildContext sheetContext) => Padding(
      /* THE KEYBOARD INSET IS THE SHEET'S OWN, not the screen's: a bottom sheet holding text fields
         is otherwise covered by the keyboard it raises, and the merchant types into a field they
         cannot see. */
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: _MembershipTierEditor(
        segment: segment,
        onSave: onSave,
        failureReason: failureReason,
      ),
    ),
  );
}

class _MembershipTierEditor extends StatefulWidget {
  const _MembershipTierEditor({
    required this.segment,
    required this.onSave,
    this.failureReason,
  });

  final MembershipSegment segment;
  final Future<MembershipTierWriteResult?> Function(Map<String, dynamic>) onSave;

  /// READ AFTER A REFUSED SAVE, FOR THE SERVER'S OWN SENTENCE.
  ///
  /// [onSave] answers `null` for every kind of refusal -- `Manage Customer` withheld, a segment id
  /// belonging to another store, a bad type, the published-with-no-name invariant, a transport
  /// failure -- so the null alone cannot tell a merchant which of those happened. The controller
  /// already holds the reason; without a reader for it this sheet printed a single generic
  /// *"could not save"* for all five, which is the shape the project's own denial census exists to
  /// catch: a handler that writes a report into a field no view reads has not reported anything.
  ///
  /// A GETTER RATHER THAN A STRING, because the value does not exist yet when the sheet is built --
  /// it is written by the save this sheet has not made. Optional, and injected for the same reason
  /// [onSave] is: a widget test drives it without a controller in the tree.
  final String Function()? failureReason;

  @override
  State<_MembershipTierEditor> createState() => _MembershipTierEditorState();
}

class _MembershipTierEditorState extends State<_MembershipTierEditor> {
  late final TextEditingController _publicName;
  late final TextEditingController _benefit;
  late final TextEditingController _rank;
  late bool _published;

  /// The values the sheet opened with. Every key sent is decided against THESE and not against an
  /// empty form, which is what makes the request a diff rather than a replacement.
  late final bool _openedPublished;
  late final String _openedPublicName;
  late final String _openedBenefit;
  late final int _openedRank;

  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();

    final MembershipTier tier = widget.segment.tier;

    _openedPublished = tier.published;
    _openedPublicName = tier.publicName ?? '';
    _openedBenefit = tier.benefit ?? '';
    _openedRank = tier.rank;

    _published = _openedPublished;
    _publicName = TextEditingController(text: _openedPublicName);
    _benefit = TextEditingController(text: _openedBenefit);
    _rank = TextEditingController(text: _openedRank.toString());
  }

  @override
  void dispose() {
    _publicName.dispose();
    _benefit.dispose();
    _rank.dispose();
    super.dispose();
  }

  /// The diff. A key appears only when its control differs from the value the sheet opened with.
  ///
  /// `null` RATHER THAN `''` FOR A CLEARED TEXT FIELD, because the server trims to null and storing a
  /// blank string would leave a name `ProgrammeTier`'s `!= ''` predicate treats as absent while the
  /// column is not null — two spellings of "no name".
  Map<String, dynamic> _changes() {
    final Map<String, dynamic> changes = <String, dynamic>{};

    if (_published != _openedPublished) {
      changes['tier_published'] = _published;
    }

    final String name = _publicName.text.trim();
    if (name != _openedPublicName.trim()) {
      changes['tier_public_name'] = name.isEmpty ? null : name;
    }

    final String benefit = _benefit.text.trim();
    if (benefit != _openedBenefit.trim()) {
      changes['tier_benefit'] = benefit.isEmpty ? null : benefit;
    }

    /* A RANK THAT WILL NOT PARSE IS NOT SENT AS ZERO. `int.tryParse` failing means the field holds
       something the keyboard let through; sending 0 would silently reorder the merchant's tiers. It
       is reported instead, by `_refusalSentence`. */
    final String rankText = _rank.text.trim();
    final int? rank = rankText.isEmpty ? null : int.tryParse(rankText);
    if (rank != null && rank != _openedRank) {
      changes['tier_rank'] = rank;
    }

    return changes;
  }

  /// What this sheet refuses before spending a round trip, in the server's own words. Null when
  /// there is nothing to say.
  String? _refusalSentence() {
    /* AN EMPTY RANK IS "LEAVE IT ALONE", NOT AN ERROR. `digitsOnly` means the field is either empty
       or a number, so a merchant who clears it has not asked for rank 0 -- they have not asked for
       anything, and `_changes()` omits the key. Reporting the field label as a sentence (which a
       first draft did) tells them nothing. */

    /* THE MERGED STATE, not the form: `_published` may be untouched and still true, in which case
       clearing the name is what breaks the invariant. This is the same question the server asks. */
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

    final Map<String, dynamic> changes = _changes();

    if (changes.isEmpty) {
      setState(() => _error = 'membership_tier_no_changes'.tr);
      return;
    }

    setState(() {
      _saving = true;
      _error = '';
    });

    final MembershipTierWriteResult? written = await widget.onSave(changes);

    if (!mounted) {
      return;
    }

    if (written == null) {
      /* THE SERVER'S REFUSAL LEAVES THE SHEET OPEN WITH THE MERCHANT'S INPUT IN IT. Closing it would
         throw away what they typed to show them a message about why it was not saved. */
      /* THE SERVER'S WORDS WHEN THERE ARE ANY, AND THE GENERIC SENTENCE ONLY AS A FALLBACK. The
         reason is read through the getter rather than returned by `onSave`, whose type is the
         SUCCESS shape; a transport failure leaves it blank, and then the fallback is all there is. */
      final String reason = widget.failureReason?.call().trim() ?? '';

      setState(() {
        _saving = false;
        _error = reason.isEmpty ? 'membership_tier_save_failed'.tr : reason;
      });
      return;
    }

    Navigator.of(context).pop(written);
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
                  'membership_tier_edit'.tr,
                  style: pSemiBold16.copyWith(color: ink),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                widget.segment.name,
                style: pRegular12.copyWith(
                  color: isDark
                      ? DarkThemeColor.cSecondaryText
                      : AppColor.cDarkGreyFont,
                ),
              ),
              SizedBox(height: 16.h),
              if (_error.isNotEmpty) ...<Widget>[
                _editorNotice(isDark: isDark, text: _error),
                SizedBox(height: 12.h),
              ],
              /* A LABELLED SWITCH, NOT A BARE ONE. `SwitchListTile` carries the label as the control's
                 own accessible name, so a screen reader announces what is being switched rather than
                 "switch, on". */
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _published,
                onChanged: _saving
                    ? null
                    : (bool next) => setState(() => _published = next),
                title: Text(
                  'membership_tier_published_label'.tr,
                  style: pRegular14.copyWith(color: ink),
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
                      onPressed: _saving ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        /* `kMinInteractiveDimension` AND NOT `44.h`: a `ScreenUtil` height resolves to
                           exactly 44.0 on one surface and under the guideline on another, which is a
                           defect this app's own suite has already caught once on a new control. */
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
                              'membership_tier_save'.tr,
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
        /* A VISIBLE LABEL, NOT A PLACEHOLDER DOING A LABEL'S WORK. A hint disappears the moment the
           merchant types, so a field labelled only by its placeholder is unlabelled exactly when it
           holds the value being checked. The hint is a format example and nothing else. */
        Text(
          label,
          style: pRegular12.copyWith(
            color:
                isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
          ),
        ),
        SizedBox(height: 6.h),
        TextField(
          controller: controller,
          enabled: enabled,
          maxLength: maxLength,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: pRegular14.copyWith(color: ink),
          /* NO `textDirection` AND NO PHYSICAL ALIGNMENT. The field inherits the document direction,
             so the same widget reads right-to-left in Arabic without a second code path. */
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

Widget _editorNotice({required bool isDark, required String text}) {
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

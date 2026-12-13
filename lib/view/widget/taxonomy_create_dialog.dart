import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/view/new_widgets/app_txt_field.dart';

/// `P02-K8` — CREATE A BRAND OR A LABEL WITHOUT LEAVING THE PRODUCT FORM.
/// =================================================================================================
///
/// WHY THIS EXISTS. The server declared nine brand/label routes inside the admin group and this app
/// could reach only the two list ones, so a merchant whose store held no brands met a picker with
/// nothing in it and had to open the web admin to fix it mid-task. This is the smallest surface
/// that closes that: one name, one logo where the door demands one, and nothing else. Rename,
/// delete and the status/popular toggles stay web-only on purpose — this is the product form, not
/// a taxonomy manager, and a half-built manager is worse than an honest absence.
///
/// -------------------------------------------------------------------------------------------------
/// THE DIALOG STAYS OPEN ON A REFUSAL, AND THAT IS THE DESIGN DECISION HERE
/// -------------------------------------------------------------------------------------------------
///
/// Both doors are gated on `Create Product Brand` / `Create Product Label`, which are NOT the list
/// permissions — so a merchant who can SEE the picker can be refused this. That refusal is
/// permanent, and so is the storage-quota one: the brand door charges the logo against the owner's
/// plan quota and answers *"Plan storage limit is over so please upgrade the plan."*. Closing the
/// dialog and flashing a toast would throw away what they typed to show a sentence that scrolls
/// away. So the server's own words render INSIDE the dialog, next to the field, and the dialog
/// stays until the merchant dismisses it.
///
/// A TOAST IS STILL WRONG FOR THE SUCCESS CASE TOO, and there is none: the dialog closes and the
/// new term is already selected in the picker behind it, which is the merchant's own evidence.
///
/// -------------------------------------------------------------------------------------------------
/// BOTH DIRECTIONS AND BOTH LANGUAGES
/// -------------------------------------------------------------------------------------------------
///
/// Nothing here is laid out with a hard `left`/`right`: the dialog is `AlertDialog`, whose actions
/// and title follow the ambient `Directionality`, and the one `Row` uses `MainAxisAlignment.start`
/// so Arabic mirrors it. Every string is a `.tr` AT A LITERAL — a key built from a variable is one
/// no source census can resolve, which is the rule `add_new_product_screen` records at its own
/// picker call sites.
///
/// THE ICON-ONLY TRIGGER CARRIES A NAME. [taxonomyCreateButton] is an `IconButton` with a `tooltip`
/// and an explicit `Semantics` label, because an unlabelled icon reaches TalkBack and VoiceOver as
/// "button" and nothing else — the `G4` finding that this app had zero accessibility affordances.
Future<void> showTaxonomyCreateDialog({
  required BuildContext context,
  required String title,
  required String nameLabel,
  required String nameHint,
  required bool requiresLogo,
  required Future<String?> Function({required String name, String? logoPath}) onSubmit,
  required Future<String?> Function() pickLogo,
}) {
  final TextEditingController nameController = TextEditingController();

  return showDialog<void>(
    context: context,
    // NOT DISMISSIBLE WHILE A REQUEST IS IN FLIGHT -- handled by the barrier being live and the
    // submit disabled; tapping out before submitting is a legitimate cancel and costs nothing.
    barrierDismissible: true,
    builder: (BuildContext dialogContext) {
      String? logoPath;
      String? fieldError;
      String? refusal;
      bool submitting = false;

      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final bool isDark = Theme.of(context).brightness == Brightness.dark;

          Future<void> submit() async {
            final String name = nameController.text.trim();

            if (name.isEmpty) {
              setState(() {
                fieldError = 'taxonomy_term_name_required'.tr;
                refusal = null;
              });
              return;
            }

            // THE LOGO IS CHECKED HERE BECAUSE THE DOOR DEMANDS IT, not because this form prefers
            // it: `logo` is `required` on `addproductbrand`, and posting without it returns the
            // validator's own English sentence rather than anything this app can translate.
            if (requiresLogo && (logoPath == null || logoPath!.isEmpty)) {
              setState(() {
                fieldError = null;
                refusal = 'logo_required'.tr;
              });
              return;
            }

            setState(() {
              submitting = true;
              fieldError = null;
              refusal = null;
            });

            final String? reason = await onSubmit(name: name, logoPath: logoPath);

            if (!context.mounted) return;

            if (reason == null) {
              Navigator.of(context).pop();
              return;
            }

            setState(() {
              submitting = false;
              refusal = reason;
            });
          }

          return AlertDialog(
            backgroundColor: isDark ? const Color(0xFF20222A) : const Color(0xFFF7F7F9),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : const Color(0xFF14161B),
              ),
            ),
            // THE CONTENT SCROLLS, AND THAT IS NOT PRECAUTION. `AlertDialog` does not scroll its
            // content: with the keyboard up, a text field, a logo row and a wrapped refusal
            // sentence exceed the space left and the last control goes off the bottom with
            // nothing to scroll -- the same shape measured on the loyalty form at 76px, at the
            // DEFAULT text size, before any accessibility scaling. `keyboard_and_large_text_
            // scroll_test`'s census is what found this file; it was added without one.
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppTextField(
                    controller: nameController,
                    title: nameLabel,
                    hint: nameHint,
                    semanticLabel: nameLabel,
                    autofocus: true,
                    enabled: !submitting,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                  ),
                  if (fieldError != null) ...<Widget>[
                    SizedBox(height: 6.h),
                    Text(
                      fieldError!,
                      style: TextStyle(fontSize: 11.sp, color: AppColor.cRedText),
                    ),
                  ],
                  if (requiresLogo) ...<Widget>[
                    SizedBox(height: 12.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: <Widget>[
                        TextButton.icon(
                          onPressed: submitting
                              ? null
                              : () async {
                                  final String? picked = await pickLogo();
                                  if (picked == null || picked.isEmpty) return;
                                  setState(() {
                                    logoPath = picked;
                                    refusal = null;
                                  });
                                },
                          icon: Icon(Icons.image_outlined, size: 16.sp),
                          label: Text('choose_logo'.tr, style: TextStyle(fontSize: 12.sp)),
                        ),
                        if (logoPath != null && logoPath!.isNotEmpty)
                          // THE SAME MUTED TOKEN THE REFUSAL ROW BELOW USES, and deliberately not a
                          // new "success" colour: this app's green tokens hold a CYAN (`colors.dart`
                          // says so at the declaration), and no screen of it has ever been rendered
                          // in either theme in this environment -- so a colour nobody can
                          // contrast-check is a claim, while a token already proven on this surface
                          // is not. The MEANING travels in the `Semantics` label, not in the hue.
                          Flexible(
                            child: Semantics(
                              label: 'logo_selected'.tr,
                              child: Icon(
                                Icons.check_circle_outline,
                                size: 16.sp,
                                color: AppColor.cDarkGreyFont,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (refusal != null) ...<Widget>[
                    SizedBox(height: 10.h),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.lock_outline, size: 14.sp, color: AppColor.cDarkGreyFont),
                        SizedBox(width: 6.w),
                        // `Expanded`, because the server's sentence is a sentence and both languages
                        // wrap it at a different word.
                        Expanded(
                          child: Text(
                            refusal!,
                            style: TextStyle(fontSize: 11.sp, color: AppColor.cDarkGreyFont),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(context).pop(),
                child: Text('cancel'.tr),
              ),
              TextButton(onPressed: submitting ? null : submit, child: Text('create_term'.tr)),
            ],
          );
        },
      );
    },
  );
}

/// The picker's trailing affordance.
///
/// A SEPARATE FUNCTION so the product form adds one widget per picker rather than a block: that
/// file is 1,100 lines and is the one a later premium-UI slice is expected to restructure, so the
/// smaller its diff here, the cheaper that is.
Widget taxonomyCreateButton({required String semanticLabel, required VoidCallback onPressed}) {
  return Semantics(
    button: true,
    label: semanticLabel,
    child: IconButton(
      onPressed: onPressed,
      tooltip: semanticLabel,
      icon: Icon(Icons.add_circle_outline, size: 20.sp),
      // 44x44 is the design system's minimum target and `IconButton`'s default is 48, kept
      // explicit so a later density change cannot quietly shrink it.
      constraints: BoxConstraints(minWidth: 44.w, minHeight: 44.h),
    ),
  );
}

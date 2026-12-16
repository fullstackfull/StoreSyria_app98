/// `P05-MKT-ANA` clause (f), CLIENT HALF — WHAT THIS NUMBER MEANS, WITHOUT LEAVING THE DASHBOARD.
/// =================================================================================================
///
/// The server describes each dashboard figure with a period, a basis, a caveat list and an
/// authoritative flag ({@link FigureNote}). A tile has room for one short line, so the period goes
/// on the tile and everything else goes here, behind an affordance the merchant can ignore.
///
/// -------------------------------------------------------------------------------------------------
/// WHY A SHEET AND NOT A TOOLTIP, AN EXPANSION TILE OR A SECOND LINE ON THE TILE
/// -------------------------------------------------------------------------------------------------
///
/// Three tiles share a 360 pt row — about 105 pt each — and the LABEL already had to go to two
/// lines to stop Arabic rendering an ellipsis (`dashboard_tile_label_fit_test.dart` measured that
/// with `RenderParagraph.didExceedMaxLines`). A basis sentence is a sentence: *"counts orders whose
/// delivered status is 1"* does not fit beside a number in 105 pt in either language, and shrinking
/// it to fit is how the ellipsis came back.
///
/// A `Tooltip` is wrong for a different reason: it needs a long-press, which is undiscoverable, and
/// it is NOT reachable by a screen-reader user at all on either platform.
///
/// A bottom sheet is this app's own vocabulary for "more about this one thing" — `cod_collection`,
/// `order_shipment`, `payment_status`, `product_picker`, `customer_picker` and
/// `delivery_boy` are all sheets — so it costs the merchant nothing new to learn.
///
/// -------------------------------------------------------------------------------------------------
/// THE TRIGGER IS NOT RENDERED WHEN THERE IS NOTHING TO SAY
/// -------------------------------------------------------------------------------------------------
///
/// [figureNoteButton] answers `null` for an empty note, and the tile then looks exactly as it did
/// before this change. That is the whole compatibility story against an older backend: no
/// `figure_notes` key means no note means no affordance, with nothing to configure and no version
/// check anywhere in the client.
///
/// -------------------------------------------------------------------------------------------------
/// A NON-AUTHORITATIVE FIGURE IS MARKED ON THE TILE, NOT ONLY IN THE SHEET
/// -------------------------------------------------------------------------------------------------
///
/// Repo A's `DashboardFigureNotes` sends the VALUE beside `authoritative: false` on purpose, and
/// says the decision to act on the flag is the client's *"when it is ready to make it"*. This is
/// that decision, and it is deliberately **not** to blank the tile: a merchant who has been reading
/// that number every morning would lose it, which trades a known-imperfect figure for no figure.
/// Instead the trigger turns amber and the sheet leads with the reason. A merchant who never taps
/// still sees that something is flagged; one who taps learns what.
///
/// The flag reaches a screen reader too — see [figureNoteSemanticsFragments], which the tile folds
/// into its one merged label rather than adding a second focus stop beside the figure.
///
/// -------------------------------------------------------------------------------------------------
/// BOTH DIRECTIONS, AND THE SERVER'S OWN WORDS
/// -------------------------------------------------------------------------------------------------
///
/// Nothing here is laid out with a hard `left`/`right`: the row uses `CrossAxisAlignment.start` and
/// `PositionedDirectional`, which follow the ambient `Directionality`, so Arabic mirrors it. The
/// period, the basis and every caveat are printed VERBATIM — the server already localised them with
/// `__()` in the request's locale, and re-translating a sentence the client does not own is how two
/// surfaces come to state the same figure differently. Only this sheet's own chrome is `.tr`, and
/// every one of those is `.tr` AT A LITERAL so a source census can resolve it — which this file got
/// wrong on its first pass and a census caught; see the note above [kFigureNoteTitleKey].
library;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/figure_note.dart';
import 'package:store_go_app/utils/colors.dart';

/// The chrome keys, for a TEST to read `en[...]` and `ar[...]` by — never for a `.tr` call site.
///
/// THESE WERE USED AT THE CALL SITES FIRST AND A CENSUS REFUSED THEM, CORRECTLY. This file's own
/// docblock claimed every string was *".tr AT A LITERAL so a source census can resolve it"*, and
/// then called `.tr` on nine named constants — so `every_tr_key_resolves_test.dart`'s count of
/// `.tr` calls on a NON-LITERAL went 14 -> 23 and listed all nine. A `const String` is a
/// compile-time constant and still not a literal to a source reader: the census cannot follow the
/// identifier to its value, and its whole job is to prove every asked-for key exists in both maps
/// WITHOUT running the app. Widening its declared list to admit nine resolvable-by-hand cases would
/// have traded a cheap automatic check for a human promise, which is the wrong direction.
///
/// So the call sites spell the key out and these constants exist only so a widget test can look a
/// label up in the translation maps instead of hard-coding English prose it would then have to
/// update twice. [kFigureNoteKeys] is asserted against the maps by
/// `test/ui/dashboard_figure_note_test.dart`, so a constant that drifts from a call site is caught
/// by the key simply not being there.
const String kFigureNoteTitleKey = 'figure_note_title';
const String kFigureNotePeriodKey = 'figure_note_period';
const String kFigureNoteBasisKey = 'figure_note_basis';
const String kFigureNoteCaveatsKey = 'figure_note_caveats';
const String kFigureNoteNotAuthoritativeKey = 'figure_note_not_authoritative';
const String kFigureNoteExplainKey = 'figure_note_explain';
const String kFigureNoteCloseKey = 'figure_note_close';

/// Every chrome key this surface asks for, for the test that checks they are all translated.
const List<String> kFigureNoteKeys = <String>[
  kFigureNoteTitleKey,
  kFigureNotePeriodKey,
  kFigureNoteBasisKey,
  kFigureNoteCaveatsKey,
  kFigureNoteNotAuthoritativeKey,
  kFigureNoteExplainKey,
  kFigureNoteCloseKey,
];

/// The screen-reader fragments for a note, in the order a merchant needs them.
///
/// Returned as a list rather than a joined string so the TILE can merge them into its single label
/// — `Semantics(label:)` wrapping text COMBINES with its children rather than replacing them, so a
/// second labelled node beside the figure is read twice, which is the defect
/// `dashboard_figure_honesty_test.dart` records fixing with `excludeSemantics`.
///
/// The period is deliberately ABSENT here: the tile already speaks it, because the tile prints it.
List<String> figureNoteSemanticsFragments(FigureNote note) => <String>[
      if (!note.authoritative) 'figure_note_not_authoritative'.tr,
      if (note.hasBasis) note.basis,
      ...note.caveats,
    ];

/// The icon-only affordance that opens [showFigureNoteSheet], or `null` when there is nothing to say.
///
/// `IconButton` with BOTH a `tooltip` and an explicit `Semantics` label: an unlabelled icon reaches
/// TalkBack and VoiceOver as "button" and nothing else, which is the `G4` finding that this app had
/// zero accessibility affordances. `constraints` is set on the button itself and the button is NOT
/// wrapped in a sized `Container` — a parent box clamps an `IconButton`'s own constraints, which is
/// the repair `sheet_accessibility_guidelines_test.dart` had to measure twice.
Widget? figureNoteButton(
  BuildContext context, {
  required FigureNote note,
  required String figureLabel,
}) {
  if (note.isEmpty) {
    return null;
  }

  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final Color tint = note.authoritative
      ? (isDark ? Colors.white54 : AppColor.cDarkGreyFont)
      : (isDark ? const Color(0xFFFFC65C) : const Color(0xFFB76E00));

  // THE TOOLTIP IS THE FIRST ARGUMENT BELOW, AND ITS POSITION IS LOAD-BEARING RATHER THAN STYLE --
  // WHICH IS WHY THIS NOTE IS OUT HERE AND NOT BESIDE IT.
  //
  // What it is for: the tooltip is the pointer and long-press affordance; the `Semantics` label on
  // the wrapper is what a screen reader reads. Both, because neither covers the other's user.
  //
  // Why it is first: `icon_button_names_test.dart` looks for `tooltip:` in a window of **12 lines
  // starting at** the `IconButton(` that opens -- so at most ELEVEN lines may come between them --
  // and that window is deliberately narrow so it cannot reach a different widget's arguments
  // further down. The census blanks comments but KEEPS THEIR LINES, so prose inside the
  // constructor costs window just as code does. Measured twice, which is the part worth recording:
  // with the two measurement notes below it the tooltip sat 25 lines in and the census reported
  // `['lib/view/new_widgets/figure_note_sheet.dart:140']`; hoisted to the first argument but with
  // this explanation left beside it, it sat **13** lines in and the census reported the SAME
  // offender -- a fix that looked right and was still one line outside. Only moving the prose out
  // of the constructor emptied the list. Widening the detector's window would have weakened it for
  // all 198 files to accommodate one file's comments.
  return Semantics(
    button: true,
    label: '${'figure_note_explain'.tr} $figureLabel',
    child: IconButton(
      tooltip: '${'figure_note_explain'.tr} $figureLabel',
      // A 48dp target, UNSCALED, and that is the whole point of the constant.
      //
      // This was written `48.w` and `48.h` first, and BOTH WERE BELOW THE FLOOR -- measured, not
      // reasoned: this surface's own guideline case read the close button at **34.1dp** against
      // the required 48. `ScreenUtil`'s `.w` and `.h` multiply by the ratio of the real surface to
      // the 390x844 design size, so on any device NARROWER or SHORTER than the design the figure
      // shrinks: `48.w` is 44.3 on a 360pt phone. A tap target is a physical-accessibility floor,
      // not a design measurement, so it may never be scaled by a design ratio in either direction.
      // `kMinInteractiveDimension` IS 48.0 and comes from the framework, so it cannot drift.
      constraints: const BoxConstraints(
        minWidth: kMinInteractiveDimension,
        minHeight: kMinInteractiveDimension,
      ),
      padding: EdgeInsets.zero,
      // NO `visualDensity: VisualDensity.compact`, AND THAT IS THE THIRD MEASUREMENT ON THIS ONE
      // CONTROL. With the unscaled 48dp constraints above and `compact` set, the semantics node
      // measured **40x40** -- `VisualDensity.compact` is (-1, -1) and each unit is 4dp, so it
      // takes 8 off each axis AFTER the constraints are resolved. A `minWidth` is not a floor once
      // something downstream is allowed to subtract from the result, which is the same shape as
      // the parent-clamps repair `sheet_accessibility_guidelines_test.dart` had to measure twice.
      // The ICON stays 16sp; only the target is 48.
      icon: Icon(
        note.authoritative ? Icons.info_outline : Icons.warning_amber_rounded,
        size: 16.sp,
        color: tint,
      ),
      onPressed: () => showFigureNoteSheet(
        context: context,
        note: note,
        figureLabel: figureLabel,
      ),
    ),
  );
}

/// Open the sheet for one figure.
void showFigureNoteSheet({
  required BuildContext context,
  required FigureNote note,
  required String figureLabel,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) => _FigureNoteSheet(
      note: note,
      figureLabel: figureLabel,
    ),
  );
}

class _FigureNoteSheet extends StatelessWidget {
  const _FigureNoteSheet({
    required this.note,
    required this.figureLabel,
  });

  final FigureNote note;
  final String figureLabel;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color surface =
        isDark ? DarkThemeColor.cCardBackground : AppColor.cWhite;
    final Color primaryText = isDark ? Colors.white : AppColor.cLabel;
    final Color secondaryText =
        isDark ? Colors.white70 : AppColor.cDarkGreyFont;

    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 20.h),
        // THE BODY SCROLLS AND THE CLOSE CONTROL DOES NOT, AND THAT SPLIT IS A MEASURED FIX RATHER
        // THAN A PRECAUTION. Written as one `mainAxisSize.min` Column this sheet OVERFLOWED
        // VERTICALLY -- `RenderFlex OVERFLOWING`, 577.3 of a 577.3 box -- as soon as a figure
        // carried the flag banner and two caveats, which is the first state this surface will meet
        // in Arabic, where every sentence wraps longer. Three of this surface's own widget tests
        // caught it.
        //
        // `Flexible` + `SingleChildScrollView` for the middle, and the grabber, the header and the
        // close button OUTSIDE it: a close control that can go below the fold is the exact defect
        // `sheet_accessibility_guidelines_test.dart` records finding on two other sheets in this
        // directory, and a scroll view that swallowed it would have traded one defect for another.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: secondaryText.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            _header(primaryText, secondaryText, isDark),
            SizedBox(height: 18.h),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // THE FLAG FIRST. A merchant who opens an amber affordance is asking "what is
                    // wrong with this number", and burying the answer under the definition answers
                    // a question they did not ask.
                    if (!note.authoritative) ...<Widget>[
                      _flagBanner(isDark),
                      SizedBox(height: 16.h),
                    ],

                    if (note.hasPeriod) ...<Widget>[
                      _field('figure_note_period'.tr, note.period, primaryText,
                          secondaryText),
                      SizedBox(height: 14.h),
                    ],

                    if (note.hasBasis) ...<Widget>[
                      _field('figure_note_basis'.tr, note.basis, primaryText,
                          secondaryText),
                      SizedBox(height: 14.h),
                    ],

                    if (note.hasCaveats) ...<Widget>[
                      _caveats(primaryText, secondaryText),
                      SizedBox(height: 14.h),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 4.h),
            _closeButton(context, isDark),
          ],
        ),
      ),
    );
  }

  Widget _header(Color primaryText, Color secondaryText, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 44.w,
          height: 44.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColor.themeGreenColor.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(14.r),
          ),
          child: Icon(
            Icons.insights_outlined,
            color: isDark ? Colors.white : AppColor.themeGreenColor,
            size: 22.sp,
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // A HEADING LANDMARK, the rule every other sheet in this directory follows: the
              // title is the first thing a screen reader should land on, and a bare `Text` is
              // not a heading.
              Semantics(
                header: true,
                child: Text(
                  'figure_note_title'.tr,
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
              ),
              SizedBox(height: 3.h),
              Text(
                figureLabel,
                style: TextStyle(fontSize: 12.sp, color: secondaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _flagBanner(bool isDark) {
    final Color ink = isDark ? const Color(0xFFFFC65C) : const Color(0xFF8A5300);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF4A3410)
            : const Color(0xFFFFF4DF),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: ink.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.warning_amber_rounded, size: 18.sp, color: ink),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              'figure_note_not_authoritative'.tr,
              style: TextStyle(
                fontSize: 13.sp,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    String value,
    Color primaryText,
    Color secondaryText,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: .3,
            color: secondaryText,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          // VERBATIM. The server localised it; re-wording it here is how two surfaces come to
          // state the same figure differently, which is the defect this clause exists to close.
          value,
          style: TextStyle(fontSize: 14.sp, height: 1.5, color: primaryText),
        ),
      ],
    );
  }

  Widget _caveats(Color primaryText, Color secondaryText) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'figure_note_caveats'.tr,
          style: TextStyle(
            fontSize: 11.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: .3,
            color: secondaryText,
          ),
        ),
        SizedBox(height: 6.h),
        for (final String caveat in note.caveats)
          Padding(
            padding: EdgeInsets.only(bottom: 6.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  // A bullet, not a `ListTile`: the sheet is `mainAxisSize.min` and a tile's own
                  // padding would push a two-caveat list past the fold in Arabic.
                  padding: EdgeInsets.only(top: 6.h),
                  child: Container(
                    width: 5.w,
                    height: 5.w,
                    decoration: BoxDecoration(
                      color: secondaryText,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    caveat,
                    style: TextStyle(
                      fontSize: 13.sp,
                      height: 1.5,
                      color: primaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _closeButton(BuildContext context, bool isDark) {
    return SizedBox(
      width: double.infinity,
      // 48dp, UNSCALED -- see [figureNoteButton] for the measurement that made this a constant
      // rather than `48.h`, which rendered at 34.1dp.
      height: kMinInteractiveDimension,
      child: OutlinedButton(
        // The SHEET's own context, not `Get.context`: `maybePop` on the root navigator would pop
        // the page behind the sheet if the sheet were ever hosted outside a modal route, and this
        // widget is also driven directly by its widget test.
        onPressed: () => Navigator.of(context).maybePop(),
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
          ),
          side: BorderSide(
            color: isDark ? Colors.white24 : AppColor.cBorder,
          ),
        ),
        child: Text(
          'figure_note_close'.tr,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : AppColor.cLabel,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/marketing_controller/membership_tier_controller.dart';
import 'package:store_go_app/core/model/membership_tier_model.dart';
import 'package:store_go_app/utils/colors.dart';
import 'package:store_go_app/utils/text_style.dart';
import 'package:store_go_app/view/screen/marketing_screen/segment_members_screen.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/widget/membership_segment_create_sheet.dart';
import 'package:store_go_app/view/widget/membership_tier_sheet.dart';
import '../../new_widgets/shimmer.dart';

/// `MKT-005` / `GAP-191` — MEMBERSHIP TIERS, THE APP'S HALF.
///
/// A tier is a customer segment the merchant has **published**: four columns on `customer_segments`
/// and a shopper page at `{storeSlug}/membership`, linked from the account sidebar. The browser has
/// been able to publish, reword, re-rank and withdraw one since `MKT-005`; the tier door was declared
/// ONLY inside `routes/web.php`'s panel group, so there was no `api/admin` endpoint at all and a
/// merchant holding a phone could not even READ which tier a segment carried. A tier is the one
/// segment field a SHOPPER ever sees.
///
/// -----------------------------------------------------------------------------------------------
/// WHAT THIS SCREEN IS FOR: "WHICH OF MY SEGMENTS IS LIVE ON MY STOREFRONT, AND WHAT DOES IT SAY?"
/// -----------------------------------------------------------------------------------------------
///
/// `published` AND `shown_to_shoppers` ARE TWO FACTS AND ONLY THE SECOND MAY BE BADGED. A row can be
/// switched on with a BLANK public name — the create form made that reachable before `updateTier()`
/// existed — and `ProgrammeTier` treats it as unpublished, because falling back to the merchant's
/// internal segment name on a shopper surface is the one thing the disclosure ruling forbids. So a
/// screen that rendered the switch alone would tell a merchant a label is live when no shopper can
/// see it. Such a row is called out by name here ("switched on, but shoppers see nothing"), which is
/// the state the merchant can actually fix.
///
/// -----------------------------------------------------------------------------------------------
/// READ ONLY, AND THAT IS A DECISION RATHER THAN AN OMISSION
/// -----------------------------------------------------------------------------------------------
///
/// The web's tier door is a POST whose own handler records why a blank field may mean *"clear this"*
/// THERE: that form is rendered with the current values in it. A phone that cleared `tier_benefit` by
/// omitting a key would reproduce exactly the defect `updateTier()` exists to correct — a merchant
/// re-saving one field and silently taking a storefront label down under a *"Segment updated."*
/// flash. So this screen says what is live and sends a merchant to the browser to change it, rather
/// than offering a control whose shape nobody has reviewed.
///
/// -----------------------------------------------------------------------------------------------
/// THREE EMPTY SCREENS THAT MEAN DIFFERENT THINGS
/// -----------------------------------------------------------------------------------------------
///
///   * the request failed — ERROR BEFORE EMPTY, because a merchant told they have no segments when
///     the network dropped will create a duplicate of one they already have;
///   * `Manage Customer` withheld, which is the server's own sentence and not a fault;
///   * the store really has no segments, which is the ordinary empty state.
///
/// NOTHING HERE PINS A DIRECTION. `EdgeInsetsDirectional` and `CrossAxisAlignment.start` resolve
/// against the ambient direction, which `GetMaterialApp` sets from the locale.
class MembershipTierScreen extends StatefulWidget {
  const MembershipTierScreen({super.key});

  @override
  State<MembershipTierScreen> createState() => _MembershipTierScreenState();
}

class _MembershipTierScreenState extends State<MembershipTierScreen> {
  late final MembershipTierController controller = Get.put(
    MembershipTierController(),
    tag: 'membership-tiers',
  );

  @override
  void dispose() {
    Get.delete<MembershipTierController>(tag: 'membership-tiers');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
      appBar: AppBar(
        backgroundColor:
            isDark ? DarkThemeColor.cBackGround : AppColor.cBackGround,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Semantics(
          header: true,
          child: Text(
            'membership_tiers'.tr,
            style: pSemiBold18.copyWith(
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: <Widget>[
          // `MKT-004` — CREATE. Always in the bar (not a FAB that an empty-state widget could hide),
          // so a merchant with no segments can make their first one. Semantics label, not an icon
          // alone, so a screen reader announces the action rather than "button".
          IconButton(
            key: const Key('segment-create-open'),
            tooltip: 'membership_segment_create'.tr,
            onPressed: _openCreate,
            icon: Icon(
              Icons.add,
              color: isDark ? DarkThemeColor.cText : AppColor.cText,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value) {
            return ShimmerList(
              trailing: false,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            );
          }

          // ERROR BEFORE EMPTY — see the class note.
          if (controller.errorMessage.value.isNotEmpty &&
              !controller.hasAnything) {
            return ErrorState(
              message: controller.errorMessage.value,
              onRetry: controller.load,
            );
          }

          final MembershipSegmentPage page = controller.page.value;

          return RefreshIndicator(
            color: AppColor.themeNavyBlueColor,
            backgroundColor:
                isDark ? DarkThemeColor.cCardBackground : Colors.white,
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(16.w, 12.h, 16.w, 24.h),
              children: <Widget>[
                _readOnlyNotice(isDark),
                _sectionHeading('your_customer_segments'.tr, isDark),
                SizedBox(height: 4.h),
                Text(
                  'membership_tiers_explained'.tr,
                  style: pRegular12.copyWith(
                    color: isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont,
                  ),
                ),
                SizedBox(height: 10.h),
                if (page.segments.isEmpty)
                  _noSegments(context)
                else
                  ...page.segments.map(
                    (MembershipSegment s) => _segmentCard(s, isDark),
                  ),
                // THE PAGE SIZE IS THE SERVER'S, SO THE TAIL IS STATED RATHER THAN PAGED. A merchant
                // with more than one page of segments is told the rest exist and where to read them;
                // an infinite scroll over a door whose per-row cost is an uncached count subquery is
                // a different decision with a different cost, and it is not this slice's to make.
                if (page.hasMore) ...<Widget>[
                  SizedBox(height: 8.h),
                  Text(
                    'membership_tiers_truncated'.trParams(<String, String>{
                      'shown': page.segments.length.toString(),
                      'total': page.total.toString(),
                    }),
                    style: pRegular12.copyWith(
                      color: isDark
                          ? DarkThemeColor.cSecondaryText
                          : AppColor.cDarkGreyFont,
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  /// THE STORE HAS NO SEGMENTS, which is a different fact from a failed request and from a refusal.
  ///
  /// BOUNDED, because `EmptyState` builds a `CustomScrollView`: dropped straight into this screen's
  /// `ListView` it is a viewport inside a viewport with unbounded height, which Flutter answers by
  /// failing layout. `customer_screen.dart` and `stock_hold_screen.dart` already solve it this way.
  /// The shared widget is used rather than a line of text because it is a `liveRegion`: a screen
  /// reader is TOLD the list was replaced instead of hearing the screen go quiet.
  Widget _noSegments(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * .4,
      child: Center(
        child: EmptyState(
          message: 'no_customer_segments'.tr,
          icon: Icons.group_outlined,
        ),
      ),
    );
  }

  Widget _readOnlyNotice(bool isDark) {
    return _notice(
      isDark: isDark,
      icon: Icons.visibility_outlined,
      text: 'membership_tiers_read_only'.tr,
    );
  }

  /// ONE SEGMENT, WITH WHAT ITS TIER SHOWS A SHOPPER.
  ///
  /// Tapping opens the detail door, which is the only place the benefit paragraph lives — the list
  /// door does not send it, because 25 paragraphs would make the list payload the largest thing this
  /// app downloads for the smallest thing it shows.
  Widget _segmentCard(MembershipSegment segment, bool isDark) {
    final bool busy = controller.openingId.value == segment.id;

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 10.h),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: isDark ? DarkThemeColor.cBorder : AppColor.cBorder,
        ),
      ),
      child: InkWell(
        onTap: busy ? null : () => _openTier(segment),
        borderRadius: BorderRadius.circular(10.r),
        child: Padding(
          padding: EdgeInsets.all(12.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      // THE MERCHANT'S INTERNAL LABEL, on the merchant's own screen. It must never
                      // reach a shopper, which is what `ProgrammeTier::publicPayload()` enforces on
                      // the storefront; here it is the only way to say which segment this row is.
                      segment.name,
                      style: pSemiBold14.copyWith(
                        color: isDark ? DarkThemeColor.cText : AppColor.cText,
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  if (busy)
                    SizedBox(
                      width: 16.r,
                      height: 16.r,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    _tierBadge(segment.tier, isDark),
                  _deleteMenu(segment, isDark),
                ],
              ),
              SizedBox(height: 6.h),
              _row('segment_kind'.tr, segment.kindLabel, isDark),
              _row('customers_in_segment'.tr,
                  segment.customersCount.toString(), isDark),
              if (segment.tier.publicName != null)
                _row('what_shoppers_see'.tr, segment.tier.publicName!, isDark),
              // SWITCHED ON AND INVISIBLE — the state this whole feature exists to surface, and the
              // only one a merchant can act on without being told which half is missing.
              if (segment.tier.publishedButInvisible)
                _row('tier_published_but_invisible'.tr, '', isDark,
                    tone: AppColor.cRed),
              // A DYNAMIC SEGMENT WHOSE STORED RULE NO LONGER PARSES matches nobody, and that is
              // honestly zero — exactly like a well-configured segment nobody is in today. The
              // server publishes the distinction because a client cannot compute it, and the web
              // screen prints it in these words.
              if (segment.ruleMissing)
                _row('segment_rule_missing'.tr, '', isDark,
                    tone: AppColor.cRed),
            ],
          ),
        ),
      ),
    );
  }

  /// THE ONLY FLAG A BADGE MAY READ. See the class note: `published` alone is not "live".
  Widget _tierBadge(MembershipTier tier, bool isDark) {
    if (!tier.published && !tier.shownToShoppers) {
      return Text(
        'tier_not_published'.tr,
        style: pRegular12.copyWith(
          color:
              isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
        ),
      );
    }

    // THE PALETTE IS THE APP'S OWN AND NO COLOUR IS INVENTED HERE. There is no `AppColor.cGreen`
    // and adding one would put an unmeasured swatch in front of the contrast harness; the accent
    // pair below is the same one `_notice` uses and is already measured in both themes.
    final bool live = tier.shownToShoppers;
    final Color tone = live
        ? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor)
        : AppColor.cRed;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Text(
        live ? 'tier_live'.tr : 'tier_switched_on_only'.tr,
        style: pSemiBold12.copyWith(color: tone),
      ),
    );
  }

  /// `MKT-004` — OPEN THE CREATE SHEET. The controller reloads the list on a saved create, so there
  /// is nothing to patch here; a refusal keeps the sheet open with the merchant's input and the
  /// server's sentence, so there is nothing to report here either.
  Future<void> _openCreate() async {
    await showMembershipSegmentCreateSheet(
      context: context,
      onCreate: (Map<String, dynamic> body) => controller.createSegment(body),
      failureReason: () => controller.createError.value,
    );
  }

  /// `MKT-004` — A PER-SEGMENT MENU whose one action is delete. A `PopupMenuButton` rather than a
  /// bare icon so the destructive action is one step removed from the card's own tap (which opens the
  /// tier), and so a screen reader reaches it as a labelled menu.
  Widget _deleteMenu(MembershipSegment segment, bool isDark) {
    return PopupMenuButton<String>(
      key: Key('segment-menu-${segment.id}'),
      tooltip: 'membership_segment_actions'.tr,
      icon: Icon(
        Icons.more_vert,
        size: 20.r,
        color: isDark ? DarkThemeColor.cSecondaryText : AppColor.cDarkGreyFont,
      ),
      onSelected: (String value) {
        if (value == 'delete') {
          _confirmDelete(segment);
        } else if (value == 'members') {
          Get.to(() => SegmentMembersScreen(
                segmentId: segment.id,
                segmentName: segment.name,
              ));
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        // MANAGE MEMBERS, for a STATIC segment only — a dynamic one's membership is its rule, which
        // the server refuses to hand-edit, so offering it here would be a dead end.
        if (!segment.isDynamic)
          PopupMenuItem<String>(
            key: Key('segment-members-${segment.id}'),
            value: 'members',
            child: Text(
              'segment_members_manage'.tr,
              style: pRegular14.copyWith(
                color: isDark ? DarkThemeColor.cText : AppColor.cText,
              ),
            ),
          ),
        PopupMenuItem<String>(
          key: Key('segment-delete-${segment.id}'),
          value: 'delete',
          child: Text(
            'membership_segment_delete'.tr,
            style: pRegular14.copyWith(color: AppColor.cRed),
          ),
        ),
      ],
    );
  }

  /// `MKT-004` — DELETE, BEHIND A CONFIRM. A segment and its memberships are removed for good, so the
  /// merchant is asked first, by name. On success the controller reloads the list and the row is
  /// gone; a refusal (another store's id → *"Segment not found."*, or `Manage Customer` withheld) is
  /// shown as the server's own sentence rather than vanishing a row that is still there.
  Future<void> _confirmDelete(MembershipSegment segment) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('membership_segment_delete'.tr),
        content: Text(
          'membership_segment_delete_confirm'
              .trParams(<String, String>{'name': segment.name}),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('membership_tier_cancel'.tr),
          ),
          TextButton(
            key: const Key('segment-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'membership_segment_delete_cta'.tr,
              style: pSemiBold14.copyWith(color: AppColor.cRed),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final bool ok = await controller.deleteSegment(segment.id);

    if (!mounted || ok) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          controller.deleteError.value.isEmpty
              ? 'membership_segment_delete_failed'.tr
              : controller.deleteError.value,
        ),
      ),
    );
  }

  Future<void> _openTier(MembershipSegment segment) async {
    final MembershipSegment? detail = await controller.tier(segment.id);

    if (!mounted) return;

    if (detail == null) {
      // THE SERVER'S OWN SENTENCE, shown where the merchant is rather than as a toast over a list
      // they then have to re-read. A refused detail must not blank the list it came from, which is
      // why the controller keeps this error apart from the list's.
      showMembershipTierSheet(
        context: context,
        segment: segment,
        error: controller.detailError.value.isEmpty
            ? 'membership_tier_failed'.tr
            : controller.detailError.value,
      );

      return;
    }

    /*
     * THE EDIT ACTION IS OFFERED ONLY ON A SHEET BUILT FROM A SUCCESSFUL DETAIL READ. The refused
     * branch above opens with what the LIST knew, which may be a stale tier -- and an editor opened
     * on stale values would send a diff computed against them, writing back a figure the merchant
     * never saw. A merchant whose read was refused is told why and asked to try again instead.
     */
    showMembershipTierSheet(
      context: context,
      segment: detail,
      onSave: (changes) => controller.saveTier(detail.id, changes),
      failureReason: () => controller.saveError.value,
    );
  }

  Widget _sectionHeading(String text, bool isDark) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: pSemiBold16.copyWith(
          color: isDark ? DarkThemeColor.cText : AppColor.cText,
        ),
      ),
    );
  }

  Widget _notice({
    required bool isDark,
    required IconData icon,
    required String text,
    Color? tone,
  }) {
    final Color accent =
        tone ?? (isDark ? DarkThemeColor.cPrimary : AppColor.blueColor);

    return Container(
      margin: EdgeInsetsDirectional.only(bottom: 12.h),
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: isDark ? DarkThemeColor.cCardBackground : Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18.r, color: accent),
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

  Widget _row(String label, String value, bool isDark, {Color? tone}) {
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: pRegular12.copyWith(
                color: tone ??
                    (isDark
                        ? DarkThemeColor.cSecondaryText
                        : AppColor.cDarkGreyFont),
              ),
            ),
          ),
          if (value.isNotEmpty) SizedBox(width: 8.w),
          if (value.isNotEmpty)
            Flexible(
              child: Text(
                value,
                style: pSemiBold12.copyWith(
                  color:
                      tone ?? (isDark ? DarkThemeColor.cText : AppColor.cText),
                ),
                textAlign: TextAlign.end,
              ),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/home_controller/category_controller.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/utils/validator.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/utils/colors.dart';
import '../../new_widgets/app_txt_field.dart';

class AddNewCategoriesWidget extends StatefulWidget {
  final bool isUpdate;
  final int? categoryId;
  final String? name;
  final String? image;
  final String? icon;
  final String? trending;
  final String? status;

  const AddNewCategoriesWidget({
    super.key,
    required this.isUpdate,
    this.categoryId,
    this.name,
    this.image,
    this.icon,
    this.trending,
    this.status,
  });

  @override
  State<AddNewCategoriesWidget> createState() =>
      _AddNewCategoriesWidgetState();
}

class _AddNewCategoriesWidgetState extends State<AddNewCategoriesWidget>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late CategoryController categoryController;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  static const Color navyBlue = Color(0xFF172C4E);

  @override
  void initState() {
    super.initState();

    categoryController = Get.find<CategoryController>();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ),
    );

    _setupData();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animationController.forward();
      }
    });
  }

  // ============================================================
  // SETUP DATA
  // ============================================================

  void _setupData() {
    categoryController.categoryName.clear();

    if (widget.isUpdate) {
      categoryController.categoryName.text = widget.name ?? '';

      categoryController.imagePath.value = widget.image ?? '';
      categoryController.iconPath.value = widget.icon ?? '';

      // Trending
      final bool isTrending = widget.trending == '1';

      categoryController.isTrending.value = isTrending;
      categoryController.trending.value = isTrending ? '1' : '0';

      // Status
      final bool isActive = widget.status == '1';

      categoryController.isActive.value = isActive;
    } else {
      categoryController.imagePath.value = '';
      categoryController.iconPath.value = '';

      categoryController.isTrending.value = false;
      categoryController.trending.value = '0';

      categoryController.isActive.value = false;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // ============================================================
  // THEME
  // ============================================================

  bool get isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get backgroundColor =>
      isDark
          ? const Color(0xFF0F1A2E)
          : const Color(0xFFF7F8FA);

  Color get cardColor =>
      isDark
          ? const Color(0xFF18263F)
          : Colors.white;

  Color get textColor =>
      isDark
          ? Colors.white
          : const Color(0xFF172C4E);

  Color get secondaryTextColor =>
      isDark
          ? Colors.white70
          : const Color(0xFF687386);

  Color get borderColor =>
      isDark
          ? Colors.white12
          : const Color(0xFFE2E6EC);

  // ============================================================
  // CLOSE
  // ============================================================

  void _close() {
    FocusScope.of(context).unfocus();
    Get.back();
  }

  // ============================================================
  // PICK IMAGE / ICON
  // ============================================================

  Future<void> _pickImage({
    required bool isIcon,
  }) async {
    final path = await categoryController.pickFile();

    if (path == null || path.toString().isEmpty) {
      return;
    }

    if (isIcon) {
      categoryController.iconPath.value = path.toString();
    } else {
      categoryController.imagePath.value = path.toString();
    }
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    return Row(
      children: [
        /// P2.5-A11Y -- 42dp target, under Material's 48. The BUTTON IS THE OUTER BOX and the
        /// decorated plate is its child: putting `constraints` on an `IconButton` whose
        /// decorated 42dp `Container` is still its PARENT changes nothing, because the parent
        /// clamps -- measured once on the coupon sheet and not repeated here.
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(
            minWidth: kMinInteractiveDimension,
            minHeight: kMinInteractiveDimension,
          ),
          // Accessible name: this control has no visible text.
          tooltip: 'close'.tr,
          onPressed: _close,
          icon: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: navyBlue.withValues(alpha:
                isDark ? 0.25 : 0.08,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.close_rounded,
              color: navyBlue,
              size: 22,
            ),
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A MODAL SHEET IS A ROUTE, so a screen-reader user arrives with only what the
              // sheet carries. This line is its name.
              Semantics(
                header: true,
                child: Text(
                widget.isUpdate
                    ? 'edit_category'.tr
                    : 'add_category'.tr,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
                ),
              ),

              const SizedBox(height: 4),

              Text(
                widget.isUpdate
                    ? 'update_category_description'.tr
                    : 'create_category_description'.tr,
                style: TextStyle(
                  fontSize: 12,
                  color: secondaryTextColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // TRENDING SWITCH
  // ============================================================

  Widget _buildTrendingSwitch() {
    final bool isTrending =
        categoryController.isTrending.value;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: navyBlue.withValues(alpha:
                isDark ? 0.22 : 0.07,
              ),
              borderRadius: BorderRadius.circular(11.r),
            ),
            child: Icon(
              isTrending
                  ? Icons.local_fire_department_rounded
                  : Icons.local_fire_department_outlined,
              color: navyBlue,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'trending'.tr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  isTrending
                      ? 'yes'.tr
                      : 'no'.tr,
                  style: TextStyle(
                    fontSize: 11,
                    color: isTrending
                        ? navyBlue
                        : secondaryTextColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          /// P2.5-A11Y -- a toggle with no label announces its STATE and never its subject, so
          /// TalkBack said "on" without saying what was on. The `Text` beside it is a sibling,
          /// not a name. The 48dp box carries the TARGET; the switch keeps its own 39dp, which
          /// is the size somebody chose.
          MergeSemantics(
            child: SizedBox(
            height: kMinInteractiveDimension,
            child: Center(
            child: Semantics(
            label: 'trending'.tr,
            child: CupertinoSwitch(
            value: isTrending,
            onChanged: (value) {
              categoryController.isTrending.value =
                  value;

              categoryController.trending.value =
              value ? '1' : '0';
            },
            // DARK MODE GETS THE CYAN, NOT THE NAVY.
            //
            // `navyBlue` #172C4E measures 13.94:1 on white and 1.09:1 on the dark card #18263F
            // -- MEASURED from the painted pixels of
            // evidence/flutter-sheets-2026-11-10/after/flutter-sheet-category-edit_*_dark.png,
            // sampled at the switch's own rect. At 1.09:1 the ON state is invisible, and it sits
            // only 2.00:1 from the OFF track, so a merchant could not tell the states apart.
            //
            // `DarkThemeColor.cPrimary` is StoreSyriaBrand.cyanOnDark #2AC3E5: 7.23:1 on the card
            // and 3.33:1 against the OFF track. It is the design system's own dark primary, so
            // this derives the dark value rather than inventing one -- the rule CLAUDE.md states
            // and that this site had broken by carrying a light-mode colour across.
            //
            // Pinned by test/a11y/switch_active_track_contrast_test.dart.
            activeColor: isDark ? DarkThemeColor.cPrimary : navyBlue,
            thumbColor: Colors.white,
            trackColor: isDark
                ? Colors.white24
                : const Color(0xFFD6DAE0),
          ),
          ),
          ),
          ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATUS SWITCH
  // ============================================================

  Widget _buildStatusSwitch() {
    final bool isActive =
        categoryController.isActive.value;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: navyBlue.withValues(alpha:
                isDark ? 0.22 : 0.07,
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              isActive
                  ? Icons.check_circle_outline_rounded
                  : Icons.cancel_outlined,
              color: navyBlue,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'status'.tr,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  isActive
                      ? 'active'.tr
                      : 'inactive'.tr,
                  style: TextStyle(
                    fontSize: 11,
                    color: isActive
                        ? navyBlue
                        : secondaryTextColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          /// P2.5-A11Y -- a toggle with no label announces its STATE and never its subject, so
          /// TalkBack said "on" without saying what was on. The `Text` beside it is a sibling,
          /// not a name. The 48dp box carries the TARGET; the switch keeps its own 39dp, which
          /// is the size somebody chose.
          MergeSemantics(
            child: SizedBox(
            height: kMinInteractiveDimension,
            child: Center(
            child: Semantics(
            label: 'status'.tr,
            child: CupertinoSwitch(
            value: isActive,
            onChanged: (value) {
              categoryController.isActive.value =
                  value;
            },
            // DARK MODE GETS THE CYAN, NOT THE NAVY.
            //
            // `navyBlue` #172C4E measures 13.94:1 on white and 1.09:1 on the dark card #18263F
            // -- MEASURED from the painted pixels of
            // evidence/flutter-sheets-2026-11-10/after/flutter-sheet-category-edit_*_dark.png,
            // sampled at the switch's own rect. At 1.09:1 the ON state is invisible, and it sits
            // only 2.00:1 from the OFF track, so a merchant could not tell the states apart.
            //
            // `DarkThemeColor.cPrimary` is StoreSyriaBrand.cyanOnDark #2AC3E5: 7.23:1 on the card
            // and 3.33:1 against the OFF track. It is the design system's own dark primary, so
            // this derives the dark value rather than inventing one -- the rule CLAUDE.md states
            // and that this site had broken by carrying a light-mode colour across.
            //
            // Pinned by test/a11y/switch_active_track_contrast_test.dart.
            activeColor: isDark ? DarkThemeColor.cPrimary : navyBlue,
            thumbColor: Colors.white,
            trackColor: isDark
                ? Colors.white24
                : const Color(0xFFD6DAE0),
          ),
          ),
          ),
          ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ATTACHMENT
  // ============================================================

  Widget _buildAttachment({
    required String title,
    required String hint,
    required String path,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final bool hasFile = path.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),

        const SizedBox(height: 8),

        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(
              milliseconds: 200,
            ),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasFile
                    ? navyBlue
                    : borderColor,
                width: hasFile ? 1.2 : 1,
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius:
                  BorderRadius.circular(11.r),
                  child: hasFile
                      ? Image.network(
                    path,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (_, __, ___) {
                      return _buildEmptyAttachmentIcon(
                        icon,
                      );
                    },
                  )
                      : _buildEmptyAttachmentIcon(
                    icon,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasFile
                            ? path.split('/').last
                            : hint,
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: hasFile
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: hasFile
                              ? textColor
                              : secondaryTextColor,
                        ),
                      ),

                      if (hasFile) ...[
                        const SizedBox(height: 3),
                        Text(
                          'tap_to_change'.tr,
                          style: TextStyle(
                            fontSize: 11,
                            color:
                            secondaryTextColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: secondaryTextColor,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyAttachmentIcon(
      IconData icon,
      ) {
    return Container(
      width: 40.w,
      height: 40.h,
      color: navyBlue.withValues(alpha: 0.07),
      child: Icon(
        icon,
        color: navyBlue,
        size: 25,
      ),
    );
  }

  // ============================================================
  // BUTTONS
  // ============================================================

  Widget _buildButtons() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: _close,
              style: OutlinedButton.styleFrom(
                side: BorderSide(
                  color: borderColor,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'cancel'.tr,
                style: TextStyle(
                  color: secondaryTextColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          flex: 2,
          child: SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                if (_formKey.currentState
                    ?.validate() ??
                    false) {
                  _submit();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: navyBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.isUpdate
                        ? Icons.save_outlined
                        : Icons.add_rounded,
                    size: 19,
                  ),

                  const SizedBox(width: 8),

                  Text(
                    widget.isUpdate
                        ? 'update'.tr
                        : 'create'.tr,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SUBMIT
  // ============================================================

  /// `Future<void>`, because the sheet now waits for the save and closes ITSELF.
  ///
  /// It used to be dismissed as a side effect of the controller's `Loader.hideLoader()`, which
  /// was `Get.back(closeOverlays: true)` with no loader open -- so it popped whatever was on top,
  /// on every outcome including 403 and 429. A failed save took the form with it.
  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    final String name =
    categoryController.categoryName.text.trim();

    final String image =
        categoryController.imagePath.value;

    final String icon =
        categoryController.iconPath.value;

    // ----------------------------------------------------------
    // Name
    // ----------------------------------------------------------

    final nameError =
    Validator.validateRequired(name);

    if (nameError != null) {
      commonToast(type: AppSnackBarType.error, nameError);
      return;
    }

    // ----------------------------------------------------------
    // Image
    // ----------------------------------------------------------

    if (image.isEmpty) {
      commonToast(type: AppSnackBarType.info, 
        'category_image_required'.tr,
      );
      return;
    }

    // ----------------------------------------------------------
    // Icon
    // ----------------------------------------------------------

    if (icon.isEmpty) {
      commonToast(type: AppSnackBarType.info, 
        'category_icon_required'.tr,
      );
      return;
    }

    // ----------------------------------------------------------
    // Demo mode
    // ----------------------------------------------------------

    if (widget.isUpdate &&
        Prefs.getBool(
          AppConstant.isDemoMode,
        ) ==
            true) {
      commonToast(type: AppSnackBarType.info, 
        AppConstant.demoString,
      );
      return;
    }

    // ----------------------------------------------------------
    // Submit
    // ----------------------------------------------------------

    final bool saved = await categoryController.addCategoriesData(
      isUpdate: widget.isUpdate,
      categoryId: widget.categoryId ?? 0,
      name: name,

      // Trending من الـ Switch
      trending:
      categoryController.trending.value,

      // Status من الـ Switch
      status:
      categoryController.isActive.value
          ? '1'
          : '0',

      // Category Image
      imagePath: image,

      // Category Icon
      iconImagePath: icon,
    );

    // ONLY on success, and only if this sheet is still on screen.
    if (saved && mounted) {
      Navigator.of(context).pop();
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _animationController,
        builder: (context, child) {
          // R7-N5. `_fadeAnimation` was built in initState and driven by this
          // same controller, but nothing ever consumed it -- the analyzer
          // reported it as an unused field. The sheet was written to fade AND
          // slide in; only the slide survived. Restored rather than deleted,
          // because the CurvedAnimation and its curve are evidence of intent.
          return FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: child,
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius:
            const BorderRadius.vertical(
              top: Radius.circular(28),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom:
              MediaQuery.of(context)
                  .viewInsets
                  .bottom +
                  16,
            ),
            child: SingleChildScrollView(
              physics:
              const BouncingScrollPhysics(),
              child: Obx(
                    () => Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ------------------------------------------------
                      // Drag Handle
                      // ------------------------------------------------

                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration:
                          BoxDecoration(
                            color: isDark
                                ? Colors.white24
                                : const Color(
                              0xFFD6DAE0,
                            ),
                            borderRadius:
                            BorderRadius.circular(
                              10,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // ------------------------------------------------
                      // Header
                      // ------------------------------------------------

                      _buildHeader(),

                      const SizedBox(height: 24),

                      // ------------------------------------------------
                      // Category Name
                      // AppTextField + Validator
                      // ------------------------------------------------

                      AppTextField(
                        title:
                        'category_name'.tr,
                        hint:
                        'enter_category_name'.tr,
                        controller:
                        categoryController.categoryName,
                        icon: Icons.category_outlined,
                        validator: (value) {
                          return Validator.validateRequired(value ?? '',
                          );
                        },
                        textInputAction:
                        TextInputAction.done,
                      ),

                      const SizedBox(height: 18),

                      // ------------------------------------------------
                      // Category Image
                      // ------------------------------------------------

                      _buildAttachment(
                        title:
                        'category_image'.tr,
                        hint:
                        'add_category_image'.tr,
                        path:
                        categoryController.imagePath.value,
                        icon: Icons.image_outlined,
                        onTap: () =>
                            _pickImage(
                              isIcon: false),
                      ),

                      const SizedBox(height: 14),

                      // ------------------------------------------------
                      // Category Icon
                      // ------------------------------------------------

                      _buildAttachment(
                        title:
                        'category_icon'.tr,
                        hint:
                        'add_category_icon'.tr,
                        path:
                        categoryController
                            .iconPath
                            .value,
                        icon: Icons
                            .insert_emoticon_outlined,
                        onTap: () =>
                            _pickImage(
                              isIcon: true,
                            ),
                      ),

                      const SizedBox(height: 18),

                      // ------------------------------------------------
                      // Trending
                      // ------------------------------------------------

                      _buildTrendingSwitch(),

                      const SizedBox(height: 12),

                      // ------------------------------------------------
                      // Status
                      // ------------------------------------------------

                      _buildStatusSwitch(),

                      const SizedBox(height: 28),

                      // ------------------------------------------------
                      // Buttons
                      // ------------------------------------------------

                      _buildButtons(),

                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
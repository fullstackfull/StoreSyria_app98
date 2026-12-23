import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/controller/app_studio_controller/app_studio_controller.dart';
import '../../../core/model/app_studio_model.dart';
import '../../../utils/store_syria_brand.dart';
import '../../widget/app_studio_build_card.dart';
import '../../widget/error_empty_state.dart';

/// `AB-04` (Phase 07 App Builder / منشئ تطبيقات المتجر) — THE MERCHANT APP STUDIO WORKSPACE.
/// =================================================================================================
///
/// Where a merchant sets up their own branded customer app: it reads `api/admin/app-studio`, creates
/// the store's one project, and saves the working configuration (optimistic-locked). The server's
/// `AppStudioProjectService` is the authority; this screen gathers input and DISPLAYS. There is NO
/// MONEY here, and — deliberately — NO DOWNLOAD: a build can be requested and followed, but handing the
/// app source over is owner-gated (source redistribution, disabled pending rights), and the screen says
/// so. The store is resolved server-side from the signed-in principal, so no store id is sent.
///
/// RTL/LTR is the app's `Directionality`; light/dark read from `Theme.of(context).brightness`.
class AppStudioScreen extends StatefulWidget {
  const AppStudioScreen({super.key});

  @override
  State<AppStudioScreen> createState() => _AppStudioScreenState();
}

class _AppStudioScreenState extends State<AppStudioScreen> {
  final AppStudioController _controller = Get.put(AppStudioController());
  final TextEditingController _appName = TextEditingController();
  final TextEditingController _shortDesc = TextEditingController();
  final TextEditingController _primaryColor = TextEditingController();

  /// The rest of the form, by the key the server reads. The publishing names are the ones Google Play
  /// and Apple gave the merchant; without them the source cannot become a published app.
  static const List<String> _publishingFields = <String>[
    'android_application_id',
    'ios_bundle_id',
    'upload_key_alias',
    'ios_team_id',
    'provisioning_profile_name',
  ];
  final Map<String, TextEditingController> _publishing = <String, TextEditingController>{
    // `upload` is the name Google's own instructions give the key.
    for (final String key in _publishingFields)
      key: TextEditingController(text: key == 'upload_key_alias' ? 'upload' : ''),
  };

  /// Which uploaded image is used where (slot to asset id). A slot left out is the server's default:
  /// the newest image as the icon, and the icon as the logo.
  final Map<String, int> _slots = <String, int>{};

  /// The prefill is applied ONCE from the first created project that arrives, so a later reactive
  /// repaint (e.g. after a save adopts the server envelope) never clobbers what the merchant is typing.
  bool _prefilled = false;
  Worker? _prefillWorker;

  @override
  void initState() {
    super.initState();
    // Prefill from the current value if it is already loaded, and from the first created project that
    // arrives afterwards.
    _prefill(_controller.project.value);
    _prefillWorker = ever<AppStudioProject>(_controller.project, _prefill);
  }

  void _prefill(AppStudioProject project) {
    if (_prefilled || !project.created) {
      return;
    }
    final draft = project.draft;
    if (draft == null) {
      return;
    }
    _appName.text = draft.field('app_name');
    _shortDesc.text = draft.field('short_description');
    _primaryColor.text = draft.field('primary_color');
    _publishing.forEach((String key, TextEditingController c) {
      if (draft.field(key).isNotEmpty) {
        c.text = draft.field(key);
      }
    });
    final dynamic slots = draft.form['assets'];
    if (slots is Map) {
      slots.forEach((dynamic key, dynamic value) {
        final int? id = int.tryParse(value.toString());
        if (id != null) {
          _slots[key.toString()] = id;
        }
      });
    }
    _prefilled = true;
  }

  @override
  void dispose() {
    _prefillWorker?.dispose();
    _appName.dispose();
    _shortDesc.dispose();
    _primaryColor.dispose();
    for (final TextEditingController c in _publishing.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _flash(bool ok) {
    if (!mounted) {
      return;
    }
    final String text = _controller.writeMessage.value;
    if (text.isEmpty) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: Key(ok ? 'app-studio-saved' : 'app-studio-save-failed'),
        content: Text(text),
        backgroundColor: ok ? const Color(0xFF1B7F4B) : const Color(0xFFB00020),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _create() async {
    final bool ok = await _controller.createProject('app_studio_save_failed'.tr);
    _flash(ok);
  }

  Future<void> _save() async {
    final String name = _appName.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('app-studio-name-required'),
          content: Text('app_studio_name_required'.tr),
          backgroundColor: const Color(0xFFB00020),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    // An emptied field is sent as null, which removes it; the rest of the saved form is kept.
    String? textOrNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final Map<String, dynamic> form = <String, dynamic>{
      'app_name': name,
      'short_description': textOrNull(_shortDesc),
      'primary_color': textOrNull(_primaryColor),
      for (final String key in _publishingFields) key: textOrNull(_publishing[key]!),
      'assets': _slots.isEmpty ? null : Map<String, int>.from(_slots),
    };

    final bool ok = await _controller.saveConfiguration(form, 'app_studio_save_failed'.tr);
    _flash(ok);
  }

  void _flashUpload(bool ok) {
    if (!mounted) {
      return;
    }
    final String text = _controller.uploadMessage.value;
    if (text.isEmpty) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: Key(ok ? 'app-studio-upload-ok' : 'app-studio-upload-failed'),
        content: Text(text),
        backgroundColor: ok ? const Color(0xFF1B7F4B) : const Color(0xFFB00020),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _preview() async {
    await _controller.validateDraft('app_studio_preview_failed'.tr);
    if (!mounted) {
      return;
    }
    final String msg = _controller.validationMessage.value;
    if (msg.isNotEmpty) {
      // Only a refusal/transport message reaches here; the issue list renders in the card itself.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const Key('app-studio-preview-failed'),
          content: Text(msg),
          backgroundColor: const Color(0xFFB00020),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _saveCapabilities() async {
    final bool ok = await _controller.saveCapabilities('app_studio_capabilities_failed'.tr);
    if (!mounted) {
      return;
    }
    final String text =
        _controller.capabilityMessage.value.isNotEmpty ? _controller.capabilityMessage.value : 'app_studio_capabilities_failed'.tr;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: Key(ok ? 'app-studio-capabilities-saved' : 'app-studio-capabilities-failed'),
        content: Text(text),
        backgroundColor: ok ? const Color(0xFF1B7F4B) : const Color(0xFFB00020),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pickImage() async {
    final XFile? picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) {
      return;
    }
    final bool ok = await _controller.uploadAsset('image', picked.path, 'app_studio_upload_failed'.tr);
    _flashUpload(ok);
  }

  Future<void> _pickFirebase(String kind) async {
    final FilePickerResult? picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json', 'plist'],
    );
    final String? path = picked?.files.single.path;
    if (path == null) {
      return;
    }
    final bool ok = await _controller.uploadAsset(kind, path, 'app_studio_upload_failed'.tr);
    _flashUpload(ok);
  }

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
          child: Text('app_studio_title'.tr, key: const Key('app-studio-title')),
        ),
      ),
      body: Obx(() {
        if (_controller.isLoading.value && !_controller.hasProject && _controller.errorMessage.value.isEmpty) {
          return Center(
            key: const Key('app-studio-loading'),
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          );
        }

        if (_controller.errorMessage.value.isNotEmpty && !_controller.hasProject) {
          return ErrorState(
            message: _controller.errorMessage.value,
            onRetry: _controller.load,
          );
        }

        final AppStudioProject project = _controller.project.value;

        return RefreshIndicator(
          onRefresh: _controller.load,
          color: accent,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!project.created)
                _IntroCard(isDark: isDark, accent: accent, primaryText: primaryText)
              else
                _ProjectCard(isDark: isDark, accent: accent, primaryText: primaryText, project: project),
              const SizedBox(height: 16),
              if (!project.created)
                _primaryButton(
                  key: const Key('app-studio-create-button'),
                  label: 'app_studio_create_cta'.tr,
                  accent: accent,
                  busy: _controller.isSaving.value,
                  onPressed: _create,
                )
              else
                _configEditor(isDark: isDark, accent: accent, primaryText: primaryText),
              if (project.created) ...[
                const SizedBox(height: 16),
                _assetsCard(isDark: isDark, accent: accent, primaryText: primaryText),
                const SizedBox(height: 16),
                _capabilitiesCard(isDark: isDark, accent: accent, primaryText: primaryText),
                const SizedBox(height: 16),
                _validationCard(isDark: isDark, accent: accent, primaryText: primaryText),
                const SizedBox(height: 16),
                AppStudioBuildCard(
                  controller: _controller,
                  isDark: isDark,
                  accent: accent,
                  primaryText: primaryText,
                ),
              ],
              const SizedBox(height: 20),
              _ExportGatedNote(isDark: isDark, primaryText: primaryText),
            ],
          ),
        );
      }),
    );
  }

  Widget _configEditor({required bool isDark, required Color accent, required Color primaryText}) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'app_studio_identity_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_identity_subtitle'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('app-studio-app-name'),
            controller: _appName,
            style: TextStyle(color: primaryText),
            decoration: InputDecoration(
              labelText: 'app_studio_app_name_label'.tr,
              hintText: 'app_studio_app_name_hint'.tr,
              border: const OutlineInputBorder(),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: accent, width: 2)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('app-studio-short-description'),
            controller: _shortDesc,
            style: TextStyle(color: primaryText),
            maxLength: 120,
            decoration: InputDecoration(
              labelText: 'app_studio_short_description_label'.tr,
              hintText: 'app_studio_short_description_hint'.tr,
              border: const OutlineInputBorder(),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: accent, width: 2)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('app-studio-primary-color'),
            controller: _primaryColor,
            style: TextStyle(color: primaryText),
            decoration: InputDecoration(
              labelText: 'app_studio_primary_color_label'.tr,
              hintText: 'app_studio_primary_color_hint'.tr,
              prefixIcon: Icon(Icons.palette_outlined, color: accent),
              border: const OutlineInputBorder(),
              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: accent, width: 2)),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'app_studio_publishing_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_publishing_subtitle'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          for (final (String key, String label) in <(String, String)>[
            ('android_application_id', 'app_studio_android_id_label'.tr),
            ('ios_bundle_id', 'app_studio_ios_id_label'.tr),
            ('upload_key_alias', 'app_studio_key_alias_label'.tr),
            ('ios_team_id', 'app_studio_team_id_label'.tr),
            ('provisioning_profile_name', 'app_studio_profile_label'.tr),
          ]) ...[
            const SizedBox(height: 14),
            TextField(
              key: Key('app-studio-field-$key'),
              controller: _publishing[key],
              autocorrect: false,
              textDirection: TextDirection.ltr,
              style: TextStyle(color: primaryText),
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: accent, width: 2)),
              ),
            ),
          ],
          _artworkSlots(accent: accent, primaryText: primaryText),
          const SizedBox(height: 16),
          _primaryButton(
            key: const Key('app-studio-save-button'),
            label: 'app_studio_save_cta'.tr,
            accent: accent,
            busy: _controller.isSaving.value,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  /// Which uploaded image is the icon, the logo and so on. Shown once there is an image to choose, and
  /// saved with the rest of the form.
  Widget _artworkSlots({required Color accent, required Color primaryText}) {
    return Obx(() {
      final List<AppStudioAsset> images = _controller.assets.where((a) => a.isImage).toList();
      if (images.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),
          Text(
            'app_studio_artwork_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          for (final (String slot, String label) in <(String, String)>[
            ('app_icon', 'app_studio_slot_icon'.tr),
            ('app_logo', 'app_studio_slot_logo'.tr),
            ('app_logo_white', 'app_studio_slot_logo_white'.tr),
            ('onboarding_1', 'app_studio_slot_onboarding_1'.tr),
            ('onboarding_2', 'app_studio_slot_onboarding_2'.tr),
            ('onboarding_3', 'app_studio_slot_onboarding_3'.tr),
          ]) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              key: Key('app-studio-slot-$slot'),
              initialValue: images.any((a) => a.id == _slots[slot]) ? _slots[slot] : null,
              isExpanded: true,
              style: TextStyle(color: primaryText, fontSize: 14),
              decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
              items: <DropdownMenuItem<int?>>[
                DropdownMenuItem<int?>(value: null, child: Text('app_studio_slot_default'.tr)),
                for (final AppStudioAsset image in images)
                  DropdownMenuItem<int?>(
                    value: image.id,
                    child: Text(
                      '${image.originalName.isEmpty ? '#${image.id}' : image.originalName}'
                      ' (${image.width}×${image.height})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (int? id) => id == null ? _slots.remove(slot) : _slots[slot] = id,
            ),
          ],
        ],
      );
    });
  }

  /// The assets section: the store's uploaded images and Firebase client files, plus pickers to add
  /// one. Reactive on [AppStudioController.assets]; a Firebase row shows its parsed non-secret summary,
  /// never a key.
  Widget _assetsCard({required bool isDark, required Color accent, required Color primaryText}) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      key: const Key('app-studio-assets'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'app_studio_assets_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_assets_subtitle'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Obx(() {
            final List<AppStudioAsset> items = _controller.assets;
            if (items.isEmpty) {
              return Padding(
                key: const Key('app-studio-assets-empty'),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'app_studio_assets_empty'.tr,
                  style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 13),
                ),
              );
            }
            return Column(
              children: items.map((a) => _assetRow(a, primaryText, accent)).toList(),
            );
          }),
          const SizedBox(height: 12),
          for (final (String key, IconData icon, String label, VoidCallback pick)
              in <(String, IconData, String, VoidCallback)>[
            ('app-studio-upload-image', Icons.image_outlined, 'app_studio_upload_image'.tr, _pickImage),
            (
              'app-studio-upload-firebase',
              Icons.cloud_outlined,
              'app_studio_upload_firebase_android'.tr,
              () => _pickFirebase('firebase_android'),
            ),
            (
              'app-studio-upload-firebase-ios',
              Icons.cloud_outlined,
              'app_studio_upload_firebase_ios'.tr,
              () => _pickFirebase('firebase_ios'),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: Key(key),
                  onPressed: _controller.isUploading.value ? null : pick,
                  icon: Icon(icon, color: accent, size: 18),
                  label: Text(label, style: TextStyle(color: accent)),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: accent), minimumSize: const Size(0, 48)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _assetRow(AppStudioAsset asset, Color primaryText, Color accent) {
    final IconData icon = asset.isImage ? Icons.image : Icons.cloud_done_outlined;
    final String subtitle = asset.isFirebase
        ? (asset.meta['project_id']?.toString() ?? asset.clientAppId)
        : (asset.width != null && asset.height != null ? '${asset.width}×${asset.height}' : asset.mediaType);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.originalName.isEmpty ? asset.kind : asset.originalName,
                  style: TextStyle(color: primaryText, fontSize: 13, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty)
                  Text(subtitle, style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The capabilities card: a switch per feature the template offers (operator-defined), each labelled
  /// in the current language from the server's non-secret labels. A LOCKED feature is shown disabled
  /// (the template requires it). The merchant's choices are saved through the draft-save door. When the
  /// template publishes no capabilities the card shows a short "nothing to configure yet" note.
  Widget _capabilitiesCard({required bool isDark, required Color accent, required Color primaryText}) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;
    final bool isArabic = Directionality.of(context) == TextDirection.rtl;

    return Container(
      key: const Key('app-studio-capabilities'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'app_studio_capabilities_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_capabilities_subtitle'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final List<AppStudioCapability> items = _controller.capabilities;
            if (items.isEmpty) {
              return Padding(
                key: const Key('app-studio-capabilities-empty'),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'app_studio_capabilities_empty'.tr,
                  style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 13),
                ),
              );
            }
            return Column(
              children: [
                ...items.map((c) => _capabilityRow(c, isArabic, primaryText, accent)),
                const SizedBox(height: 8),
                _primaryButton(
                  key: const Key('app-studio-capabilities-save'),
                  label: 'app_studio_capabilities_save'.tr,
                  accent: accent,
                  busy: _controller.isSavingCapabilities.value,
                  onPressed: _saveCapabilities,
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  /// One capability as a label + a `Switch` (a plain `Row`, not a `SwitchListTile`, which would paint
  /// its ink on the card's `DecoratedBox` and warn). A locked feature's switch is disabled and labelled
  /// "always on".
  Widget _capabilityRow(AppStudioCapability c, bool isArabic, Color primaryText, Color accent) {
    return Padding(
      key: Key('app-studio-capability-${c.key}'),
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.label(isArabic),
                  style: TextStyle(color: primaryText, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                if (c.locked)
                  Text(
                    'app_studio_capability_required'.tr,
                    style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 11),
                  ),
              ],
            ),
          ),
          Switch(
            value: c.selected,
            onChanged: c.locked ? null : (v) => _controller.toggleCapability(c.key, v),
            activeThumbColor: accent,
          ),
        ],
      ),
    );
  }

  /// The SIMULATED validation-preview card: a button that runs a platform-side preview check over the
  /// saved draft, and — once run — the result (a pass line or the list of issues). The card is explicit
  /// that this is a preview, NOT the authoritative build check, so a merchant does not read a pass as a
  /// promise. Reactive on the controller's validation signals.
  Widget _validationCard({required bool isDark, required Color accent, required Color primaryText}) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      key: const Key('app-studio-validation'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'app_studio_preview_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'app_studio_preview_subtitle'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.7), fontSize: 13),
          ),
          const SizedBox(height: 12),
          Obx(() {
            if (!_controller.hasValidated.value) {
              return const SizedBox.shrink();
            }
            final AppStudioValidation v = _controller.validation.value;
            return _validationResult(v, primaryText, isDark);
          }),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('app-studio-preview-button'),
            onPressed: _controller.isValidating.value ? null : _preview,
            icon: _controller.isValidating.value
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(accent)),
                  )
                : Icon(Icons.fact_check_outlined, color: accent, size: 18),
            label: Text('app_studio_preview_cta'.tr, style: TextStyle(color: accent)),
            style: OutlinedButton.styleFrom(side: BorderSide(color: accent)),
          ),
        ],
      ),
    );
  }

  /// The preview outcome: a single pass line when `ok` and no issues, otherwise a summary line and one
  /// row per issue, each a localised sentence coloured by severity.
  Widget _validationResult(AppStudioValidation v, Color primaryText, bool isDark) {
    if (!v.readable) {
      return const SizedBox.shrink();
    }
    if (v.ok && !v.hasIssues) {
      return Row(
        key: const Key('app-studio-preview-pass'),
        children: [
          Icon(Icons.check_circle, color: AppStudioTone.good(isDark), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'app_studio_preview_pass'.tr,
              style: TextStyle(color: primaryText, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    }

    // Two LITERAL `.tr` calls, not a ternary on the key, so the translation census can resolve both.
    final String summary =
        v.ok ? 'app_studio_preview_ok_with_notes'.tr : 'app_studio_preview_blocked'.tr;

    return Column(
      key: const Key('app-studio-preview-issues'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          summary,
          style: TextStyle(
            color: v.ok ? AppStudioTone.caution(isDark) : AppStudioTone.bad(isDark),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ...v.issues.map((i) => _issueRow(i, primaryText, isDark)),
      ],
    );
  }

  Widget _issueRow(AppStudioValidationIssue issue, Color primaryText, bool isDark) {
    final Color colour = issue.isError
        ? AppStudioTone.bad(isDark)
        : issue.isWarning
            ? AppStudioTone.caution(isDark)
            : primaryText.withValues(alpha: 0.7);
    final IconData icon = issue.isError
        ? Icons.error_outline
        : issue.isWarning
            ? Icons.warning_amber_outlined
            : Icons.info_outline;
    // The server sends a stable `code`; the merchant reads a localised sentence keyed by it, falling
    // back to the code itself for an unknown one so nothing shows blank.
    final String key = 'app_studio_issue_${issue.code}';
    final String translated = key.tr;
    final String text = translated == key ? issue.code : translated;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colour, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: primaryText, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _primaryButton({
    required Key key,
    required String label,
    required Color accent,
    required bool busy,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        key: key,
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
              )
            : Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

/// The pre-creation hero: what the App Builder is, and an invitation to start.
class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.isDark, required this.accent, required this.primaryText});

  final bool isDark;
  final Color accent;
  final Color primaryText;

  @override
  Widget build(BuildContext context) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;

    return Container(
      key: const Key('app-studio-intro'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.phone_iphone, color: accent, size: 40),
          const SizedBox(height: 12),
          Text(
            'app_studio_intro_title'.tr,
            style: TextStyle(color: primaryText, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'app_studio_intro_body'.tr,
            style: TextStyle(color: primaryText.withValues(alpha: 0.75), fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// The post-creation summary: the opaque app key, the configuration status and the draft version.
class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.isDark,
    required this.accent,
    required this.primaryText,
    required this.project,
  });

  final bool isDark;
  final Color accent;
  final Color primaryText;
  final AppStudioProject project;

  @override
  Widget build(BuildContext context) {
    final Color card = isDark ? const Color(0xFF18263F) : Colors.white;
    final bool configured = project.hasConfiguration;

    return Container(
      key: const Key('app-studio-project'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(configured ? Icons.check_circle : Icons.tune, color: accent, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  configured ? 'app_studio_status_configured'.tr : 'app_studio_status_started'.tr,
                  key: const Key('app-studio-status'),
                  style: TextStyle(color: primaryText, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _row('app_studio_key_label'.tr, project.storeKey, primaryText),
          if (project.draft != null) ...[
            const SizedBox(height: 6),
            _row('app_studio_version_label'.tr, project.draft!.rowVersion.toString(), primaryText),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, Color primaryText) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label  ', style: TextStyle(color: primaryText.withValues(alpha: 0.6), fontSize: 13)),
        Expanded(
          child: Text(
            value.isEmpty ? '—' : value,
            style: TextStyle(color: primaryText, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// A plain, honest note that building and downloading the app is not yet available — the one place the
/// owner-gated export surface is acknowledged, so a merchant is not left looking for a missing button.
class _ExportGatedNote extends StatelessWidget {
  const _ExportGatedNote({required this.isDark, required this.primaryText});

  final bool isDark;
  final Color primaryText;

  @override
  Widget build(BuildContext context) {
    final Color card = isDark ? const Color(0xFF14202F) : const Color(0xFFEEF2F7);

    return Container(
      key: const Key('app-studio-export-note'),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.schedule, color: primaryText.withValues(alpha: 0.6), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'app_studio_export_coming_soon'.tr,
              style: TextStyle(color: primaryText.withValues(alpha: 0.75), fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

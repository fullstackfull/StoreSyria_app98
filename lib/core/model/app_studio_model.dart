/// `AB-04` (Phase 07 App Builder / منشئ تطبيقات المتجر) — THE MERCHANT APP STUDIO PROJECT, CLIENT SIDE.
/// =================================================================================================
///
/// Readers of the `api/admin/app-studio` payload: the store's one app project, its state, the opaque
/// public `store_key`, and a summary of its working draft. NO network, NO state, NO MONEY — and no app
/// source: the `show` door returns only whether a draft is configured and its optimistic-lock version,
/// never the generated app, an export or a download link (that surface is owner-gated and absent).
///
/// EVERYTHING FAILS CLOSED. A payload that cannot be read yields [AppStudioProject.unreadable], which
/// says `readable == false` and `created == false` — "nothing could be read", never "no project".
///
/// THE DRAFT SUMMARY IS A SUMMARY. The server deliberately does not return the saved configuration
/// values on read (only [AppStudioDraftSummary.hasConfiguration] and the version), so this model carries
/// no field values; prefilling the editor from saved values is a follow-up that needs the read door to
/// return the secret-free `form_json`, recorded in the screen.
class AppStudioDraftSummary {
  final int formSchemaVersion;

  /// The optimistic-concurrency token. A save carries the version it loaded; the server refuses a stale
  /// one with `outcome: conflict` rather than overwriting another tab's change.
  final int rowVersion;

  /// True when the store has saved any configuration into the draft.
  final bool hasConfiguration;

  /// ISO-8601 time the draft was last saved, or empty.
  final String updatedAt;

  /// The saved secret-free dashboard config (app name, colours, capability toggles), so the editor can
  /// PREFILL with what was last saved. Always an object (empty when nothing is saved); the server never
  /// puts a secret here (Firebase files and keys live in separate assets, never in `form_json`).
  final Map<String, dynamic> form;

  const AppStudioDraftSummary({
    required this.formSchemaVersion,
    required this.rowVersion,
    required this.hasConfiguration,
    required this.updatedAt,
    required this.form,
  });

  factory AppStudioDraftSummary.fromJson(Map<String, dynamic> json) {
    final rawForm = json['form'];

    return AppStudioDraftSummary(
      formSchemaVersion: _int(json['form_schema_version'], fallback: 1),
      rowVersion: _int(json['row_version']),
      hasConfiguration: json['has_configuration'] == true,
      updatedAt: json['updated_at']?.toString() ?? '',
      form: rawForm is Map ? Map<String, dynamic>.from(rawForm) : <String, dynamic>{},
    );
  }

  /// A saved string field by key (app_name, short_description, primary_color, ...), or empty.
  String field(String key) => form[key]?.toString() ?? '';
}

/// The store's one App Studio project.
class AppStudioProject {
  /// False only when the payload could not be read at all (fail-closed).
  final bool readable;

  /// The server's state string: `not_created` before creation, else `active` (or `suspended`/`archived`
  /// if the operator changed it). [created] is the question the screen asks.
  final String state;

  /// The opaque public app identity (`st_` + ULID), empty before creation. Never the store id.
  final String storeKey;

  /// A pinned approved template revision, or empty for "latest supported".
  final String templatePin;

  /// The working-draft summary, or null when no draft exists yet.
  final AppStudioDraftSummary? draft;

  const AppStudioProject({
    required this.readable,
    required this.state,
    required this.storeKey,
    required this.templatePin,
    required this.draft,
  });

  /// The fail-closed value: nothing could be read.
  factory AppStudioProject.unreadable() => const AppStudioProject(
        readable: false,
        state: '',
        storeKey: '',
        templatePin: '',
        draft: null,
      );

  factory AppStudioProject.fromData(Map<String, dynamic> data) {
    final draftRaw = data['draft'];

    return AppStudioProject(
      readable: true,
      state: data['state']?.toString() ?? '',
      storeKey: data['store_key']?.toString() ?? '',
      templatePin: data['template_pin']?.toString() ?? '',
      draft: draftRaw is Map
          ? AppStudioDraftSummary.fromJson(Map<String, dynamic>.from(draftRaw))
          : null,
    );
  }

  /// True once the store has an App Studio project. A `not_created` (or unreadable) payload is false.
  bool get created => readable && state.isNotEmpty && state != 'not_created';

  /// True when the project exists and carries a configured draft.
  bool get hasConfiguration => created && (draft?.hasConfiguration ?? false);

  /// The draft version to send on the next save, or null when there is no draft yet (a first save
  /// carries none and the server starts the row at 1).
  int? get rowVersion => draft?.rowVersion;

  /// The saved config to prefill the editor with, or empty.
  Map<String, dynamic> get draftForm => draft?.form ?? <String, dynamic>{};
}

/// One uploaded asset, as the server summarises it (secret-free: ids, kind, media type, size,
/// dimensions, display name, the PUBLIC Firebase app id and a non-secret meta summary — never a key,
/// never the storage path). `AB-04` v3.
class AppStudioAsset {
  final int id;

  /// `image` | `firebase_android` | `firebase_ios`.
  final String kind;
  final String mediaType;
  final int sizeBytes;
  final int? width;
  final int? height;

  /// Sanitised display name only.
  final String originalName;

  /// The Firebase mobile app id (public), or empty for an image.
  final String clientAppId;

  /// Parsed NON-SECRET Firebase summary (project id/number, bucket, application id), or empty.
  final Map<String, dynamic> meta;

  const AppStudioAsset({
    required this.id,
    required this.kind,
    required this.mediaType,
    required this.sizeBytes,
    required this.width,
    required this.height,
    required this.originalName,
    required this.clientAppId,
    required this.meta,
  });

  factory AppStudioAsset.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['meta'];

    return AppStudioAsset(
      id: _int(json['id']),
      kind: json['kind']?.toString() ?? '',
      mediaType: json['media_type']?.toString() ?? '',
      sizeBytes: _int(json['size_bytes']),
      width: json['width'] == null ? null : _int(json['width']),
      height: json['height'] == null ? null : _int(json['height']),
      originalName: json['original_name']?.toString() ?? '',
      clientAppId: json['client_app_id']?.toString() ?? '',
      meta: rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : <String, dynamic>{},
    );
  }

  bool get isImage => kind == 'image';
  bool get isFirebase => kind.startsWith('firebase');

  /// Read a list of assets from a `data.assets` payload, skipping any malformed entry.
  static List<AppStudioAsset> listFrom(dynamic rawAssets) {
    if (rawAssets is! List) {
      return <AppStudioAsset>[];
    }

    return rawAssets
        .whereType<Map>()
        .map((e) => AppStudioAsset.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

/// `AB-04` v4 — ONE SIMULATED PREVIEW ISSUE, as the `validate` door reports it. Secret-free by
/// construction: the server returns only `code`, `field` and `severity`, never a form value or asset
/// content, so this model carries only those. [severity] is `error` (blocks a usable config) |
/// `warning` (allowed but worth fixing) | `info` (a heads-up).
class AppStudioValidationIssue {
  final String code;
  final String field;
  final String severity;

  const AppStudioValidationIssue({
    required this.code,
    required this.field,
    required this.severity,
  });

  factory AppStudioValidationIssue.fromJson(Map<String, dynamic> json) => AppStudioValidationIssue(
        code: json['code']?.toString() ?? '',
        field: json['field']?.toString() ?? '',
        severity: json['severity']?.toString() ?? '',
      );

  bool get isError => severity == 'error';
  bool get isWarning => severity == 'warning';
}

/// `AB-04` v4 — THE SIMULATED VALIDATION PREVIEW RESULT. [simulated] is always true on a readable
/// payload: this is a platform-side preview, NOT the authoritative generator `--check`, so [ok] being
/// true does NOT promise the real build will accept the configuration. Fail-closed: an unreadable
/// payload yields [AppStudioValidation.unreadable] (`readable == false`, `ok == false`).
class AppStudioValidation {
  final bool readable;
  final bool simulated;
  final bool ok;
  final List<AppStudioValidationIssue> issues;

  const AppStudioValidation({
    required this.readable,
    required this.simulated,
    required this.ok,
    required this.issues,
  });

  factory AppStudioValidation.unreadable() => const AppStudioValidation(
        readable: false,
        simulated: false,
        ok: false,
        issues: <AppStudioValidationIssue>[],
      );

  factory AppStudioValidation.fromData(Map<String, dynamic> data) {
    final rawIssues = data['issues'];

    return AppStudioValidation(
      readable: true,
      simulated: data['simulated'] == true,
      ok: data['ok'] == true,
      issues: rawIssues is! List
          ? <AppStudioValidationIssue>[]
          : rawIssues
              .whereType<Map>()
              .map((e) => AppStudioValidationIssue.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
    );
  }

  bool get hasIssues => issues.isNotEmpty;
}

/// ONE BUILD of the store's app, as the history door summarises it: its state and when, never the
/// archive, its path or a link.
class AppStudioExport {
  final int id;

  /// `queued` | `claimed` | `running` | `succeeded` | `failed` | `expired`.
  final String state;

  /// `input_invalid` is the merchant's to fix; anything else is the platform's. Empty unless failed.
  final String failureClass;
  final String createdAt;

  const AppStudioExport({
    required this.id,
    required this.state,
    required this.failureClass,
    required this.createdAt,
  });

  factory AppStudioExport.fromJson(Map<String, dynamic> json) => AppStudioExport(
        id: _int(json['id']),
        state: json['state']?.toString() ?? '',
        failureClass: json['failure_class']?.toString() ?? '',
        createdAt: json['created_at']?.toString() ?? '',
      );

  bool get isLive => state == 'queued' || state == 'claimed' || state == 'running';
  bool get isReady => state == 'succeeded';
  bool get isFailed => state == 'failed';

  static List<AppStudioExport> listFrom(dynamic raw) => raw is! List
      ? <AppStudioExport>[]
      : raw
          .whereType<Map>()
          .map((e) => AppStudioExport.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.id > 0)
          .toList();
}

/// `AB-04` v5 — ONE CAPABILITY in the template's menu, as the `capabilities` door returns it. The
/// template (operator-defined) decides which features exist, their [defaultOn] and whether a feature
/// is [locked] (required — always its default). [selected] is the merchant's effective choice. Labels
/// are non-secret and bilingual, chosen server-side from the template; nothing secret travels.
class AppStudioCapability {
  final String key;
  final String labelEn;
  final String labelAr;
  final bool defaultOn;
  final bool locked;
  final bool selected;

  const AppStudioCapability({
    required this.key,
    required this.labelEn,
    required this.labelAr,
    required this.defaultOn,
    required this.locked,
    required this.selected,
  });

  factory AppStudioCapability.fromJson(Map<String, dynamic> json) => AppStudioCapability(
        key: json['key']?.toString() ?? '',
        labelEn: json['label_en']?.toString() ?? (json['key']?.toString() ?? ''),
        labelAr: json['label_ar']?.toString() ?? (json['key']?.toString() ?? ''),
        defaultOn: json['default'] == true,
        locked: json['locked'] == true,
        selected: json['selected'] == true,
      );

  /// The label for [isArabic], falling back to the other language then the key so nothing shows blank.
  String label(bool isArabic) {
    final String primary = isArabic ? labelAr : labelEn;
    if (primary.isNotEmpty) return primary;
    final String other = isArabic ? labelEn : labelAr;
    return other.isNotEmpty ? other : key;
  }

  AppStudioCapability copyWith({bool? selected}) => AppStudioCapability(
        key: key,
        labelEn: labelEn,
        labelAr: labelAr,
        defaultOn: defaultOn,
        locked: locked,
        selected: selected ?? this.selected,
      );

  static List<AppStudioCapability> listFrom(dynamic raw) {
    if (raw is! List) {
      return <AppStudioCapability>[];
    }

    return raw
        .whereType<Map>()
        .map((e) => AppStudioCapability.fromJson(Map<String, dynamic>.from(e)))
        .where((c) => c.key.isNotEmpty)
        .toList();
  }
}

/// A strict non-negative int, or [fallback].
int _int(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

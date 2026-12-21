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

/// A strict non-negative int, or [fallback].
int _int(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

import 'package:store_go_app/network/result.dart';

/// `GAP-1045` / ruling `J46` -- what the platform has published about the product.
///
/// EVERY FIELD IS READ THROUGH THE SHAPE-SAFE HELPERS IN `network/result.dart`,
/// not through `json['k']`. That file records the measurement: 132 of 353 rows
/// red across 25 of 32 response models, because `json['data'] != null` guards
/// null and nothing else and Laravel serialises an EMPTY Eloquent collection as
/// a JSON ARRAY -- so the parse that worked all through testing throws the first
/// time a merchant has no rows. A release-note list is empty on a fresh install
/// and on any server where the operator has published nothing, which puts this
/// model in the same bracket as `AnnouncementModel`.
///
/// `releasedAt` IS A STRING, AND THAT IS THE SERVER'S SHAPE RATHER THAN LAZINESS
/// HERE. Repo A flattens the date with `toDateTimeString()` in the handler --
/// the same spelling `announcementsUrl` uses for `startsAt`/`endsAt` -- so this
/// app has ONE date format across both platform surfaces instead of two. An
/// absent date arrives as `''`, never as `null`, because `released_at` is
/// nullable on the server: an operator may write a note before deciding its
/// release date, and letting each client decide what a missing date renders as
/// is the drift the shared shape exists to prevent.
class ReleaseNotesModel {
  final String locale;
  final List<ReleaseNote> notes;

  const ReleaseNotesModel({required this.locale, required this.notes});

  factory ReleaseNotesModel.fromJson(dynamic json) {
    final data = jsonMap(apiValueAt(json, ['data']));

    return ReleaseNotesModel(
      locale: apiText(data, ['locale'], fallback: 'ar'),
      // GROWABLE, DELIBERATELY. This list is assigned into an `RxList` and the
      // controller later calls `.clear()` on it -- `clear()` on a fixed-length
      // list throws UnsupportedError, at runtime, on a pull-to-refresh.
      notes: jsonList(data['release_notes'])
          .map((entry) => ReleaseNote.fromJson(entry))
          .toList(),
    );
  }

  static const ReleaseNotesModel empty = ReleaseNotesModel(
    locale: 'ar',
    notes: <ReleaseNote>[],
  );
}

/// One published release note.
///
/// THERE IS NO `isPublished` AND NO `createdBy`, AND BOTH ABSENCES ARE THE
/// SERVER'S DECISION RATHER THAN AN OVERSIGHT HERE. A merchant only ever
/// receives published notes, so the flag would be a constant `true` on every row
/// and an invitation to filter on it; who at the platform wrote a note is the
/// operator's business. A field added to this class "just in case" would be a
/// field somebody then asks the server to send.
class ReleaseNote {
  final int id;

  /// The operator's own version label (`2.4`), or `''` when they gave none.
  /// Shown beside the title rather than instead of it: a merchant reads what
  /// changed, not a number.
  final String versionLabel;

  final String title;
  final String body;

  /// `Y-m-d H:i:s`, or `''` when the operator has not dated the release.
  final String releasedAt;

  const ReleaseNote({
    required this.id,
    required this.versionLabel,
    required this.title,
    required this.body,
    required this.releasedAt,
  });

  factory ReleaseNote.fromJson(dynamic json) {
    final row = jsonMap(json);

    return ReleaseNote(
      id: _asInt(row['id']),
      versionLabel: apiText(row, ['version_label']),
      title: apiText(row, ['title']),
      body: apiText(row, ['body']),
      releasedAt: apiText(row, ['released_at']),
    );
  }

  /// The date without its clock, for a list that is dated by release rather than
  /// by window. Derived here and not asked of the server: the server sends one
  /// shape for both platform surfaces, and the announcement screen needs the
  /// time.
  String get releasedOn =>
      releasedAt.isEmpty ? '' : releasedAt.split(' ').first;
}

/// A JSON number that may arrive as a string.
///
/// Laravel hands integers back unquoted from a cast and quoted from several
/// older handlers, and `result.dart` records a crash from exactly that
/// asymmetry (`reward_point` assigned straight into a non-nullable String).
int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString() ?? '') ?? 0;
}

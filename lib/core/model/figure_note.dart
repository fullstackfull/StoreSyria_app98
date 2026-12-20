import 'package:store_go_app/network/result.dart';

/// `P05-MKT-ANA` clause (f), CLIENT HALF — what a dashboard figure actually means.
/// =================================================================================================
///
/// The server sends `figure_notes` beside the dashboard figures, keyed by the figure's own payload
/// key, each note carrying four fields. Repo A's `App\Support\Api\DashboardFigureNotes` is the
/// authority on the shape and on why it is a SIBLING key rather than a wrapper:
///
/// ```json
/// "figure_notes": {
///   "products":  {"period": "as it stands now", "basis": "...", "caveats": [], "authoritative": true},
///   "sales":     {"period": "all time",         "basis": "...", "caveats": [], "authoritative": true},
///   "order":     {"period": "all time",         "basis": "...", "caveats": [], "authoritative": true},
///   "orderchart":   {"period": "the last 7 days",  "basis": "...", "caveats": [], "authoritative": true},
///   "visitorchart": {"period": "the last 15 days", "basis": "...", "caveats": [], "authoritative": true}
/// }
/// ```
///
/// -------------------------------------------------------------------------------------------------
/// WHY THIS IS NOT COSMETIC: THE PHONE AND THE WEB WERE SAYING DIFFERENT THINGS
/// -------------------------------------------------------------------------------------------------
///
/// Every server-side limb of that requirement shipped; this was the only one left, and the reason it
/// matters is MEASURED rather than argued. The dashboard tiles already had a `period` slot, and they
/// filled it from a HARDCODED client translation key. For the products tile that key is
/// `stat_period_in_this_store` — *"in this store"* / *"في هذا المتجر"* — while the server's
/// authoritative note for the same figure reads **"as it stands now"**. Those are not two wordings of
/// one claim: one is about SCOPE and one is about TIME, and the server's is the one the web dashboard
/// prints and the one `ReportFigureNote` defines. A merchant holding the phone beside the web admin
/// read two different period labels over the same number.
///
/// The second half of the gap is that there was no slot at all for `basis` — the sentence saying what
/// the figure COUNTS. "Total Delivered 17" with no basis is the dishonesty `ANA-007` is about: the
/// server sends `Order::where('delivered_status', 1)->count()`, a count of orders with no money in
/// it, and nothing on the phone said so.
///
/// -------------------------------------------------------------------------------------------------
/// THE PARSE IS DEFENSIVE IN BOTH DIRECTIONS, AND THAT IS THE WHOLE SAFETY ARGUMENT
/// -------------------------------------------------------------------------------------------------
///
/// This app CANNOT be redeployed alongside the server, so every parse here has to survive a payload
/// written by a server older or newer than the build reading it:
///
///   * **An absent `figure_notes`** yields an empty map and every caller renders exactly what it
///     rendered before — which is why this change is safe against an older backend.
///   * **A note that is not a Map** (a string, a list, `null`) is DROPPED rather than coerced. A
///     half-parsed note would print an empty definition next to a real number, which is worse than
///     printing none.
///   * **`caveats` that is not a List** becomes `const []`, never `null`. Repo A spells the empty
///     array out rather than omitting it for the same reason: *"an absent array and 'no caveats' are
///     the same bytes to a client and opposite facts to a merchant"*.
///   * **`authoritative` that is not a bool** reads as `true`. This default is deliberate and it is
///     the conservative one HERE, though it looks like the permissive one: `false` means "a blocking
///     caveat applies", and inventing that from a malformed field would mark a correct figure as
///     untrustworthy. The server states the flag; a client that cannot read it does not get to guess
///     the alarming answer.
///   * **Every string field** passes through [_string], which accepts a String and returns `''` for
///     anything else — a number, a map, `null`. `'' ` is then treated as absent by [hasPeriod] and
///     [hasBasis], so a malformed field renders nothing rather than `null` or `{}`.
///
/// None of those branches throws, which is the point: `DashboardData.fromJson` runs on the merchant's
/// first screen after login, and a `TypeError` there is a blank dashboard, not a missing caption.
class FigureNote {
  const FigureNote({
    required this.period,
    required this.basis,
    required this.caveats,
    required this.authoritative,
  });

  /// The window the figure covers, in the request's locale, exactly as the server worded it.
  final String period;

  /// What the figure counts — the definition, not the window.
  final String basis;

  /// Resolved caveat SENTENCES, already localised by the server. Never null; `[]` means none apply.
  final List<String> caveats;

  /// `false` only when a blocking caveat applies. The value is still sent and still shown.
  final bool authoritative;

  /// An empty note: no period, no basis, no caveats, and authoritative because nothing says otherwise.
  static const FigureNote none = FigureNote(
    period: '',
    basis: '',
    caveats: <String>[],
    authoritative: true,
  );

  bool get hasPeriod => period.isNotEmpty;

  bool get hasBasis => basis.isNotEmpty;

  bool get hasCaveats => caveats.isNotEmpty;

  /// Whether this note carries anything worth putting in front of a merchant.
  ///
  /// `authoritative == false` counts on its own: a figure the server has flagged is worth an
  /// affordance even if its basis sentence were somehow empty.
  bool get isEmpty => !hasPeriod && !hasBasis && !hasCaveats && authoritative;

  bool get isNotEmpty => !isEmpty;

  /// One note. Returns `null` — not an empty note — when [value] is not a JSON object, so the caller
  /// can tell "the server described this figure and the note is blank" from "no note was sent".
  static FigureNote? fromJson(dynamic value) {
    if (value is! Map) {
      return null;
    }

    final Map<String, dynamic> map = jsonMap(value);

    return FigureNote(
      period: _string(map['period']),
      basis: _string(map['basis']),
      caveats: jsonList(map['caveats'])
          .map(_string)
          .where((String s) => s.isNotEmpty)
          .toList(growable: false),
      // See the class docblock: a malformed flag reads as `true`, never as the alarming answer.
      authoritative: map['authoritative'] is bool ? map['authoritative'] as bool : true,
    );
  }

  /// The whole `figure_notes` object, keyed by figure. Unparseable entries are dropped.
  static Map<String, FigureNote> mapFromJson(dynamic value) {
    if (value is! Map) {
      return const <String, FigureNote>{};
    }

    final Map<String, FigureNote> notes = <String, FigureNote>{};

    jsonMap(value).forEach((String key, dynamic raw) {
      final FigureNote? note = FigureNote.fromJson(raw);
      if (note != null) {
        notes[key] = note;
      }
    });

    return notes;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'period': period,
        'basis': basis,
        'caveats': caveats,
        'authoritative': authoritative,
      };

  /// A String, or `''` for anything else. Never throws and never returns null.
  static String _string(dynamic value) => value is String ? value : '';
}

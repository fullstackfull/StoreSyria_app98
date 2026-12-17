import 'package:store_go_app/network/result.dart';

/// `GAP-1045` / ruling `J47` -- the features this account has been told about.
///
/// EVERY FIELD IS READ THROUGH THE SHAPE-SAFE HELPERS IN `network/result.dart`,
/// for the reason that file records: `json['data'] != null` guards null and
/// nothing else, and an empty list is the NORMAL case here -- an operator who
/// has disclosed no feature, a store with no merchant-visible feature governed,
/// and a principal with no store all produce one.
///
/// -----------------------------------------------------------------------------
/// THE PAYLOAD CARRIES NO INTERNAL IDENTIFIER, AND THIS CLASS MUST NOT GROW ONE.
///
/// `J47` keeps internal operational targeting private. The server removed the
/// operator's own flag `key` from the merchant payload rather than guarding it at
/// its view, and its docblock names THIS app as the sink it would otherwise have
/// travelled to next. The key is validated only as `[A-Za-z0-9._-]{1,64}`, so
/// `early-access-checkout-ring-7` is a legal key and would disclose a ring
/// exactly as an internal label would. **So a merchant identifies a feature by
/// the words the operator wrote for them, and a `key` field added here for a
/// filter box or a cache would be asking the server to send one back.**
///
/// NOR IS THERE A BUCKET, A PERCENTAGE, AN AXIS OR A GROUP. Four different
/// internal reasons can make a feature unavailable -- a kill switch, a deny
/// target, no allow target, falling outside a staged rollout -- and the server
/// gives all four the SAME sentence so they are indistinguishable here. A client
/// that tried to say more would have nothing true to say it with.
class MyFeaturesModel {
  final String locale;
  final List<MerchantFeature> features;

  const MyFeaturesModel({required this.locale, required this.features});

  factory MyFeaturesModel.fromJson(dynamic json) {
    final data = jsonMap(apiValueAt(json, ['data']));

    return MyFeaturesModel(
      locale: apiText(data, ['locale'], fallback: 'ar'),
      // Growable, for the reason `ReleaseNotesModel.notes` records.
      features: jsonList(data['features'])
          .map((entry) => MerchantFeature.fromJson(entry))
          .toList(),
    );
  }

  static const MyFeaturesModel empty = MyFeaturesModel(
    locale: 'ar',
    features: <MerchantFeature>[],
  );

  /// How many of these this account actually has. Counted for the screen's
  /// summary line; the server sends no such figure and should not be asked for
  /// one, because it is `features.where(available).length` and nothing else.
  int get availableCount =>
      features.where((MerchantFeature f) => f.available).length;
}

/// One feature, as a merchant may read it.
class MerchantFeature {
  /// The merchant-facing name the operator wrote. Never the internal `label`:
  /// the server skips any flag with no merchant-facing name entirely, which is
  /// the opt-in `J47` rests on.
  final String name;

  final String description;

  /// Whether this account has it. The SERVER decides; a client that re-derived
  /// it would need the targeting this payload deliberately omits.
  final bool available;

  /// `available` or `not_available` -- the stable identifier, so this app can
  /// style the two states without parsing prose.
  ///
  /// EXACTLY TWO VALUES. A third would be a leak the moment it distinguished two
  /// internal reasons, and it would render here as whichever branch this app
  /// treats as its default -- silently. Repo A's contract suite asserts the
  /// vocabulary over the wire for that reason.
  final String explanation;

  /// The same outcome as a sentence, already in the language this app asked
  /// for.
  ///
  /// SENT BY THE SERVER RATHER THAN COMPILED IN HERE, and both halves of that
  /// matter: a copy of this app on a phone cannot be told that the wording
  /// changed, so a client that owned the sentences would show stale ones for as
  /// long as the merchant never updates -- while a client given ONLY prose could
  /// not style the two states differently. Hence both fields.
  final String sentence;

  const MerchantFeature({
    required this.name,
    required this.description,
    required this.available,
    required this.explanation,
    required this.sentence,
  });

  factory MerchantFeature.fromJson(dynamic json) {
    final row = jsonMap(json);

    return MerchantFeature(
      name: apiText(row, ['name']),
      description: apiText(row, ['description']),
      // `== true` rather than a cast: the server sends a JSON bool, and a cast
      // throws on the `1` a differently configured serialiser would send.
      available: row['available'] == true || row['available'] == 1,
      explanation: apiText(row, ['explanation'], fallback: 'not_available'),
      sentence: apiText(row, ['sentence']),
    );
  }
}

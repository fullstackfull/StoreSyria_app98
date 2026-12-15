/// `MKT-005` / `GAP-191` — MEMBERSHIP TIERS, AS THE TWO SEGMENT DOORS HAND THEM OVER.
///
/// WHY THIS FILE EXISTS. A membership tier is a customer segment the merchant has **published**:
/// four columns on `customer_segments` and a shopper page at `{storeSlug}/membership`. The merchant's
/// browser has been able to publish, reword, re-rank and withdraw one since `MKT-005`;
/// `customer-segments/{id}/tier` was declared ONLY inside `routes/web.php`'s panel group, so there
/// was **no `api/admin` door at all** and a merchant holding a phone could not even READ which tier a
/// segment carried. A tier is the one segment field a SHOPPER ever sees, so *"what is live on my
/// storefront right now"* was a question this app could not answer.
///
/// -----------------------------------------------------------------------------------------------
/// `published` AND `shown_to_shoppers` ARE TWO FACTS AND THE DIFFERENCE IS THE WHOLE FEATURE
/// -----------------------------------------------------------------------------------------------
///
/// A row can be `tier_published` with a BLANK public name — the create form made that reachable
/// before `updateTier()` existed — and `ProgrammeTier` treats such a row as unpublished, because
/// falling back to the merchant's internal segment name on a shopper surface is the one thing the
/// owner's disclosure ruling forbids. So the server sends BOTH flags, and a screen that rendered
/// `published` alone would tell a merchant a label is live on their storefront when no shopper can
/// see it. That is the single most expensive thing this feature could get wrong, and
/// [MembershipTier.liveOnStorefront] is the one a screen may badge.
///
/// -----------------------------------------------------------------------------------------------
/// THE INTERNAL NAME AND THE PUBLIC NAME ARE DIFFERENT STRINGS AND BOTH TRAVEL
/// -----------------------------------------------------------------------------------------------
///
/// `customer_segments.name` is the merchant's own label ("Whales") and `tier_public_name` is the only
/// string a shopper reads ("Gold members"). The web screen prints them side by side so a merchant can
/// check which is which. They are separate fields here for the same reason: an app that showed the
/// internal one to a shopper would break the disclosure rule, and an app with one field for both
/// could not render the screen this mirrors.
///
/// -----------------------------------------------------------------------------------------------
/// `rule_missing` IS NOT DERIVABLE FROM `customers_count`
/// -----------------------------------------------------------------------------------------------
///
/// `SegmentDefinition` DROPS a stored rule it does not recognise, because the row outlives the code.
/// So a dynamic segment with an empty definition matches nobody — and that is honestly zero, exactly
/// like a well-configured segment nobody is in today. The web screen prints the distinction and the
/// server publishes it; a client cannot compute it.
///
/// NOTHING IS COMPUTED HERE. No count, no "is it live" arithmetic, no re-spelling of the disclosure
/// predicate: the server asks `ProgrammeTier::publishedFor()`, which is the authoritative query, and
/// a third copy of *"published AND the public name is not blank"* is how a phone comes to say "live"
/// about a tier no shopper can see.
library;

/// THE TIER BLOCK, AS BOTH DOORS SEND IT.
///
/// The LIST door sends a strict SUBSET of the detail door's block — everything except [benefit],
/// which is a paragraph and belongs on the detail screen. One class reads both, with [benefit] null
/// on a list row; two classes for one concept is how a rename comes to be carried in one place.
class MembershipTier {
  const MembershipTier({
    required this.published,
    required this.publicName,
    required this.benefit,
    required this.rank,
    required this.shownToShoppers,
  });

  /// The merchant's stored switch. TRUE DOES NOT MEAN A SHOPPER CAN SEE IT — see [shownToShoppers]
  /// and the library note.
  final bool published;

  /// The only string a shopper reads. Null when the merchant has authored none, which is exactly
  /// when [shownToShoppers] is false however `published` reads.
  final String? publicName;

  /// The merchant's own sentence about what the tier is worth. NEVER derived from a price list —
  /// deriving it would disclose the segment's pricing arrangement, which the owner's ruling forbids.
  /// Always null on a list row, because the list door does not send it.
  final String? benefit;

  /// Higher ranks are shown first. Zero when unranked.
  final int rank;

  /// **THE ONE A SCREEN MAY BADGE.** `ProgrammeTier::publishedFor()`'s own answer, not a second
  /// spelling of it.
  final bool shownToShoppers;

  /// True when the merchant has switched a tier on and a shopper still cannot see it, which is the
  /// state this feature exists to make visible. Asked as one question because the screen says one
  /// thing about it: finish the public name, or the switch does nothing.
  bool get publishedButInvisible => published && !shownToShoppers;

  factory MembershipTier.fromJson(Map<String, dynamic> json) {
    return MembershipTier(
      published: _bool(json['published']),
      publicName: _text(json['public_name']),
      benefit: _text(json['benefit']),
      rank: _int(json['rank']),
      shownToShoppers: _bool(json['shown_to_shoppers']),
    );
  }

  static const MembershipTier none = MembershipTier(
    published: false,
    publicName: null,
    benefit: null,
    rank: 0,
    shownToShoppers: false,
  );
}

/// ONE SEGMENT, as either door describes it.
///
/// [customersCount] is the figure both the web screen and this one print, and it is COMPUTED per
/// request rather than stored: a dynamic segment's membership IS its rule evaluated now, and the web
/// handler's own note records why a cached `member_count` column would be the thing that drifts.
class MembershipSegment {
  const MembershipSegment({
    required this.id,
    required this.name,
    required this.kind,
    required this.kindLabel,
    required this.isDynamic,
    required this.ruleMissing,
    required this.customersCount,
    required this.tier,
  });

  /// The same segment carrying a different tier, for a write that has just been accepted.
  ///
  /// EVERY OTHER FIELD IS COPIED RATHER THAN RE-READ. The write door answers the tier and the row's
  /// id and name, deliberately and not by omission, so a screen that rebuilt the whole record from
  /// that response would lose `customers_count`, `kind_label` and `rule_missing` — three fields the
  /// list row prints. Copying keeps those and replaces only what the server actually re-stated.
  MembershipSegment withTier(MembershipTier replacement) => MembershipSegment(
        id: id,
        name: name,
        kind: kind,
        kindLabel: kindLabel,
        isDynamic: isDynamic,
        ruleMissing: ruleMissing,
        customersCount: customersCount,
        tier: replacement,
      );

  final int id;

  /// THE MERCHANT'S INTERNAL LABEL. It travels because this is the merchant's own door and the
  /// screen's whole purpose is to print it beside the public name. It must never reach a shopper.
  final String name;

  /// The stable machine value (`static` / `dynamic`) — what a write would have to send back.
  final String kind;

  /// The display string, already composed in the merchant's language by the server.
  final String kindLabel;

  final bool isDynamic;

  /// A DYNAMIC SEGMENT WHOSE STORED RULE NO LONGER PARSES. See the library note: it is not
  /// derivable from [customersCount], and reading a zero as "nobody matches" when the rule was
  /// dropped is how a merchant comes to believe a working segment is empty.
  ///
  /// Always false on the DETAIL door, which does not send it — the detail screen shows one segment
  /// and the list it came from carries the flag.
  final bool ruleMissing;

  final int customersCount;

  final MembershipTier tier;

  factory MembershipSegment.fromJson(Map<String, dynamic> json) {
    final Object? tier = json['tier'];

    return MembershipSegment(
      id: _int(json['id']),
      name: _text(json['name']) ?? '',
      kind: _text(json['kind']) ?? '',
      kindLabel: _text(json['kind_label']) ?? '',
      isDynamic: _bool(json['is_dynamic']),
      ruleMissing: _bool(json['rule_missing']),
      customersCount: _int(json['customers_count']),
      tier: tier is Map<String, dynamic>
          ? MembershipTier.fromJson(tier)
          : MembershipTier.none,
    );
  }
}

/// THE WHOLE ANSWER OF `GET api/admin/customer-segments`.
///
/// THE PAGINATION KEYS ARE `Api\DashboardController::CustomerList()`'s, key for key, which is why
/// this reads them with the same names rather than inventing a third spelling inside one API.
class MembershipSegmentPage {
  const MembershipSegmentPage({
    required this.segments,
    required this.total,
    required this.perPage,
    required this.currentPage,
    required this.lastPage,
    required this.hasMore,
  });

  final List<MembershipSegment> segments;
  final int total;
  final int perPage;
  final int currentPage;
  final int lastPage;
  final bool hasMore;

  /// This page with one row's tier replaced, leaving every other row and the pagination untouched.
  ///
  /// A SEGMENT ID THIS PAGE DOES NOT HOLD CHANGES NOTHING rather than appending a row: the merchant
  /// may have paged away while the write was in flight, and inventing a row on the page they are
  /// looking at would show them a segment that is not in this slice of the list.
  MembershipSegmentPage withTier(int segmentId, MembershipTier replacement) {
    if (segmentId <= 0) {
      return this;
    }

    return MembershipSegmentPage(
      segments: segments
          .map((segment) =>
              segment.id == segmentId ? segment.withTier(replacement) : segment)
          .toList(growable: false),
      total: total,
      perPage: perPage,
      currentPage: currentPage,
      lastPage: lastPage,
      hasMore: hasMore,
    );
  }

  static const MembershipSegmentPage empty = MembershipSegmentPage(
    segments: <MembershipSegment>[],
    total: 0,
    perPage: 25,
    currentPage: 1,
    lastPage: 1,
    hasMore: false,
  );

  /// Read the envelope's `data`, wherever the transport put it.
  ///
  /// `ApiResponser::success()` wraps the handler's array in `{status, message, data}` and this app's
  /// network layer sometimes hands a caller the whole envelope and sometimes the inner map. Both are
  /// accepted, in that order, rather than assuming one — the shape a test stubs and the shape
  /// production answers with must not be allowed to differ here.
  factory MembershipSegmentPage.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> body = _body(json);
    final Object? pagination = body['pagination'];

    final Map<String, dynamic> page =
        pagination is Map<String, dynamic> ? pagination : <String, dynamic>{};

    return MembershipSegmentPage(
      segments: _list(body['segments'])
          .map(MembershipSegment.fromJson)
          .toList(growable: false),
      total: _int(page['total']),
      // 25 ONLY AS A FLOOR FOR AN ANSWER THAT CARRIED NONE. The server's page size is the web
      // screen's own and is not a number this client gets to choose; it is never used to paginate.
      perPage: page['per_page'] == null ? 25 : _int(page['per_page']),
      currentPage: page['current_page'] == null ? 1 : _int(page['current_page']),
      lastPage: page['last_page'] == null ? 1 : _int(page['last_page']),
      hasMore: _bool(page['has_more']),
    );
  }
}

/// THE WHOLE ANSWER OF `GET api/admin/customer-segments/{id}/tier`.
class MembershipTierDetail {
  const MembershipTierDetail({required this.segment});

  final MembershipSegment segment;

  /// The detail door nests the tier under its own key and the segment under another, so this
  /// stitches the two into the one object the list already hands a screen. A screen that had to
  /// branch on which door its data came from is a screen with two layouts for one record.
  factory MembershipTierDetail.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> body = _body(json);

    final Object? segment = body['segment'];
    final Object? tier = body['tier'];

    final Map<String, dynamic> merged = <String, dynamic>{
      ...(segment is Map<String, dynamic> ? segment : <String, dynamic>{}),
      'tier': tier is Map<String, dynamic> ? tier : <String, dynamic>{},
    };

    return MembershipTierDetail(segment: MembershipSegment.fromJson(merged));
  }
}

/// WHAT THE WRITE DOOR ANSWERS: the tier as it now stands, and a sentence saying which way it went.
///
/// THE TIER BLOCK IS PARSED BY `MembershipTier.fromJson` AND NOT BY A SECOND PARSER, because the
/// write answers a key-identical block to the read -- asserted server-side by
/// `Mkt005SegmentTierApiContractTest`, which checks the write's tier keys against the READ's own
/// constant. One record, one parser; a second would be free to drift.
///
/// `message` IS CARRIED RATHER THAN COMPOSED HERE. "Saved" is true of every transition and tells a
/// merchant nothing about whether a label is now live on their storefront, which is the one thing
/// they opened the sheet to change. The server distinguishes four cases and this app prints its
/// sentence, so the phone and the browser say the same words rather than nearly the same.
class MembershipTierWriteResult {
  const MembershipTierWriteResult({
    required this.segmentId,
    required this.message,
    required this.tier,
  });

  final int segmentId;
  final String message;
  final MembershipTier tier;

  factory MembershipTierWriteResult.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> body = _body(json);

    final Object? segment = body['segment'];
    final Object? tier = body['tier'];

    return MembershipTierWriteResult(
      segmentId: segment is Map<String, dynamic> ? _int(segment['id']) : 0,
      message: _text(body['message']) ?? '',
      tier: MembershipTier.fromJson(
        tier is Map<String, dynamic> ? tier : <String, dynamic>{},
      ),
    );
  }
}

Map<String, dynamic> _body(Map<String, dynamic> json) {
  final Object? inner = json['data'];

  return inner is Map<String, dynamic> ? inner : json;
}

String? _text(Object? value) {
  if (value == null) return null;

  final String text = value.toString().trim();

  return text.isEmpty ? null : text;
}

/// NO SILENT COERCION OF A SENTENCE INTO A FIGURE. A non-numeric value reads as zero rather than
/// throwing, because one unreadable figure must not empty a merchant's whole segment list.
int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString().trim() ?? '') ?? 0;
}

/// STRICT, AND FALSE BY DEFAULT.
///
/// `"0"` IS TRUTHY IN BOTH LANGUAGES, and the direction matters here: an absent or unreadable
/// `shown_to_shoppers` read as TRUE would badge a tier live on the strength of nothing. False is the
/// safe reading of "we were not told" for every flag in this file.
bool _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value == 1;

  final String text = value?.toString().trim().toLowerCase() ?? '';

  return text == 'true' || text == '1';
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];

  return value.whereType<Map<String, dynamic>>().toList(growable: false);
}

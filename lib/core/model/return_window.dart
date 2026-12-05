import 'package:get/get.dart';

/// `P04-RET-02` -- THE RETURN WINDOW, CLIENT SIDE. OWNER DECISION 10, 2026-12-05.
/// =================================================================================================
///
/// The ruling: *"Authorize a configurable return window. The proposed initial default is 14 calendar
/// days from confirmed delivery, not from order creation ... Expose the policy consistently through
/// the storefront, merchant interface and Flutter where applicable."*
///
/// WHAT THIS CLASS IS. A PREDICATE OVER FIVE STRINGS, and nothing more. It touches no network, holds
/// no state, and decides exactly one thing: WHAT A MERCHANT'S SCREEN SAYS about an order's return
/// entitlement. The server is the sole authority on the entitlement itself --
/// `App\Services\ReturnWindowPolicy` reads the terms SNAPSHOTTED ONTO THE ORDER at creation, so a
/// merchant changing the setting afterwards cannot move an order that already exists, which is the
/// ruling's own clause. This class never computes a window, never counts a day and never decides
/// whether a return is allowed.
///
/// WHY NOT COMPUTE IT HERE, when the payload carries both the closing date and the day count? Two
/// reasons, both measured in repo A:
///
///   1. **The anchor is `orders.delivery_date`, a `date` column that MySQL TRUNCATES and SQLite does
///      not** -- all four of its writers assign a Carbon carrying a time. The arithmetic therefore
///      depends on the engine, and repo A verifies it against a real MariaDB
///      (`verify-return-window-boundary-on-mysql.php`, 41 checks). A second implementation on a
///      phone, against a clock the merchant can set, would be a third answer nobody verified.
///   2. **A window that is not enforceable must not look like a window that is.** Three of the five
///      states below mean *"no entitlement can be stated"*, and the right client behaviour for them
///      is to say so or say nothing -- never to fill the gap with a date.
///
/// SO THE SERVER'S FIVE KEYS ARE PRINTED, AND THE STATE DECIDES WHICH. `return_window_state` is the
/// STABLE key this class branches on; the sentences are resolved from it in the merchant's own
/// language, exactly as `FulfilmentStage` resolves its labels rather than printing
/// `fulfilment_stage_label` -- the admin API does not run `SetLocate`, so a server-rendered string
/// arrives in the APPLICATION default language and not the merchant's.
class ReturnWindow {
  const ReturnWindow._();

  /// No policy was recorded for this order. EVERY ORDER PLACED BEFORE THIS FEATURE EXISTED, and
  /// every order in an environment where the snapshot migration has not been run.
  ///
  /// NOT A REFUSAL AND NOT AN ERROR. The ruling forbids retrospective denial of existing legitimate
  /// return rights, so the server never enforces a window it did not record -- a return on such an
  /// order is permitted however old it is. The screen therefore draws NOTHING at all for this
  /// state: a row reading "unknown" would invite a merchant to refuse a return the platform
  /// actually allows.
  static const String notRecorded = 'policy_not_recorded';

  /// The order has not been delivered, so its window has not started. The clock runs from CONFIRMED
  /// DELIVERY and not from the order date, which is the ruling's own distinction.
  static const String notDelivered = 'not_delivered';

  /// Delivered, but no delivery date was recorded -- so no window can be computed from evidence.
  ///
  /// *"Do not invent a delivery date for historical orders where evidence is missing."* This state
  /// exists so that instruction has somewhere to be SAID. Not enforceable: the server permits the
  /// return. The merchant sees why, rather than seeing a blank.
  static const String dateNotRecorded = 'delivery_date_not_recorded';

  /// The window is open. [daysLeft] says how many days remain, and 0 means TODAY IS THE LAST DAY --
  /// the closing day is inside the window, verified on a real engine.
  static const String open = 'open';

  /// The window has closed. A DISCRETIONARY return is refused from here on; a statutory one is not
  /// -- see [statutoryNoteKey].
  static const String closed = 'closed';

  /// The five states the server can send, in the order a single order passes through them.
  static const List<String> states = <String>[
    notRecorded,
    notDelivered,
    dateNotRecorded,
    open,
    closed,
  ];

  /// The state a payload names, or [notRecorded] for anything this client does not recognise.
  ///
  /// UNRECOGNISED FALLS TO [notRecorded], WHICH DRAWS NOTHING. Compared strictly, like
  /// `FulfilmentStage.stageOf`: the server writes one of five literals and a sixth value was not
  /// written by this product. The fallback is the SILENT state rather than a guess, because every
  /// other state makes a claim about a customer's entitlement and this client would have no basis
  /// for making one.
  static String stateOf(Object? raw) {
    if (raw is! String) return notRecorded;

    final value = raw.trim();

    return states.contains(value) ? value : notRecorded;
  }

  /// Whether a screen should draw anything at all for [state].
  ///
  /// False for [notRecorded] only. The other four each state a fact a merchant handling a return
  /// needs, including the two that mean "not enforceable" -- a named absence is a different thing
  /// from a blank, which is the lesson `FulfilmentStage.noTargetsReasonFor` records.
  static bool isWorthShowing(String state) => state != notRecorded;

  /// The one-line sentence for [state], in the merchant's language.
  ///
  /// [daysLeft] and [closesOn] come from the payload and are printed, never derived. A null or
  /// unusable `days_left` on an open window falls back to the dateless sentence rather than
  /// printing "null days": the server sends the count and the date together, so the fallback is
  /// one line of defence and not an expected path.
  static String sentenceFor(String state, {int? daysLeft, String? closesOn}) {
    switch (state) {
      case open:
        if (daysLeft == null) return 'return_window_open_unknown_days'.tr;
        if (daysLeft <= 0) return 'return_window_last_day'.tr;

        return 'return_window_days_left'.trParams(<String, String>{
          'count': daysLeft.toString(),
        });

      case closed:
        final when = (closesOn ?? '').trim();

        if (when.isEmpty) return 'return_window_closed_unknown_date'.tr;

        return 'return_window_closed_on'.trParams(<String, String>{
          'date': when,
        });

      case notDelivered:
        return 'return_window_not_started'.tr;

      case dateNotRecorded:
        return 'return_window_date_not_recorded'.tr;

      default:
        // NOT `state.tr`. GetX answers with the KEY when a lookup misses, so an unrecognised value
        // would be printed to the merchant verbatim -- the defect `FulfilmentStage.labelFor`'s
        // `default:` records.
        return 'return_window_not_recorded'.tr;
    }
  }

  /// Whether [state] is one the server will actually enforce against a shopper's request.
  ///
  /// Only [closed] is, and only for a discretionary reason. Published as a predicate so a screen
  /// cannot read "not open" as "refused": three of the five states are NOT OPEN and NOT ENFORCED.
  static bool isEnforced(String state) => state == closed;

  /// The note that must accompany a closed window, naming what the setting cannot take away.
  ///
  /// *"Do not use the setting to remove mandatory rights relating to defective, incorrect or
  /// otherwise protected goods."* Server-side that is a CONSTANT consulted before any window
  /// (`ReturnWindowPolicy::PROTECTED_REASONS`), so a closed window still accepts a defective,
  /// misdescribed or wrongly-shipped item. A merchant reading "closed" with nothing beside it would
  /// reasonably conclude the opposite, so the note is part of the closed state and not an extra.
  ///
  /// A GETTER OVER A LITERAL, NOT `someConstant.tr` AT THE CALL SITE, and the reason is a test that
  /// caught the first draft doing it. `every_tr_key_resolves_test.dart` reads `lib/` and proves
  /// every LITERAL `.tr` key is in both language maps; a `.tr` on a non-literal cannot be checked
  /// that way, so it carries a counted baseline of 14 call sites and a note that each new one
  /// "needs a human to confirm every value it can take is in both maps". Spelling the key here
  /// makes it checkable by machine instead, and the baseline stays where it was.
  static String get statutoryNote => 'return_window_statutory_note'.tr;
}

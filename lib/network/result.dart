// network_result.dart

enum FailureReason {
  network,
  timeout,
  unauthorized,
  validation,
  notFound,

  /// HTTP 429. Added because server-side rate limiting is arriving: without a
  /// reason of its own a throttled merchant saw the generic "an error
  /// occurred" and retried immediately, making the throttling worse.
  rateLimited,

  unknown,
}

/// P2-07-13. The message to show for a failure, keeping a REFUSAL distinguishable from a fault.
///
/// WHY THIS EXISTS. Several screens discarded the server's message and showed their own
/// ("Failed to load orders") for every failure alike. That was fine while the only failures were
/// network faults — and became wrong the moment the API started refusing on permission: a staff
/// member who may not read orders was told the orders *failed to load*, which is the same
/// dishonesty as a withheld figure rendered as `0`. They would retry, and retry, and the screen
/// would keep blaming itself for a refusal.
///
/// [FailureReason.unauthorized] covers 401 and 403 both. For a 401 the session is already being
/// cleared and the user bounced to the login screen, so which string shows barely matters; for a
/// 403 the server's own message ("You do not have permission to perform this action.", or
/// `action_not_permitted` when the server sent none) is the only honest thing to say.
///
/// Every other reason keeps the caller's [fallback], which stays specific to the screen.
String failureMessage(FailureReason reason, String message, String fallback) {
  if (reason == FailureReason.unauthorized && message.trim().isNotEmpty) {
    return message;
  }

  return fallback;
}

sealed class Result<T> {
  const Result();

  R fold<R>({
    required R Function(T data) onSuccess,
    required R Function(
      FailureReason reason,
      String message,
      Map<String, dynamic>? validationErrors,
    )
    onFailure,
  }) {
    if (this is Success<T>) {
      return onSuccess((this as Success<T>).data);
    } else {
      final failure = this as Failure<T>;
      return onFailure(
        failure.reason,
        failure.message,
        failure.validationErrors,
      );
    }
  }
}

class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends Result<T> {
  final FailureReason reason;
  final String message;
  final Map<String, dynamic>? validationErrors;

  /// Whether the error response carried the API's OWN envelope -- i.e. whether a HANDLER answered.
  ///
  /// ADDED BECAUSE A STATUS CODE IS NOT ALWAYS THE WHOLE ANSWER, and 404 is the case where it is
  /// not. An unrouted path answers 404 before any middleware runs, and a handler refusing an absent
  /// row answers 404 too; the first means "this server has not been widened", the second means
  /// "that row is gone", and `NotificationReadState.supportAfterFailure` was turning a whole
  /// session's server-backed read state off on either. See [apiEnvelopePresent].
  ///
  /// DEFAULTS TO FALSE, so every existing construction is unchanged. The only construction that
  /// can set it is the one that has a parsed body to look at: a transport failure (a timeout, a
  /// dropped connection) has no body and is never classified `notFound`, so the default cannot
  /// make a fault look like a routing answer.
  final bool carriedApiEnvelope;

  const Failure(
    this.reason,
    this.message, {
    this.validationErrors,
    this.carriedApiEnvelope = false,
  });
}

/// Reads a human-readable message out of a decoded API response body.
///
/// R7-N6. Twenty-six call sites across twelve controllers read the message as
/// `data['data']['message']`, and `?? 'fallback'` DOES NOT make that safe: the
/// `[]` runs on `data['data']` first, so when the server answers
/// `{"status": 1}` with no `data` object at all, the index throws
/// NoSuchMethodError on null before the `??` is ever reached. Two of those
/// sites (home_controller setStoreIdData) had no fallback either, so a
/// present-but-null message reached commonToast -- whose parameter is a
/// non-nullable String (common_snak_bar_widget.dart:33-34) -- and threw a
/// TypeError.
///
/// Both failures land INSIDE `onSuccess`, which is what makes them worse than
/// a visible crash: everything after the toast in that closure is skipped. In
/// setStoreIdData that meant Prefs.setStoreID, the FCM re-registration and
/// StoreChangeService.notifyStoreChanged all silently did not run, leaving the
/// app pointed at the OLD store while the server had already switched.
///
/// The precedence mirrors the one hand-written correctly at
/// product_controller.dart:143, which is the pattern this generalises:
/// nested `data.message` first, then a top-level `message`, then `error`,
/// then [fallback].
String apiMessage(dynamic body, {String fallback = 'Error'}) {
  if (body is! Map) return fallback;

  final nested = body['data'];
  if (nested is Map) {
    final message = nested['message'];
    if (message != null && message.toString().trim().isNotEmpty) {
      return message.toString();
    }
  }

  for (final key in const ['message', 'error']) {
    final value = body[key];
    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString();
    }
  }

  return fallback;
}

/// Reads a value out of a decoded API response body by PATH, returning null
/// instead of throwing when any level of the path is missing, null, or not a
/// Map.
///
/// R7-N6 (second half). `apiMessage` above fixed the twenty-odd `message`
/// reads, but the same crash shape exists for every OTHER nested read of a
/// decoded body, and those are worse: a message read that throws costs a
/// toast, whereas `data['data']['user_info']['current_store']` throwing in
/// store_setting_controller.deleteStoreData skips the `Prefs.setStoreID` that
/// follows it, so the app stays pointed at a store the server has just
/// deleted.
///
/// Why `[]` cannot be made safe at the call site:
///
///   * `data['data']['x'] ?? fallback` evaluates `data['data']['x']` FIRST.
///     When `data['data']` is absent the index runs on null and throws
///     NoSuchMethodError before `??` is ever consulted. The `??` makes the
///     expression LOOK guarded, which is why 24 of these survived review.
///   * `data['data']?['x']` guards null but NOT a wrong type: the server
///     answering `{"data": "ok"}` or `{"data": []}` still throws, because
///     String and List both reject a String subscript.
///
/// This walks the path and type-checks every level, so a missing key, an
/// explicit null, a scalar where an object was expected, and a list where an
/// object was expected all yield null.
dynamic apiValueAt(dynamic body, List<String> path) {
  dynamic node = body;

  for (final key in path) {
    if (node is! Map) return null;
    node = node[key];
  }

  return node;
}

/// [apiValueAt] coerced to a String, with [fallback] for absent, null and
/// blank values.
///
/// The `.toString()` is deliberate and is the second half of the fix. These
/// values are assigned straight into `TextEditingController.text`, into an
/// `RxString`, and passed to `commonToast(String msg, ...)` -- all three
/// NON-NULLABLE String positions (common_snak_bar_widget.dart:33). A JSON
/// number or bool reaching one of those is a TypeError, and `reward_point`
/// and `current_store` are exactly the fields a Laravel controller is most
/// likely to hand back unquoted: `loyality_controller.dart:45` assigned
/// `data['data']['reward_point']` directly to `.text`, so a server answering
/// `"reward_point": 150` instead of `"150"` crashed the settings screen.
String apiText(dynamic body, List<String> path, {String fallback = ''}) {
  final value = apiValueAt(body, path);

  if (value == null) return fallback;

  final text = value.toString();

  return text.trim().isEmpty ? fallback : text;
}

/// [value] as a JSON object, or an empty object when it is anything else.
///
/// R7-N6 (third half). The remaining half of the nested-read defect is not the
/// `data['a']['b']` subscript the ratchet already guards -- it is the
/// shape-blind handoff to a nested parser:
///
///     data = json['data'] != null ? Model.fromJson(json['data']) : null;
///
/// `!= null` guards null and NOTHING ELSE, and `Model.fromJson` is declared
/// `fromJson(Map<String, dynamic> json)`, so a List or a String arriving in
/// `json['data']` is an implicit-downcast TypeError at the call. `"data": []`
/// is not hypothetical: Laravel serialises an EMPTY Eloquent collection as a
/// JSON array, so the endpoint that answers `{"data": {...}}` with one row
/// answers `{"data": []}` with none, and the parse that worked all through
/// testing throws in production the first time a merchant has no rows.
///
/// Measured before this helper existed, by
/// `test/network/response_shape_resilience_test.dart`: 132 of 353 rows red
/// across 25 of 32 response models.
///
/// `Map<String, dynamic>.from` rather than a cast, because it also accepts the
/// `Map<dynamic, dynamic>` that a platform channel or a re-decoded FCM payload
/// produces -- `customer_orders_model.dart` was already calling `.from` by
/// hand for exactly that reason, and `.from` on a List throws, which is the
/// bug this replaces.
Map<String, dynamic> jsonMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

/// [value] as a JSON array, or an empty list when it is anything else.
///
/// The mirror image of [jsonMap], and it replaces two shapes that both throw:
///
///   * `json['k'] != null` followed by `json['k'].forEach(...)` -- `forEach`
///     on a String, a number or a bool is a NoSuchMethodError, and on a Map it
///     is a TypeError because `Map.forEach` takes TWO arguments.
///   * `json['k'] as List? ?? []` -- the cast throws on a Map or a scalar
///     before the `??` is consulted, exactly as `['a']['b'] ?? fallback` does.
///
/// `const` so the empty case allocates nothing on a hot list parse.
List<dynamic> jsonList(dynamic value) =>
    value is List ? value : const <dynamic>[];

/// Whether a decoded body is the backend REFUSING, rather than succeeding.
///
/// WS K. `ApiResponser::error()` on the Laravel side returns **HTTP 200** with
/// `{"status": 0, ...}` by default — 401 has to be passed explicitly, and
/// mostly is not (CLAUDE.md records this, and the shipped app force-logs-out on
/// any 401, which is why the backend avoids them). So a refusal arrives at
/// `onSuccess`, not `onFailure`: the transport succeeded, the operation did
/// not.
///
/// Measured: 22 `onSuccess` closures in lib/ already check `data['status']`
/// before acting, and 14 that show a GREEN SUCCESS TOAST did not. Several of
/// those also mutated local state as though the write had happened —
/// `orderList.removeWhere(...)` took the row off the list for an order the
/// server declined to delete, and `Get.back()` closed the sheet. The merchant
/// watched the thing disappear and found it still there on refresh.
///
/// ------------------------------------------------------------------------
/// THE PRECEDENCE IS DELIBERATELY ASYMMETRIC: it fails OPEN on absence and
/// CLOSED only on an explicit refusal.
///
/// Not every endpoint this app calls sends `status`. Treating a missing field
/// as a refusal would break every one of those screens at once — which is the
/// opposite of the compatibility this change has to preserve. So the question
/// asked is narrow: *did the server say no?* Anything that is not an explicit
/// no is left exactly as it behaves today.
///
/// The refusal values are the ones the backend really emits, not a guess:
/// `ApiResponser` writes `0`, `FlashSaleController::updateStatus` writes
/// `false`, and a JSON-encoded form post can deliver either as a string.
/// ------------------------------------------------------------------------
///
/// ========================================================================
/// `P04-FL-03` -- IT READS `success` TOO, AND NOT READING IT WAS A FALSE
/// SUCCESS ON THE ONE ENDPOINT THIS APP WRITES ORDER STATUSES THROUGH.
/// ========================================================================
///
/// MEASURED on repo A's `Api\DashboardController::updateStatus()`, the handler
/// behind [API.updateOrderStatusUrl]. Every one of its twelve
/// `response()->json([...])` exits keys the outcome on **`success`** and NONE
/// of them writes a `status` key -- so five HTTP-200 refusals (a validation
/// failure that is a 200 rather than a 422, two order-state refusals, the
/// `FulfilmentStateMachine` refusal behind owner decisions `H2`/`H4`, and the
/// `CodSettlementRule` refusal behind `J57`) arrived in `onSuccess` and this
/// predicate answered **false** for each.
///
/// What the merchant then saw was not a generic failure. It was a GREEN
/// SUCCESS TOAST, with `orderDetail.orderStatus` already overwritten with the
/// status the server had just declined to write and the list re-fetched around
/// it. The app reported the opposite of what happened, which is the shape this
/// helper was introduced to end.
///
/// WHY IT WENT UNSEEN. `order_status_transitions.dart`'s docblock stated the
/// protection in terms -- *"answers HTTP 200 with `success: false` ... which
/// `OrderController.updateOrderStatus` already detects (`apiRefused`)"* -- and
/// `success_toast_requires_status_check_test.dart` confirms a check is PRESENT
/// without being able to ask whether it reads the key this endpoint sends. A
/// comment asserting a guard is not the guard.
///
/// THE ASYMMETRY IS UNCHANGED, which is what makes a second key safe to read:
/// an explicit refusal value is a refusal, an explicit success value is not,
/// and a body carrying NEITHER key behaves exactly as it did. Nothing starts
/// refusing on absence, so no screen that sends neither key moves.
///
/// `status` IS CONSULTED FIRST. No endpoint sends both today; if one ever
/// does, `status` is the key `ApiResponser` owns and the one the 22
/// hand-written call sites already read, so it stays authoritative.
bool apiRefused(dynamic body) {
  if (body is! Map) return false;

  for (final key in const ['status', 'success']) {
    final verdict = _outcomeOf(body, key);
    if (verdict != null) return verdict;
  }

  return false;
}

/// Whether [body] carries this API's own envelope at all -- i.e. whether a HANDLER answered.
///
/// NOT "was it refused". A success envelope on an error status is still an envelope: the question
/// this answers is whether the response came out of a handler or out of the router, and
/// `{"status": 1}` with an HTTP 404 could only have come from a handler.
///
/// THE SAFE SET IS ENUMERATED AND EVERYTHING ELSE IS A ROUTING FAILURE BY DEFAULT. The shapes that
/// arrive on a 404 are Laravel's own `{"message":"The route ... could not be found."}`, a proxy's
/// HTML page, an empty body, and a JSON array -- and a list of those is always short by the one
/// nobody thought of, which is the census failure CLAUDE.md records as reporting ONE dynamic
/// raw-SQL site where there were FIFTEEN. So the envelope is whitelisted instead.
///
/// IT REUSES [_outcomeOf] RATHER THAN RE-READING THE KEYS, for the reason that helper's own
/// docblock gives about two inline checks being two vocabularies: an explicit null, an absent key
/// and an unrecognised value are all "no answer" here as well, so a body cannot read as a handler
/// answer under one rule and not the other.
bool apiEnvelopePresent(dynamic body) {
  if (body is! Map) return false;

  for (final key in const ['status', 'success']) {
    if (_outcomeOf(body, key) != null) return true;
  }

  return false;
}

/// Whether [key] of [body] says the operation was REFUSED (true), SUCCEEDED
/// (false), or says nothing this app recognises (null).
///
/// ONE RULE FOR BOTH KEYS, deliberately. Two inline checks would be two
/// vocabularies: the day the backend adds a refusal spelling, a second copy is
/// a second place to remember, and the whole reason this defect existed is that
/// one envelope's vocabulary was never asked about the other envelope's key.
///
/// NULL IS NOT "SUCCESS". An absent key, an explicit null and an unrecognised
/// value are all "no answer", so [apiRefused] falls through to the next key and
/// then to failing open -- rather than an unknown `status` masking a `success`
/// that does say no.
bool? _outcomeOf(Map<dynamic, dynamic> body, String key) {
  if (!body.containsKey(key)) return null;

  final value = body[key];
  if (value == null) return null;

  if (value is bool) return !value;
  if (value is num) {
    if (value == 0) return true;
    if (value == 1) return false;
    return null;
  }

  switch (value.toString().trim().toLowerCase()) {
    case '0':
    case 'false':
    case 'error':
    case 'fail':
      return true;
    case '1':
    case 'true':
    case 'success':
      return false;
    default:
      return null;
  }
}

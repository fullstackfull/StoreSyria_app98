import '../../network/result.dart';

/// `RET-02` — THE RETURN WINDOW, AS `api/admin/return-policy` HANDS IT OVER.
/// =================================================================================================
///
/// The merchant web panel configures the return window in the Refund tab of Settings
/// (`ReturnPolicySettingController::update`, Owner Decision 10). The admin API gained a READ door onto
/// the SAME authority (`App\Services\ReturnWindowPolicy`), so the app shows the merchant exactly the
/// figure the storefront refund gate enforces. This is the reader of that payload.
///
/// THREE PROPERTIES CARRIED FROM THE SERVER, each a thing this project has got wrong before:
///   - THE FALLBACK-TO-DEFAULT IS DECIDED SERVER-SIDE. `window_days` is already `configuredDaysFor()`,
///     so an unusable stored value has already become the authorised default before it reaches here;
///     this model never parses the raw setting itself and so cannot drift from the gate.
///   - THE STATUTORY CARVE-OUT TRAVELS AS THE EXACT STORED STRINGS. [protectedReasons] is the three
///     reasons the window can never bound — defective, incorrect or misdescribed goods — so the app
///     shows the real carve-out rather than a second copy that could go stale.
///   - NO MONEY TRAVELS. A return window is a number of days and a policy; this model reads no price
///     or currency.
///
/// Everything fails closed: a payload that cannot be read yields [ReturnPolicyView.empty], which says
/// `readable == false` — "nothing could be read", never a window of zero.
class ReturnPolicyView {
  /// Whether the payload could be read at all. False is "nothing could be read", never "the window is
  /// zero" (a window of 0 is a legitimate configuration that arrives with `readable == true`).
  final bool readable;

  /// The store's configured window in calendar days, with the authorised fallback already applied by
  /// the server.
  final int windowDays;

  /// The platform's authorised default, so the app can say when a store is on the default.
  final int defaultWindowDays;

  /// The ceiling a merchant may configure.
  final int maxWindowDays;

  /// The basis the window counts from (`confirmed_delivery`).
  final String basis;

  /// The terms version, bumped if the SHAPE of the stored terms ever changes.
  final int termsVersion;

  /// The reasons the window can never bound, as the exact stored strings the shopper's refund form
  /// posts.
  final List<String> protectedReasons;

  const ReturnPolicyView({
    required this.readable,
    required this.windowDays,
    required this.defaultWindowDays,
    required this.maxWindowDays,
    required this.basis,
    required this.termsVersion,
    required this.protectedReasons,
  });

  /// Fail-closed: nothing could be read.
  factory ReturnPolicyView.empty() => const ReturnPolicyView(
        readable: false,
        windowDays: 0,
        defaultWindowDays: 0,
        maxWindowDays: 0,
        basis: '',
        termsVersion: 0,
        protectedReasons: <String>[],
      );

  /// True when the configured window is the platform's authorised default.
  bool get isDefault => readable && windowDays == defaultWindowDays;

  /// Build from the whole `data` block. Anything that is not a Map fails closed.
  factory ReturnPolicyView.fromData(dynamic data) {
    if (data is! Map) {
      return ReturnPolicyView.empty();
    }

    final map = Map<String, dynamic>.from(data);

    final protected = <String>[];
    for (final r in jsonList(map['protected_reasons'])) {
      protected.add(r.toString());
    }

    return ReturnPolicyView(
      readable: true,
      windowDays: _int(map['window_days']) ?? 0,
      defaultWindowDays: _int(map['default_window_days']) ?? 0,
      maxWindowDays: _int(map['max_window_days']) ?? 0,
      basis: _string(map['basis']),
      termsVersion: _int(map['terms_version']) ?? 0,
      protectedReasons: protected,
    );
  }
}

String _string(dynamic value) => value == null ? '' : value.toString();

int? _int(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

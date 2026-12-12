import 'package:get/get.dart';
import 'package:store_go_app/network/result.dart';

class CurrentPlanResponse {
  final int maxPrice;
  final int status;
  final String message;
  final CurrentPlanData data;

  CurrentPlanResponse({
    required this.maxPrice,
    required this.status,
    required this.message,
    required this.data,
  });

  factory CurrentPlanResponse.fromJson(Map<String, dynamic> json) {
    return CurrentPlanResponse(
      maxPrice: json['max_price'] ?? 0,
      status: json['status'] ?? 0,
      message: json['message'] ?? '',
      data: CurrentPlanData.fromJson(jsonMap(json['data'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'max_price': maxPrice,
      'status': status,
      'message': message,
      'data': data.toJson(),
    };
  }
}

class CurrentPlanData {
  final int storeId;
  final Plan currentPlan;
  final CurrentUserPlan currentUserPlan;

  CurrentPlanData({
    required this.storeId,
    required this.currentPlan,
    required this.currentUserPlan,
  });

  factory CurrentPlanData.fromJson(Map<String, dynamic> json) {
    return CurrentPlanData(
      storeId: json['store_id'] ?? 0,
      currentPlan: Plan.fromJson(jsonMap(json['current_plan'])),
      currentUserPlan:
      CurrentUserPlan.fromJson(jsonMap(json['current_user_plan'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'store_id': storeId,
      'current_plan': currentPlan.toJson(),
      'current_user_plan': currentUserPlan.toJson(),
    };
  }
}

class Plan {
  final int id;
  final String name;
  final num price;
  final String currency;
  final String currencyName;
  final String duration;
  final String durationText;
  final String priceDisplay;
  final PlanLimits limits;
  final PlanFeatures features;
  final bool hasTrial;
  final int trialDays;
  final String description;
  final PlanStatus planStatus;
  final UserSubscription userSubscription;

  Plan({
    required this.id,
    required this.name,
    required this.price,
    required this.currency,
    required this.currencyName,
    required this.duration,
    required this.durationText,
    required this.priceDisplay,
    required this.limits,
    required this.features,
    required this.hasTrial,
    required this.trialDays,
    required this.description,
    required this.planStatus,
    required this.userSubscription,
  });

  /// WHAT THE DURATION ROW PRINTS. Never [durationText], which is English for every merchant —
  /// see [PlanDuration].
  String get durationLabel => PlanDuration.labelFor(duration, serverLabel: durationText);

  factory Plan.fromJson(Map<String, dynamic> json) {
    return Plan(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      price: json['price'] ?? 0,
      currency: json['currency'] ?? '',
      currencyName: json['currency_name'] ?? '',
      duration: json['duration'] ?? '',
      durationText: json['duration_text'] ?? '',
      priceDisplay: json['price_display'] ?? '',
      limits: PlanLimits.fromJson(jsonMap(json['limits'])),
      features: PlanFeatures.fromJson(jsonMap(json['features'])),
      hasTrial: json['has_trial'] ?? false,
      trialDays: json['trial_days'] ?? 0,
      description: json['description'] ?? '',
      planStatus: PlanStatus.fromJson(jsonMap(json['plan_status'])),
      userSubscription:
      UserSubscription.fromJson(jsonMap(json['user_subscription'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'currency': currency,
      'currency_name': currencyName,
      'duration': duration,
      'duration_text': durationText,
      'price_display': priceDisplay,
      'limits': limits.toJson(),
      'features': features.toJson(),
      'has_trial': hasTrial,
      'trial_days': trialDays,
      'description': description,
      'plan_status': planStatus.toJson(),
      'user_subscription': userSubscription.toJson(),
    };
  }
}

class PlanLimits {
  final PlanLimit products;
  final PlanLimit stores;
  final PlanLimit users;

  PlanLimits({
    required this.products,
    required this.stores,
    required this.users,
  });

  factory PlanLimits.fromJson(Map<String, dynamic> json) {
    return PlanLimits(
      products: PlanLimit.fromJson(jsonMap(json['products'])),
      stores: PlanLimit.fromJson(jsonMap(json['stores'])),
      users: PlanLimit.fromJson(jsonMap(json['users'])),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'products': products.toJson(),
      'stores': stores.toJson(),
      'users': users.toJson(),
    };
  }
}

/// A single quota on the merchant's plan: products, stores or users.
///
/// THE SERVER SENDS A STRING FOR AN UNLIMITED PLAN, and this model used to
/// crash on it. `Api\DashboardController` writes
///
///     'max'       => $maxProducts == -1 ? 'Unlimited' : $maxProducts,
///     'remaining' => $remainingProducts == -1 ? 'Unlimited' : $remainingProducts,
///
/// in six places (DashboardController.php:7505-7519), while this class declared
/// `final int max` and parsed it as `json['max'] ?? 0`. `??` substitutes for
/// null ONLY, so the String went straight into an `int`: a TypeError thrown
/// inside `fromJson`, which meant **a merchant on a top-tier plan could not
/// open the My Plan screen at all**.
///
/// THE SENTINEL STAYS THE SERVER'S. Changing the API to send `-1` is a
/// response-shape change that the shipped app depends on, which is an owner
/// decision rather than an engineering one. So the app tolerates what the
/// server sends, and normalises it to the backend's OWN internal sentinel
/// (`-1`, the value `Utility::updateStorageLimit()` and the plan controller
/// already treat as "no ceiling"), exposed through [isUnlimited] so no caller
/// has to know the number.
///
/// Why not `int?` with null for unlimited: `used` and `percentage` stay
/// non-null, and a nullable `max` would push a `?? 0` into every call site —
/// which is how "unlimited" would come to render as a quota of ZERO already
/// exceeded. That is the exact defect the Laravel dashboard's storage card
/// carried (F249), printing the same sentinel as `(MB / -1MB)` over a 0% donut.
class PlanLimit {
  /// `-1` means no ceiling. Read [isUnlimited] rather than comparing.
  final int max;
  final int used;
  final int remaining;
  final double percentage;

  PlanLimit({
    required this.max,
    required this.used,
    required this.remaining,
    required this.percentage,
  });

  /// True when the plan sets no ceiling on this quota.
  bool get isUnlimited => max < 0;

  /// True when [remaining] is not a number because the quota has no ceiling.
  bool get remainingIsUnlimited => remaining < 0;

  /// Reads an int from whatever the API sent: a number, a numeric string, or
  /// the literal `'Unlimited'`.
  ///
  /// Anything it cannot read becomes [fallback] rather than throwing — a plan
  /// screen that renders a wrong number is bad; one that cannot render at all
  /// is worse, and this model is parsed on a screen the merchant opened
  /// deliberately.
  static int _int(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.toLowerCase() == 'unlimited') return -1;
      return int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt() ?? fallback;
    }
    return fallback;
  }

  static double _double(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? 0;
    return 0;
  }

  factory PlanLimit.fromJson(Map<String, dynamic> json) {
    return PlanLimit(
      max: _int(json['max']),
      used: _int(json['used']),
      remaining: _int(json['remaining']),
      percentage: _double(json['percentage']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'max': max,
      'used': used,
      'remaining': remaining,
      'percentage': percentage,
    };
  }
}

class PlanFeatures {
  final bool customDomain;
  final bool subDomain;
  final bool chatgpt;
  final bool pwa;
  final bool shippingMethod;
  final bool enableTax;
  final String storageLimit;

  PlanFeatures({
    required this.customDomain,
    required this.subDomain,
    required this.chatgpt,
    required this.pwa,
    required this.shippingMethod,
    required this.enableTax,
    required this.storageLimit,
  });

  factory PlanFeatures.fromJson(Map<String, dynamic> json) {
    return PlanFeatures(
      customDomain: json['custom_domain'] ?? false,
      subDomain: json['sub_domain'] ?? false,
      chatgpt: json['chatgpt'] ?? false,
      pwa: json['pwa'] ?? false,
      shippingMethod: json['shipping_method'] ?? false,
      enableTax: json['enable_tax'] ?? false,
      storageLimit: json['storage_limit'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'custom_domain': customDomain,
      'sub_domain': subDomain,
      'chatgpt': chatgpt,
      'pwa': pwa,
      'shipping_method': shippingMethod,
      'enable_tax': enableTax,
      'storage_limit': storageLimit,
    };
  }
}

/// THE SUBSCRIPTION LIFECYCLE STATES THE SERVER CAN REPORT, AND WHAT A MERCHANT IS TOLD FOR EACH.
///
/// `plan_status.status` IS A MACHINE VALUE AND WAS BEING PRINTED RAW. Four of the server's own
/// values reach a merchant's screen today — `Api\DashboardController`'s current-plan handler writes
/// `active`, `expired`, `expiring_soon` and `unlimited` — so two of them already rendered as
/// lower-case English tokens on an Arabic screen. `App\Support\Saas\SubscriptionLifecycle` holds
/// NINE more (`trialling`, `in_grace`, `past_grace`, `expiry_unreadable` …) and the SaaS lane's
/// plan-quota change puts them on this key, which is how `in_grace` was about to be shown to a
/// paying merchant.
///
/// THE LABEL IS RESOLVED FROM THE KEY, WITH THE SERVER'S SENTENCE AS THE FALLBACK — the rule
/// `ShipmentFulfilment` and `CodCollectionState.stateLabel` already hold in this app, and the reason
/// is measurable: the admin API resolves `state_label` through
/// `App\Support\Api\OrderStatusContract::localeForRequest()`, which reads **`users.language`** —
/// the language stored for the account, not the language the phone is set to. A merchant who
/// switches this app to Arabic keeps an English `users.language` until they also change it on the
/// web, and the server's sentence would then arrive in English on an Arabic screen.
///
/// So a state this app KNOWS is translated here; a state it does not know prints the server's own
/// sentence, which is at least true; and with neither available the row says the status is
/// unavailable rather than showing a merchant a machine token.
///
/// **DO NOT COLLAPSE THIS TO `stateLabel`.** It is the obvious simplification and it is wrong for
/// the measured reason above, which is a property of the SERVER and not a preference here: the
/// label is resolved from the account's stored `users.language`, which a merchant changes on the
/// web and not in this app. Confirmed as a decision by the integrator on 2026-12-06 and recorded
/// here rather than only in a report, because a docblock is what the next reader has. **`status.tr` would not do**: GetX
/// returns the KEY when a lookup misses, so an unmapped value would be printed verbatim — the exact
/// defect this class exists to close, which is why `ShipmentStates.labelFor` is written as a switch
/// as well.
class PlanLifecycle {
  const PlanLifecycle._();

  // The four `Api\DashboardController` writes today.
  static const String active = 'active';
  static const String expired = 'expired';
  static const String expiringSoon = 'expiring_soon';
  static const String unlimited = 'unlimited';

  // `App\Support\Saas\SubscriptionLifecycle`'s own states, transcribed from its constants.
  static const String notAMerchant = 'not_a_merchant';
  static const String noPlan = 'no_plan';
  static const String noExpiry = 'no_expiry';
  static const String trialling = 'trialling';
  static const String inGrace = 'in_grace';
  static const String pastGrace = 'past_grace';
  static const String expiredGraceUndefined = 'expired_grace_undefined';
  static const String expiryUnreadable = 'expiry_unreadable';

  /// Every state this app can name. A server value outside this set is not an error — see
  /// [labelFor].
  static const List<String> all = <String>[
    active,
    expired,
    expiringSoon,
    unlimited,
    notAMerchant,
    noPlan,
    noExpiry,
    trialling,
    inGrace,
    pastGrace,
    expiredGraceUndefined,
    expiryUnreadable,
  ];

  /// What to print for [state]. [serverLabel] is `plan_status.state_label`, used only when this app
  /// cannot name the state itself.
  static String labelFor(String state, {String serverLabel = ''}) {
    switch (state.trim()) {
      case active:
        return 'plan_state_active'.tr;
      case expired:
        return 'plan_state_expired'.tr;
      case expiringSoon:
        return 'plan_state_expiring_soon'.tr;
      case unlimited:
        return 'plan_state_unlimited'.tr;
      case notAMerchant:
        return 'plan_state_no_subscription'.tr;
      case noPlan:
        return 'plan_state_no_plan'.tr;
      case noExpiry:
        return 'plan_state_no_expiry'.tr;
      case trialling:
        return 'plan_state_trialling'.tr;
      case inGrace:
        return 'plan_state_in_grace'.tr;
      case pastGrace:
        return 'plan_state_past_grace'.tr;
      case expiredGraceUndefined:
        return 'plan_state_expired'.tr;
      case expiryUnreadable:
        return 'plan_state_expiry_unreadable'.tr;
      default:
        return serverLabel.trim().isNotEmpty
            ? serverLabel.trim()
            : 'plan_state_unavailable'.tr;
    }
  }
}

/// HOW OFTEN THE MERCHANT PAYS, IN THE PHONE'S LANGUAGE — the same defect as `D-30`, one row up.
///
/// `plans.duration` holds `Unlimited`, `Month` or `Year` (`Plan::getDurationsArr()`'s own keys),
/// and the server sends a rendered `duration_text` beside it. That text is produced by a bare
/// `__('Per Year')`, and the ADMIN API NEVER RUNS `SetLocate` — so unlike `state_label`, which at
/// least follows the account's stored `users.language`, `duration_text` is resolved against
/// `config('app.locale')` and is **English for everybody**. MEASURED on a rendered Arabic capture
/// of this screen: the duration row read `Yearly` inside an otherwise fully Arabic card.
///
/// So the key is translated here and the server's text is the FALLBACK, exactly as
/// [PlanLifecycle] does it. Matching is case-insensitive because `plans.duration` is a free text
/// column: the seeded rows are capitalised and nothing enforces it.
class PlanDuration {
  const PlanDuration._();

  static const String unlimited = 'unlimited';
  static const String month = 'month';
  static const String year = 'year';

  static const List<String> all = <String>[unlimited, month, year];

  /// What the duration row prints. [serverLabel] is `duration_text`.
  static String labelFor(String duration, {String serverLabel = ''}) {
    switch (duration.trim().toLowerCase()) {
      case unlimited:
        return 'plan_duration_unlimited'.tr;
      case month:
        return 'plan_duration_month'.tr;
      case year:
        return 'plan_duration_year'.tr;
      default:
        return serverLabel.trim().isNotEmpty
            ? serverLabel.trim()
            : 'plan_duration_unavailable'.tr;
    }
  }
}

class PlanStatus {
  final String status;
  final String stateLabel;
  final bool isExpired;
  final String planExpireDate;
  final int daysRemaining;
  final String expireMessage;

  PlanStatus({
    required this.status,
    required this.stateLabel,
    required this.isExpired,
    required this.planExpireDate,
    required this.daysRemaining,
    required this.expireMessage,
  });

  /// WHAT THE STATUS ROW PRINTS. Never [status] itself; see [PlanLifecycle].
  String get label => PlanLifecycle.labelFor(status, serverLabel: stateLabel);

  factory PlanStatus.fromJson(Map<String, dynamic> json) {
    return PlanStatus(
      status: json['status'] ?? '',
      /// `state_label` — the server's own rendered sentence, which the SaaS lane's plan-quota
      /// change publishes beside the machine value. Absent on the current server, which is why
      /// [PlanLifecycle.labelFor] translates the four live values itself rather than depending on
      /// it.
      stateLabel: json['state_label']?.toString() ?? '',
      isExpired: json['is_expired'] ?? false,
      planExpireDate: json['plan_expire_date'] ?? '',

      /// THE SAME READER THE QUOTAS USE, deliberately, rather than a second copy of it.
      /// `diffInDays` returns an `int` on Carbon 2.73 (this server) and a `double` on Carbon 3,
      /// and `json['days_remaining'] ?? 0` assigned to an `int` field throws on `14.0` — while
      /// PARSING, so the plan screen would fall to its error state on a dependency bump rather
      /// than show a wrong number.
      daysRemaining: PlanLimit._int(json['days_remaining']),
      expireMessage: json['expire_message'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'status': status,
      'state_label': stateLabel,
      'is_expired': isExpired,
      'plan_expire_date': planExpireDate,
      'days_remaining': daysRemaining,
      'expire_message': expireMessage,
    };
  }
}

class UserSubscription {
  final bool isCurrentPlan;
  final String planExpireDate;
  final String? trialExpireDate;
  final bool isTrialPlan;
  final bool hasRequestedPlan;

  /// WHETHER THE SUBSCRIPTION SECTION HAS ANYTHING TO SAY — and the gate is a FACT THE SERVER
  /// STATES, never a derivation.
  ///
  /// `is_trial_plan` is `users.trial_plan == plans.id` and `has_requested_plan` is
  /// `users.requested_plan == plans.id`, both computed by
  /// `Api\DashboardController::indexAllPlan()`. Gating on [trialExpireDate] instead would be
  /// wrong: the server sends that column whether or not the trial is the active plan. This is the
  /// same rule `ShopperShipmentView.visible` follows — branch on what the payload asserts, not on
  /// a number the client re-derives.
  bool get visible => isTrialPlan || hasRequestedPlan;

  /// True when the server recorded an end date for the trial. `users.trial_expire_date` is
  /// nullable, and a merchant put on a trial with no end date recorded is a real state.
  bool get trialEndDateKnown => trialEndDate.isNotEmpty;

  /// The trial's end date exactly as the server rendered it.
  ///
  /// **NOTHING MAY BE DERIVED FROM THIS STRING.** `User::dateFormat()` formats it through the
  /// site's `site_date_format` setting, so `01/15/2027`, `15-01-2027` and `Jan 15, 2027` are all
  /// possible from one column and the app cannot parse it. In particular the app cannot tell
  /// whether the trial has already elapsed — `users.trial_plan` is not cleared when it does — so
  /// no countdown, no colour and no "expired" verdict is computed here.
  String get trialEndDate => (trialExpireDate ?? '').trim();

  /// What the trial row prints: the date, or a sentence saying none was recorded. An empty value
  /// beside a label reads as a rendering failure rather than as an absent date.
  String get trialEndDateLabel =>
      trialEndDateKnown ? trialEndDate : 'trial_expire_date_missing'.tr;

  UserSubscription({
    required this.isCurrentPlan,
    required this.planExpireDate,
    this.trialExpireDate,
    required this.isTrialPlan,
    required this.hasRequestedPlan,
  });

  factory UserSubscription.fromJson(Map<String, dynamic> json) {
    return UserSubscription(
      isCurrentPlan: json['is_current_plan'] ?? false,
      planExpireDate: json['plan_expire_date'] ?? '',
      trialExpireDate: json['trial_expire_date'],
      isTrialPlan: json['is_trial_plan'] ?? false,
      hasRequestedPlan: json['has_requested_plan'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'is_current_plan': isCurrentPlan,
      'plan_expire_date': planExpireDate,
      'trial_expire_date': trialExpireDate,
      'is_trial_plan': isTrialPlan,
      'has_requested_plan': hasRequestedPlan,
    };
  }
}

class CurrentUserPlan {
  final String planId;
  final int trialPlan;
  final String requestedPlan;

  CurrentUserPlan({
    required this.planId,
    required this.trialPlan,
    required this.requestedPlan,
  });

  factory CurrentUserPlan.fromJson(Map<String, dynamic> json) {
    return CurrentUserPlan(
      planId: json['plan_id']?.toString() ?? '',
      trialPlan: json['trial_plan'] ?? 0,
      requestedPlan: json['requested_plan']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'plan_id': planId,
      'trial_plan': trialPlan,
      'requested_plan': requestedPlan,
    };
  }
}
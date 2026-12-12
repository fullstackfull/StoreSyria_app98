// `SAAS-001` -- THE SUBSCRIPTION'S OWN FACTS: THE TRIAL, AND A PLAN CHANGE NOBODY HAS APPROVED YET.
// =================================================================================================
//
// The owner-approved plan's `SAAS-001` is *"الباقات والتجارب والفواتير وحدود الاستخدام"* -- plans,
// TRIALS, invoices and usage limits. The plan screen already renders the plan, its three quotas and
// its expiry. The trial was the half with no surface at all.
//
// MEASURED before this file existed, over `lib/` with the model excluded: `trial` occurred in
// `lib/translations/*.dart` only -- a single `plan_state_trialling` string, and no screen that could
// ever print it. `userSubscription`, `isTrialPlan`, `trialExpireDate` and `hasRequestedPlan` each
// occurred ZERO times outside `my_plan_model.dart`. So `Api\DashboardController::indexAllPlan()`
// has been sending `user_subscription` all along, the model has been parsing it all along, and
// NOTHING displayed it: a merchant on a trial could not see when the trial ends, and a merchant
// whose plan-change request was sitting unapproved saw a screen that looked like a settled
// subscription.
//
// ── TWO RULES THIS FILE PINS, BOTH OF THEM LIMITS RATHER THAN FEATURES ──────────────────────────
//
// 1. **`trial_expire_date` IS A DISPLAY STRING AND NOTHING MAY BE DERIVED FROM IT.**
//    `User::dateFormat()` renders it through the site's `site_date_format` setting, so its format
//    is a deployment's choice: `01/15/2027`, `15-01-2027` and `Jan 15, 2027` are all possible from
//    the same column. The app therefore CANNOT tell whether a trial has already elapsed, and
//    `users.trial_plan` is not cleared when it does. So the row names the date and says nothing
//    about how long is left -- the same rule as the stock-holds tile that was not built: show
//    nothing rather than a number that cannot be sourced.
//
// 2. **THE SECTION IS GATED ON WHETHER THE SERVER STATES A FACT, NEVER ON A DERIVATION.**
//    `visible` is `isTrialPlan || hasRequestedPlan` -- two booleans the server computes. It is not
//    `trialExpireDate != null`, because the server sends that column whether or not the trial is
//    the active one, and it is not read off `current_user_plan.trial_plan`, which is a plan id a
//    client would have to compare itself.
//
// `days_remaining` is pinned here too, for a reason that is not cosmetic: Carbon 2.73 (measured in
// `composer.lock`) returns an INT from `diffInDays`, and Carbon 3 returns a FLOAT. A float on that
// key would make `json['days_remaining'] ?? 0` a `double`, which is not an `int`, and the TypeError
// would be thrown while PARSING -- so the whole plan screen would fall to its error state on a
// server-side dependency bump. The reader tolerates both shapes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/my_plan_model.dart';
import 'package:store_go_app/translations/translation_service.dart';

import '../support/nested_fixtures.dart';

const Locale _en = Locale('en', 'US');
const Locale _ar = Locale('ar', 'SA');

CurrentPlanResponse _parse(Map<String, dynamic> payload) =>
    CurrentPlanResponse.fromJson(payload);

Plan _plan(Map<String, dynamic> payload) => _parse(payload).data.currentPlan;

void main() {
  setUp(() {
    Get.locale = _en;
    Get.addTranslations(TranslationService().keys);
  });

  tearDown(() {
    Get.locale = _en;
  });

  group('the fixture now carries the shape the server sends', () {
    /// PREMISE. Before the fixture was re-measured these keys sat inside `plan_status`, so
    /// `UserSubscription` was parsed from a map holding none of them and every field below read
    /// its default. A subscription section built on that reading would have been built on a
    /// payload `indexAllPlan` never sends, and nothing in this suite would have said so.
    test('user_subscription is where UserSubscription reads it', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(trial: true, requestedPlan: true)).userSubscription;

      expect(subscription.isCurrentPlan, isTrue);
      expect(subscription.isTrialPlan, isTrue, reason: 'is_trial_plan did not reach the model');
      expect(subscription.hasRequestedPlan, isTrue,
          reason: 'has_requested_plan did not reach the model');
      expect(subscription.trialExpireDate, '2027-01-15');
    });

    test('plan_status carries the status key the status row reads', () {
      expect(_plan(currentPlanResponse()).planStatus.status, 'active');
      expect(_plan(expiredPlanResponse()).planStatus.status, 'expired');
    });

    test('current_user_plan carries trial_plan and requested_plan, not an expiry', () {
      final CurrentUserPlan plan =
          _parse(currentPlanResponse(trial: true, requestedPlan: true)).data.currentUserPlan;

      expect(plan.trialPlan, 2);
      expect(plan.requestedPlan, '3');
    });

    test('store_id reaches the model', () {
      expect(_parse(currentPlanResponse()).data.storeId, 7);
    });
  });

  group('whether the section has anything to say', () {
    test('a settled paid plan says nothing, so the section is absent', () {
      final UserSubscription subscription = _plan(currentPlanResponse()).userSubscription;

      // PREMISE: the subscription parsed, and the expiry IS known -- so an absent section is a
      // decision about this payload rather than a payload that failed to arrive.
      expect(subscription.isCurrentPlan, isTrue);
      expect(subscription.planExpireDate, '2027-03-01');

      expect(subscription.visible, isFalse);
    });

    test('a trial says so', () {
      expect(_plan(currentPlanResponse(trial: true)).userSubscription.visible, isTrue);
    });

    test('a plan change awaiting approval says so even on a settled plan', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(requestedPlan: true)).userSubscription;

      expect(subscription.isTrialPlan, isFalse, reason: 'the trial is not what makes this visible');
      expect(subscription.visible, isTrue);
    });

    /// The server sends `trial_expire_date` from `users.trial_expire_date` whether or not the
    /// trial is the active plan, so the date alone is not the question.
    test('a trial date on a plan that is not the trial does not open the section', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(trialExpiry: '2027-01-15')).userSubscription;

      expect(subscription.trialExpireDate, isNull,
          reason: 'the fixture only sends the date for an active trial, as the server does');
      expect(subscription.visible, isFalse);
    });
  });

  group('the trial end date', () {
    test('a date the server sent is printed verbatim', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(trial: true, trialExpiry: '15-01-2027')).userSubscription;

      expect(subscription.trialEndDateKnown, isTrue);
      expect(subscription.trialEndDateLabel, '15-01-2027');
    });

    /// `users.trial_expire_date` is nullable, and a merchant placed on a trial with no end date
    /// recorded is a real state. An empty value in a labelled row reads as a rendering failure.
    test('a trial with no date recorded says so rather than rendering an empty row', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(trial: true, trialExpiry: null)).userSubscription;

      expect(subscription.trialExpireDate, isNull);
      expect(subscription.trialEndDateKnown, isFalse);
      expect(subscription.trialEndDateLabel, 'trial_expire_date_missing'.tr);
      expect(subscription.trialEndDateLabel, isNot('trial_expire_date_missing'),
          reason: 'the key resolved to itself, so the string is not in the translation maps');
    });

    test('whitespace is not a date', () {
      final UserSubscription subscription =
          _plan(currentPlanResponse(trial: true, trialExpiry: '   ')).userSubscription;

      expect(subscription.trialEndDateKnown, isFalse);
    });

    /// The sentence is resolved in the PHONE's language, like every other label this app prints
    /// from a stable key -- see `PlanLifecycle`'s own docblock for why that decision stands.
    test('the missing-date sentence is Arabic under an Arabic locale', () {
      Get.locale = _ar;

      final UserSubscription subscription =
          _plan(currentPlanResponse(trial: true, trialExpiry: null)).userSubscription;
      final String arabic = subscription.trialEndDateLabel;

      Get.locale = _en;
      expect(arabic, isNot(subscription.trialEndDateLabel));
    });
  });

  group('days_remaining tolerates both Carbon shapes', () {
    test('an int is read as itself', () {
      expect(_plan(currentPlanResponse(daysRemaining: 112)).planStatus.daysRemaining, 112);
    });

    /// Carbon 3's `diffInDays` returns a float. `json['days_remaining'] ?? 0` assigned to an
    /// `int` field throws on `14.0`, and the throw happens during PARSING -- the plan screen
    /// would show its error state, not a wrong number.
    test('a float does not throw, and is not rounded away', () {
      final Map<String, dynamic> payload = currentPlanResponse();
      final Map<String, dynamic> planStatus =
          ((payload['data'] as Map<String, dynamic>)['current_plan']
              as Map<String, dynamic>)['plan_status'] as Map<String, dynamic>;
      planStatus['days_remaining'] = 14.0;

      expect(_plan(payload).planStatus.daysRemaining, 14);
    });

    test('a numeric string is read too', () {
      final Map<String, dynamic> payload = currentPlanResponse();
      final Map<String, dynamic> planStatus =
          ((payload['data'] as Map<String, dynamic>)['current_plan']
              as Map<String, dynamic>)['plan_status'] as Map<String, dynamic>;
      planStatus['days_remaining'] = '9';

      expect(_plan(payload).planStatus.daysRemaining, 9);
    });

    /// `$daysRemaining` starts as `null` in the handler and stays null when `plan_expire_date` is
    /// empty, so this is the shape an unlimited plan really sends. Built here rather than through
    /// the fixture because the fixture's map literal infers a non-nullable value type, and the
    /// throw would then come from the TEST rather than from the model.
    test('null is zero, which is what a plan with no expiry sends', () {
      final PlanStatus status = PlanStatus.fromJson(<String, dynamic>{
        'status': 'unlimited',
        'is_expired': false,
        'plan_expire_date': null,
        'days_remaining': null,
        'expire_message': 'Unlimited plan',
      });

      expect(status.daysRemaining, 0);
      expect(status.planExpireDate, '');
    });
  });
  /// `D-30`, SECOND SURFACE — THE DURATION ROW.
  ///
  /// `duration_text` is rendered server-side by a bare `__('Per Year')`, and the admin API never
  /// runs `SetLocate`, so it is resolved against `config('app.locale')` and is ENGLISH FOR EVERY
  /// MERCHANT — weaker even than `state_label`, which at least follows `users.language`. Found on
  /// a rendered Arabic capture of this screen, which read `Yearly` inside an Arabic card.
  group('the plan duration is said in the phone\'s language', () {
    test('the server\'s own keys resolve', () {
      expect(PlanDuration.labelFor('Year'), 'Per Year');
      expect(PlanDuration.labelFor('Month'), 'Per Month');
      expect(PlanDuration.labelFor('Unlimited'), 'Unlimited');
    });

    /// `plans.duration` is a free text column and nothing enforces the capitalisation the seeder
    /// happens to use, so a row written by hand or by an older migration must still resolve.
    test('matching is case-insensitive and tolerates whitespace', () {
      expect(PlanDuration.labelFor('year'), 'Per Year');
      expect(PlanDuration.labelFor('  MONTH '), 'Per Month');
    });

    test('Arabic is a different string, which is the whole point', () {
      Get.locale = _ar;
      final String arabic = PlanDuration.labelFor('Year');
      Get.locale = _en;

      expect(arabic, isNot('Per Year'));
      expect(arabic, isNot('plan_duration_year'),
          reason: 'the key resolved to itself, so the Arabic string is missing from ar.dart');
    });

    /// A duration this app has never heard of must still say something true, and the server's
    /// rendered text is the only candidate — the same fallback `PlanLifecycle` uses.
    test('an unknown duration falls back to the server text', () {
      expect(PlanDuration.labelFor('fortnight', serverLabel: 'Every two weeks'),
          'Every two weeks');
    });

    test('an unknown duration with no server text does not print the machine value', () {
      final String label = PlanDuration.labelFor('fortnight');

      expect(label, isNot(contains('fortnight')));
      expect(label, 'Duration unavailable');
    });

    test('the plan exposes the label rather than the server text', () {
      final Plan plan = _plan(currentPlanResponse());

      expect(plan.duration, 'Year', reason: 'the fixture no longer invents a lower-case duration');
      expect(plan.durationText, 'Per Year');
      expect(plan.durationLabel, 'Per Year');

      Get.locale = _ar;
      expect(plan.durationLabel, isNot(plan.durationText));
      Get.locale = _en;
    });
  });
}

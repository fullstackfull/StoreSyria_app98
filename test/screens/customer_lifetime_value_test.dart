import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/customers/customer_controller.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';
import 'package:store_go_app/core/model/customer_ledger.dart';
import 'package:store_go_app/view/screen/customers/customers_details.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// P05-08 — LIFETIME VALUE on the customer surfaces, and the mislabel it corrects.
/// =================================================================================================
///
/// THE DEFECT THIS CLOSES was not a missing feature, it was a WRONG NAME on a shipped one. The
/// customer detail header printed `customer.totalSpend` under `'total_payments'.tr` -- "Total
/// Payments" / "إجمالي المدفوعات" -- so a merchant read ORDER VALUE as money received. The money
/// actually collected is `ledger.payments_collected`, which the server has been sending in every
/// `customerlist` and `customer/orders` row and this client dropped on the floor.
///
/// Nothing moved on the server: `total_spend`, its saved segments and the API key are unchanged,
/// and it is still on screen -- under its own name, with the server's own hint.
///
/// THE THREE CORRECTNESS RULES, each asserted here and each a defect if got wrong:
///
///   1. **`null` is not zero.** `available: false` means a figure was WITHHELD -- no ledger row,
///      or money in several currencies which the server lists and never adds together -- and it
///      is false if EITHER figure is unreadable. The slot this replaced ended in `?? '0'`, which
///      states "this customer paid nothing" in the most confident form the screen has. The
///      withheld tests below assert the NOTE is on screen and that no `0.00` is.
///   2. **`orders: 0` beside a non-zero figure is legitimate**, explained by
///      `attribution: "billing_email"` -- guest orders billed to the customer's email. It is
///      surfaced, not hidden: a merchant who cannot see why two numbers disagree assumes one is
///      broken. Asserted in both directions, so the chip cannot simply always be drawn.
///   3. **It is not a prediction.** §15.3 defines lifetime value as payments COLLECTED over an
///      unbounded window. Nothing here computes, extrapolates or rounds anything: every figure
///      and every sentence on screen is a string the server sent.
///
/// THE NOTES ARE NOT TRANSLATED CLIENT-SIDE and that is why the fixtures below use sentences
/// rather than keys: they are composed per customer, naming other currencies and amounts, so
/// there is no fixed string to put in `ar.dart`. `ar`/`en` carry only the four LABELS.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> ledger({
    required bool available,
    String? collected,
    String? retained,
    String attribution = 'customer_id',
    String collectedNote = 'Money received from this customer.',
    String orderValueNote = 'The value of orders placed, before refunds.',
  }) =>
      <String, Object?>{
        'available': available,
        'payments_collected': collected,
        'net_retained': retained,
        'period': 'all time',
        'attribution': attribution,
        'payments_collected_note': collectedNote,
        'net_retained_note': 'What the store kept after refunds.',
        'order_value_note': orderValueNote,
      };

  Map<String, Object?> response({
    required Map<String, Object?> ledgerPayload,
    int orders = 3,
    String totalSpend = '420.00 USD',
  }) =>
      <String, Object?>{
        'status': 1,
        'data': <String, Object?>{
          'customer': <String, Object?>{
            'id': 4,
            'name': 'ليلى حداد',
            'email': 'layla@example.com',
            'mobile': '0991234567',
            'orders': orders,
            'total_spend': totalSpend,
            'aov': '140.00 USD',
            'ledger': ledgerPayload,
          },
          'orders': <Object?>[],
          'pagination': <String, Object?>{'current_page': 1, 'last_page': 1},
        },
      };

  Future<CustomerController> mount(
    WidgetTester tester, {
    required Map<String, Object?> body,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    final api = ApiStub()..on('customer/orders', body);
    late final CustomerController customers;

    await pumpScreen(
      tester,
      const CustomerDetailsScreen(customerId: '4'),
      api: api,
      combination: combination,
      register: () {
        customers = Get.put(CustomerController());
        Get.put(OrderController());
      },
    );

    await pumpUntil(
      tester,
      () => customers.customerProfile.value != null,
      reason: 'the customer never loaded, so nothing below is about the ledger. '
          'Recorded calls: ${api.calls}',
    );
    await pumpFrames(tester, frames: 10);
    await drainToasts(tester);

    return customers;
  }

  group('the model keeps the eight keys and refuses to invent a figure', () {
    test('a resolved ledger carries every key', () {
      final l = CustomerLedger.parse(ledger(available: true, collected: '300.00 USD', retained: '250.00 USD'));

      expect(l.available, isTrue);
      expect(l.paymentsCollected, '300.00 USD');
      expect(l.netRetained, '250.00 USD');
      expect(l.period, 'all time');
      expect(l.hasPaymentsCollected, isTrue);
      expect(l.orderValueNote, isNotNull);
    });

    test('a withheld ledger answers null, never zero', () {
      final l = CustomerLedger.parse(ledger(available: false));

      expect(l.available, isFalse);
      expect(l.paymentsCollected, isNull);
      expect(l.netRetained, isNull);
      expect(l.hasPaymentsCollected, isFalse);
      expect(l.hasNetRetained, isFalse);
      // The notes survive the refusal branch -- they are what the screen shows instead.
      expect(l.paymentsCollectedNote, isNotNull);
      expect(l.orderValueNote, isNotNull);
    });

    /// `available` IS READ STRICTLY. A server that one day sent `"true"` or `1` would be treated
    /// as withheld, which is the safe direction: the alternative is printing money on the
    /// strength of a type coercion.
    test('only boolean true means available', () {
      for (final raw in <Object?>['true', 1, 'yes', null]) {
        final l = CustomerLedger.parse(<String, Object?>{
          'available': raw,
          'payments_collected': '300.00 USD',
        });

        expect(l.available, isFalse, reason: 'available was read as true for ${raw.runtimeType} $raw');
        expect(l.hasPaymentsCollected, isFalse);
      }
    });

    test('a row with no ledger object at all is withheld with no notes', () {
      const l = CustomerLedger.absent;

      expect(l.available, isFalse);
      expect(l.paymentsCollectedNote, isNull,
          reason: 'an absent ledger must not invent a sentence the server did not send');
      expect(CustomerLedger.parse(null).available, isFalse);
      expect(CustomerLedger.parse('nonsense').available, isFalse);
    });

    test('billing_email is the only attribution that explains zero orders', () {
      expect(CustomerLedger.parse(ledger(available: true, attribution: 'billing_email')).explainsZeroOrders, isTrue);
      for (final a in <String>['customer_id', 'unresolvable', 'none']) {
        expect(CustomerLedger.parse(ledger(available: true, attribution: a)).explainsZeroOrders, isFalse);
      }
    });
  });

  group('the screen names the right figure', () {
    for (final combination in kFourCombinations) {
      testWidgets('lifetime value is the collected figure in ${combination.name}', (tester) async {
        final customers = await mount(
          tester,
          combination: combination,
          body: response(
            ledgerPayload: ledger(available: true, collected: '300.00 USD', retained: '250.00 USD'),
          ),
        );

        // PREMISE, so a red run says which half broke.
        expect(customers.customerProfile.value?.ledger.paymentsCollected, '300.00 USD',
            reason: 'the model dropped the ledger, so nothing below is about rendering');

        final arabic = combination.direction == TextDirection.rtl;

        expect(find.text(arabic ? 'القيمة الدائمة' : 'Lifetime value'), findsOneWidget);
        expect(find.text('300.00 USD'), findsOneWidget,
            reason: 'the collected figure is not the headline');
        expect(find.text('Money received from this customer.'), findsOneWidget,
            reason: 'the server sentence that qualifies the figure is missing');
        expect(find.text('all time'), findsOneWidget,
            reason: 'the window the figure covers is not stated');

        /// ORDER VALUE KEEPS ITS MEANING AND LOSES THE WRONG NAME. The payments wording must be
        /// gone from this screen entirely -- leaving it beside the real payments figure would be
        /// worse than before, because two things would claim the same name.
        expect(find.text(arabic ? 'قيمة الطلبات' : 'Order Value'), findsOneWidget);
        expect(find.text('420.00 USD'), findsOneWidget,
            reason: 'total_spend is no longer on screen; its meaning was supposed to be kept');
        expect(find.text('The value of orders placed, before refunds.'), findsOneWidget);
        expect(find.text(arabic ? 'إجمالي المدفوعات' : 'Total Payments'), findsNothing,
            reason: 'the old payments label is still on screen, now beside a real payments '
                'figure, so two different numbers claim the same name');

        expect(tester.takeException(), isNull);

        final context = tester.element(find.byType(CustomerDetailsScreen));
        expect(Directionality.of(context), combination.direction);
        expect(Theme.of(context).brightness,
            combination.dark ? Brightness.dark : Brightness.light);
      });
    }

    /// RULE 1, and the one that would be a reportable defect: a withheld figure must never be
    /// rendered as money. Driven in both directions and in both languages.
    for (final combination in kFourCombinations) {
      testWidgets('a withheld figure shows the reason, not a number, in ${combination.name}',
          (tester) async {
        await mount(
          tester,
          combination: combination,
          body: response(
            ledgerPayload: ledger(
              available: false,
              collectedNote: 'This customer paid in 2 currencies: 100.00 USD and 50.00 EUR. '
                  'They are not added together.',
            ),
          ),
        );

        expect(
          find.textContaining('not added together'),
          findsOneWidget,
          reason: 'the reason the figure is withheld is not on screen, so the merchant sees an '
              'absence with no explanation',
        );
        expect(
          find.text(combination.direction == TextDirection.rtl ? 'غير معروض' : 'Not shown'),
          findsOneWidget,
          reason: 'a withheld figure must say so in words',
        );

        /// THE FABRICATION, ASSERTED AS AN ABSENCE. Every spelling of nothing-as-money that the
        /// replaced `?? '0'` could have produced.
        for (final zero in <String>['0', '0.00', '0.00 USD', '0 USD']) {
          expect(find.text(zero), findsNothing,
              reason: 'a withheld lifetime value was rendered as "$zero", which states that this '
                  'customer paid nothing. Nobody measured that.');
        }

        expect(tester.takeException(), isNull);
      });
    }

    /// RULE 2, in both directions, so the chip cannot simply always be drawn.
    testWidgets('zero orders beside real money is explained, not hidden', (tester) async {
      await mount(
        tester,
        body: response(
          orders: 0,
          ledgerPayload: ledger(
            available: true,
            collected: '300.00 USD',
            retained: '300.00 USD',
            attribution: 'billing_email',
          ),
        ),
      );

      expect(find.text('300.00 USD'), findsOneWidget);
      expect(find.text('Matched by billing email'), findsOneWidget,
          reason: 'a customer with 0 orders and 300.00 USD collected is on screen with nothing '
              'to explain the mismatch, so the merchant will assume one figure is broken');
      expect(tester.takeException(), isNull);
    });

    testWidgets('an ordinary attribution draws no such chip', (tester) async {
      await mount(
        tester,
        body: response(
          ledgerPayload: ledger(available: true, collected: '300.00 USD', retained: '300.00 USD'),
        ),
      );

      expect(find.text('Matched by billing email'), findsNothing,
          reason: 'the attribution chip is drawn unconditionally, so it says nothing');
    });

    /// A row from an older server that carries no `ledger` key at all must still render: the
    /// headline says it is not shown, and ORDER VALUE -- which needs no ledger -- stays.
    testWidgets('a response with no ledger object still renders', (tester) async {
      final body = response(ledgerPayload: const <String, Object?>{});
      (((body['data'] as Map)['customer']) as Map).remove('ledger');

      await mount(tester, body: body);

      expect(find.text('Not shown'), findsOneWidget);
      expect(find.text('Order Value'), findsOneWidget);
      expect(find.text('420.00 USD'), findsOneWidget);
      expect(find.text('0.00'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

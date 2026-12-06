import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/payment_gateway_config.dart';

/// THE PAYMENT GATEWAY CONFIGURATION CONTRACT, ASSERTED IN BOTH DIRECTIONS.
///
/// The three write handlers do not share a field vocabulary -- COD writes `cod_info`, bank transfer
/// writes `bank_transfer`, Stripe writes `stripe_unfo` -- and all three validate `CURRENCY` and
/// `CURRENCY_NAME` as required. A body with one stale key is accepted by the server with a `status:
/// 1` and simply does not write the field, so the merchant sees "saved" and nothing changed. Hence
/// the exact-key-set assertions rather than "contains".
void main() {
  group('the per-gateway field vocabulary', () {
    test('COD writes exactly the fields its handler reads', () {
      final Map<String, String> fields = const PaymentGatewayConfig(
        enabled: true,
        info: 'Pay the courier in cash',
        currency: r'$',
        currencyName: 'USD',
        imagePath: 'uploads/payment/cod.png',
        publishableKey: '',
        secretKey: '',
      ).toFields(kind: PaymentGatewayKind.cod, storeId: '7');

      expect(fields.keys.toSet(), <String>{
        'store_id',
        'CURRENCY',
        'CURRENCY_NAME',
        'is_cod_enabled',
        'cod_info',
      });
      expect(fields['store_id'], '7');
      expect(fields['is_cod_enabled'], 'on');
      expect(fields['cod_info'], 'Pay the courier in cash');
      expect(fields['CURRENCY'], r'$');
      expect(fields['CURRENCY_NAME'], 'USD');
    });

    test('bank transfer writes `bank_transfer`, not `bank_transfer_info`', () {
      final Map<String, String> fields = const PaymentGatewayConfig(
        enabled: true,
        info: 'IBAN SY00 0000',
        currency: r'$',
        currencyName: 'USD',
        imagePath: '',
        publishableKey: '',
        secretKey: '',
      ).toFields(kind: PaymentGatewayKind.bankTransfer, storeId: '7');

      expect(fields.keys.toSet(), <String>{
        'store_id',
        'CURRENCY',
        'CURRENCY_NAME',
        'is_bank_transfer_enabled',
        'bank_transfer',
      });
      expect(fields['bank_transfer'], 'IBAN SY00 0000');
    });

    test('Stripe writes `stripe_unfo` and the two key fields', () {
      final Map<String, String> fields = const PaymentGatewayConfig(
        enabled: true,
        info: 'Paid securely by card',
        currency: r'$',
        currencyName: 'USD',
        imagePath: '',
        publishableKey: 'pk_live_1',
        secretKey: 'sk_live_1',
      ).toFields(kind: PaymentGatewayKind.stripe, storeId: '7');

      expect(fields.keys.toSet(), <String>{
        'store_id',
        'CURRENCY',
        'CURRENCY_NAME',
        'is_stripe_enabled',
        'stripe_unfo',
        'publishable_key',
        'stripe_secret',
      });
      expect(fields['publishable_key'], 'pk_live_1');
      expect(fields['stripe_secret'], 'sk_live_1');
    });

    test('the non-Stripe gateways never carry key fields', () {
      for (final PaymentGatewayKind kind in <PaymentGatewayKind>[
        PaymentGatewayKind.cod,
        PaymentGatewayKind.bankTransfer,
      ]) {
        final Map<String, String> fields = const PaymentGatewayConfig(
          enabled: true,
          info: 'x',
          currency: r'$',
          currencyName: 'USD',
          imagePath: '',
          publishableKey: 'pk_live_1',
          secretKey: 'sk_live_1',
        ).toFields(kind: kind, storeId: '1');

        expect(fields.containsKey('publishable_key'), isFalse);
        expect(fields.containsKey('stripe_secret'), isFalse);
      }
    });
  });

  group('the enabled flag is the string the server compares', () {
    test("on and off, literally -- not true/false and not 1/0", () {
      const PaymentGatewayConfig config = PaymentGatewayConfig(
        enabled: true,
        info: 'x',
        currency: r'$',
        currencyName: 'USD',
        imagePath: '',
        publishableKey: '',
        secretKey: '',
      );

      expect(
        config.toFields(kind: PaymentGatewayKind.cod, storeId: '1')[
            'is_cod_enabled'],
        'on',
      );
      expect(
        config
            .copyWith(enabled: false)
            .toFields(kind: PaymentGatewayKind.cod, storeId: '1')[
            'is_cod_enabled'],
        'off',
      );
    });

    test('turning a gateway off clears its instructions and its keys', () {
      final Map<String, String> fields = const PaymentGatewayConfig(
        enabled: false,
        info: 'instructions that should not be published',
        currency: r'$',
        currencyName: 'USD',
        imagePath: '',
        publishableKey: 'pk_live_1',
        secretKey: 'sk_live_1',
      ).toFields(kind: PaymentGatewayKind.stripe, storeId: '1');

      expect(fields['is_stripe_enabled'], 'off');
      expect(fields['stripe_unfo'], '');
      expect(fields['publishable_key'], '');
      expect(fields['stripe_secret'], '');
    });
  });

  group('reading a gateway payload', () {
    test('each kind reads its OWN fields and not a sibling\'s', () {
      // One payload carrying all three vocabularies at once, which is what a widened handler
      // would send. A first-non-empty scan would read the wrong instructions into two of the
      // three.
      final Map<String, dynamic> payload = <String, dynamic>{
        'CURRENCY': r'$',
        'CURRENCY_NAME': 'USD',
        'is_cod_enabled': 'on',
        'cod_info': 'cash please',
        'cod_image': 'uploads/cod.png',
        'is_bank_transfer_enabled': 'off',
        'bank_transfer': 'IBAN',
        'bank_transfer_image': 'uploads/bank.png',
        'is_stripe_enabled': 'on',
        'stripe_unfo': 'by card',
        'stripe_image': 'uploads/stripe.png',
        'publishable_key': 'pk_live_1',
        'stripe_secret': 'sk_live_1',
      };

      final PaymentGatewayConfig cod = PaymentGatewayConfig.fromJson(
        payload,
        kind: PaymentGatewayKind.cod,
      );
      expect(cod.enabled, isTrue);
      expect(cod.info, 'cash please');
      expect(cod.imagePath, 'uploads/cod.png');
      expect(cod.publishableKey, '');
      expect(cod.secretKey, '');

      final PaymentGatewayConfig bank = PaymentGatewayConfig.fromJson(
        payload,
        kind: PaymentGatewayKind.bankTransfer,
      );
      expect(bank.enabled, isFalse);
      expect(bank.info, 'IBAN');
      expect(bank.imagePath, 'uploads/bank.png');

      final PaymentGatewayConfig stripe = PaymentGatewayConfig.fromJson(
        payload,
        kind: PaymentGatewayKind.stripe,
      );
      expect(stripe.info, 'by card');
      expect(stripe.imagePath, 'uploads/stripe.png');
      expect(stripe.publishableKey, 'pk_live_1');
      expect(stripe.secretKey, 'sk_live_1');
      expect(stripe.hasStoredSecret, isTrue);
      expect(stripe.hasStripeCredentials, isTrue);
    });

    test('an empty payload is "not configured", not a crash', () {
      final PaymentGatewayConfig config = PaymentGatewayConfig.fromJson(
        <String, dynamic>{},
        kind: PaymentGatewayKind.cod,
      );

      expect(config.enabled, isFalse);
      expect(config.info, '');
      expect(config.currency, '');
      expect(config.currencyName, '');
      expect(config.hasStoredSecret, isFalse);
    });

    test('`1` counts as on, anything else does not', () {
      expect(PaymentGatewayConfig.isOn('on'), isTrue);
      expect(PaymentGatewayConfig.isOn('ON'), isTrue);
      expect(PaymentGatewayConfig.isOn('1'), isTrue);
      expect(PaymentGatewayConfig.isOn(true), isTrue);
      expect(PaymentGatewayConfig.isOn('off'), isFalse);
      expect(PaymentGatewayConfig.isOn('true'), isFalse);
      expect(PaymentGatewayConfig.isOn(''), isFalse);
      expect(PaymentGatewayConfig.isOn(null), isFalse);
    });
  });

  group('the currency pair', () {
    test('a stored pair is never overwritten by the store default', () {
      final PaymentGatewayConfig stored = const PaymentGatewayConfig(
        enabled: true,
        info: '',
        currency: '£',
        currencyName: 'GBP',
        imagePath: '',
        publishableKey: '',
        secretKey: '',
      ).withCurrencyFallback(currency: r'$', currencyName: 'USD');

      expect(stored.currency, '£');
      expect(stored.currencyName, 'GBP');
    });

    test('a missing pair takes the store default', () {
      final PaymentGatewayConfig filled = PaymentGatewayConfig.empty
          .withCurrencyFallback(currency: r'$', currencyName: 'USD');

      expect(filled.currency, r'$');
      expect(filled.currencyName, 'USD');
    });

    test('a half-stored pair fills only the missing half', () {
      final PaymentGatewayConfig filled = const PaymentGatewayConfig(
        enabled: false,
        info: '',
        currency: '',
        currencyName: 'SYP',
        imagePath: '',
        publishableKey: '',
        secretKey: '',
      ).withCurrencyFallback(currency: r'$', currencyName: 'USD');

      expect(filled.currency, r'$');
      expect(filled.currencyName, 'SYP');
    });

    test('the store default is read off getCurrentLanguageAndCurrency', () {
      final StoreDefaultCurrency currency = StoreDefaultCurrency.fromResponse(
        <String, dynamic>{
          'status': 1,
          'data': <String, dynamic>{
            'current_currency': <String, dynamic>{
              'code': 'SYP',
              'symbol': 'ل.س',
              'name': 'Syrian Pound',
            },
          },
        },
      );

      expect(currency.code, 'SYP');
      expect(currency.symbol, 'ل.س');
      expect(currency.isUsable, isTrue);
    });

    test('a response with no currency block is unusable rather than blank-usable', () {
      expect(
        StoreDefaultCurrency.fromResponse(<String, dynamic>{'status': 0}).isUsable,
        isFalse,
      );
      expect(StoreDefaultCurrency.fromResponse(null).isUsable, isFalse);
      expect(StoreDefaultCurrency.unknown.isUsable, isFalse);
    });
  });

  group('the gateway roster', () {
    test('three gateways, in the order a merchant meets them', () {
      expect(
        PaymentGatewayKind.all.map((PaymentGatewayKind k) => k.key).toList(),
        <String>['cod', 'bank_transfer', 'stripe'],
      );
    });

    test('the keys match the ids getActivePaymentMethods reports', () {
      // `is_{id}_enabled` is the settings row the server looks up, so the key here IS the server's
      // gateway id -- which is how the list screen can show an on/off pill without a request per
      // gateway.
      for (final PaymentGatewayKind kind in PaymentGatewayKind.all) {
        expect(kind.enabledField, 'is_${kind.key}_enabled');
      }
    });

    test('forKey is case and whitespace tolerant, and refuses the unknown', () {
      expect(PaymentGatewayKind.forKey('cod'), PaymentGatewayKind.cod);
      expect(PaymentGatewayKind.forKey(' STRIPE '), PaymentGatewayKind.stripe);
      expect(
        PaymentGatewayKind.forKey('bank_transfer'),
        PaymentGatewayKind.bankTransfer,
      );
      expect(PaymentGatewayKind.forKey('paystack'), isNull);
      expect(PaymentGatewayKind.forKey(null), isNull);
    });

    test('only Stripe declares credential fields', () {
      expect(PaymentGatewayKind.cod.carriesStripeKeys, isFalse);
      expect(PaymentGatewayKind.bankTransfer.carriesStripeKeys, isFalse);
      expect(PaymentGatewayKind.stripe.carriesStripeKeys, isTrue);
    });

    test('each gateway names the read and write paths of its own handler pair', () {
      expect(PaymentGatewayKind.cod.readUrl, '/get-cod-payment');
      expect(PaymentGatewayKind.cod.writeUrl, '/cod-payment');
      expect(PaymentGatewayKind.bankTransfer.readUrl, '/get-bank-payment');
      expect(PaymentGatewayKind.bankTransfer.writeUrl, '/bank-payment');
      expect(PaymentGatewayKind.stripe.readUrl, '/get-stripe-payment');
      expect(PaymentGatewayKind.stripe.writeUrl, '/stripe-payment');
    });
  });

  group('the Stripe credential rule', () {
    test('a stored secret counts as supplied', () {
      const PaymentGatewayConfig config = PaymentGatewayConfig(
        enabled: true,
        info: '',
        currency: r'$',
        currencyName: 'USD',
        imagePath: '',
        publishableKey: 'pk_live_1',
        secretKey: 'sk_live_1',
      );

      expect(config.hasStripeCredentials, isTrue);
    });

    test('a publishable key alone is not a usable pair', () {
      expect(
        const PaymentGatewayConfig(
          enabled: true,
          info: '',
          currency: r'$',
          currencyName: 'USD',
          imagePath: '',
          publishableKey: 'pk_live_1',
          secretKey: '   ',
        ).hasStripeCredentials,
        isFalse,
      );
    });
  });
}

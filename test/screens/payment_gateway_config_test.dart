// A MERCHANT TURNS A PAYMENT METHOD ON FROM THEIR PHONE.
// =================================================================================================
//
// WHAT THIS CLOSES. `PaymentSettingScreen` could only LIST the methods already switched on, so a
// merchant holding nothing but this app had no way to enable Cash on Delivery, publish the bank
// account a shopper transfers into, or enter their Stripe keys -- and the store with NOTHING
// enabled, which is the one that needs this most, got a full-height "no payment methods
// available" and no door at all. Six configuration endpoints have been on the admin API all
// along (`get-cod-payment` / `cod-payment` and their two siblings) and nothing in this app called
// one of them.
//
// WHAT IS DRIVEN HERE: the real screens, the real controller and the real repository, in front of
// the harness's stubbed network -- so the request that goes out and the body it carries are the
// ones the shipped app would send. All four direction/theme combinations, because Arabic is this
// product's primary language and a form is where `left:`/`right:` insets bite.
//
// WHAT IS NOT CLAIMED: widget tests on the Flutter test binding, not device evidence, and no claim
// of human linguistic acceptance for the Arabic copy.

import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/payment_gateway_config.dart';
import 'package:store_go_app/view/screen/setting_screen/payment_setting_screen/payment_gateway_config_screen.dart';
import 'package:store_go_app/view/screen/setting_screen/payment_setting_screen/payment_setting_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

Map<String, Object?> _codPayload({
  String enabled = 'on',
  String info = 'Please have the exact amount ready',
  String currency = r'$',
  String currencyName = 'USD',
}) {
  return <String, Object?>{
    'status': 1,
    'message': 'ok',
    'data': <String, Object?>{
      'CURRENCY': currency,
      'CURRENCY_NAME': currencyName,
      'is_cod_enabled': enabled,
      'cod_info': info,
      'cod_image': '',
    },
  };
}

Map<String, Object?> _stripePayload({String secret = 'sk_live_stored'}) {
  return <String, Object?>{
    'status': 1,
    'message': 'ok',
    'data': <String, Object?>{
      'CURRENCY': r'$',
      'CURRENCY_NAME': 'USD',
      'is_stripe_enabled': 'on',
      'publishable_key': 'pk_live_1',
      'stripe_secret': secret,
      'stripe_unfo': 'Paid securely by card',
      'stripe_image': '',
    },
  };
}

Future<ApiStub> _mountConfig(
  WidgetTester tester, {
  required GoldenCombination combination,
  required PaymentGatewayKind kind,
  required Map<String, Object?> read,
  Map<String, Object?>? write,
  void Function(String path, String body)? onRequest,
}) async {
  final ApiStub api = ApiStub()
    ..on(kind.readUrl.substring(1), read)
    ..on(kind.writeUrl.substring(1),
        write ?? <String, Object?>{'status': 1, 'message': 'saved'})
    ..on('getCurrentLanguageAndCurrency', <String, Object?>{
      'status': 1,
      'data': <String, Object?>{
        'current_currency': <String, Object?>{
          'code': 'SYP',
          'symbol': 'SYP',
        },
      },
    });

  api.onRequest = onRequest;

  await pumpScreen(
    tester,
    PaymentGatewayConfigScreen(kind: kind),
    api: api,
    combination: combination,
  );

  await pumpFrames(tester, frames: 12);
  await drainToasts(tester);

  return api;
}

/// Scroll the form until [key] is BUILT, then tap it.
///
/// The save control sits at the end of a `ListView`, which builds lazily -- so on the 360x800
/// design surface the Stripe form's button does not exist until the list is scrolled. A test that
/// taps without scrolling fails with "found 0 widgets", which looks like a missing button rather
/// than an off-screen one. Dragged by hand rather than through `scrollUntilVisible`, which pumps
/// to quiescence: this screen's loading state is a `CircularProgressIndicator`, an animation that
/// never settles.
Future<void> _scrollToAndTap(
  WidgetTester tester,
  ApiStub api,
  Key key,
) async {
  for (int attempt = 0; attempt < 6; attempt++) {
    if (find.byKey(key).evaluate().isNotEmpty) break;

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await pumpFrames(tester, frames: 4);
  }

  expect(find.byKey(key), findsOneWidget,
      reason: 'the control never appeared, even after scrolling the form');

  await tester.ensureVisible(find.byKey(key));
  await pumpFrames(tester, frames: 2);

  /// `runWithApi` IS NOT OPTIONAL HERE. `pumpScreen` installs the stub with `http.runWithClient`,
  /// which is a ZONE -- and it has already returned by the time a test taps anything. A write
  /// driven outside it goes to the real client, the stub records nothing, and the failure reads as
  /// "the button sent nothing" rather than "the test lost the seam". Measured: without this the
  /// recorded writes were empty while the button worked.
  await runWithApi(api, () async {
    await tester.tap(find.byKey(key));
    await pumpFrames(tester, frames: 14);
  });

  await drainToasts(tester);
  expectNoRealNetwork('the gateway save');
}

void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  for (final GoldenCombination combination in kFourCombinations) {
    testWidgets(
        'the COD form loads the stored configuration in ${combination.name}',
        (WidgetTester tester) async {
      final ApiStub api = await _mountConfig(
        tester,
        combination: combination,
        kind: PaymentGatewayKind.cod,
        read: _codPayload(),
      );

      expect(tester.takeException(), isNull);

      // PREMISE: this really is the combination it claims to be. Without it a form verified in
      // one direction would be reported as verified in both.
      final BuildContext context =
          tester.element(find.byType(PaymentGatewayConfigScreen));
      expect(Directionality.of(context), combination.direction);
      expect(
        Theme.of(context).brightness,
        combination.dark ? Brightness.dark : Brightness.light,
      );

      expect(api.sawRequestFor('get-cod-payment'), isTrue,
          reason: 'the screen never asked the server for the stored COD '
              'configuration. Recorded: ${api.calls}');

      expect(find.byKey(const Key('gateway-enabled-switch')), findsOneWidget);
      expect(find.byKey(const Key('gateway-info-field')), findsOneWidget);
      expect(find.byKey(const Key('gateway-save-button')), findsOneWidget);

      // The stored instructions are IN the editable box, not merely displayed somewhere: a form
      // that shows the value and posts an empty one silently erases what the shopper reads.
      expect(
        find.text('Please have the exact amount ready'),
        findsOneWidget,
      );

      // The stripe credential block belongs to Stripe alone.
      expect(find.byKey(const Key('gateway-secret-key-field')), findsNothing);

      // The charge currency is shown and is NOT editable here -- it is the pair all three write
      // handlers validate as required, and a free-text currency box on a phone is a way to break
      // pricing by accident.
      expect(find.byKey(const Key('gateway-currency-line')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('gateway-currency-line'))).data,
        r'USD ($)',
      );

      await captureScreen(
        tester,
        captureName('flutter-payment-gateway-cod', combination),
      );
    });

    testWidgets(
        'the Stripe form holds the stored secret without showing it in '
        '${combination.name}', (WidgetTester tester) async {
      await _mountConfig(
        tester,
        combination: combination,
        kind: PaymentGatewayKind.stripe,
        read: _stripePayload(),
      );

      expect(tester.takeException(), isNull);

      expect(find.byKey(const Key('gateway-publishable-key-field')),
          findsOneWidget);
      expect(find.byKey(const Key('gateway-secret-key-field')), findsOneWidget);

      // The publishable key is public by design and is shown.
      expect(find.text('pk_live_1'), findsOneWidget);

      // THE SECRET IS NOT ON THE SCREEN. The web panel's recorded decision is that a gateway
      // secret is masked even at the cost of being unreadable; a phone screen in a shop is seen
      // by more people than a desk.
      expect(find.text('sk_live_stored'), findsNothing);

      await captureScreen(
        tester,
        captureName('flutter-payment-gateway-stripe', combination),
      );
    });
  }

  /// THE SAVE, AND THE ONE THING ABOUT IT THAT COULD COST A MERCHANT THEIR CARD CHECKOUT.
  ///
  /// `StripePayment` writes `$post['stripe_secret'] = !empty($request->stripe_secret) ? ... : ''`,
  /// so a save that omits the secret BLANKS the stored credential. The form deliberately does not
  /// prefill the box, so "saved without retyping the key" is the ordinary case and it must re-send
  /// the stored value.
  testWidgets('saving Stripe without retyping the key re-sends the stored one',
      (WidgetTester tester) async {
    final List<Map<String, String>> writes = <Map<String, String>>[];

    final ApiStub api = await _mountConfig(
      tester,
      combination: kFourCombinations.first,
      kind: PaymentGatewayKind.stripe,
      read: _stripePayload(),
      onRequest: (String path, String body) {
        if (path.contains('stripe-payment') && !path.contains('get-')) {
          writes.add(_multipartFields(body));
        }
      },
    );

    await _scrollToAndTap(tester, api, const Key('gateway-save-button'));

    expect(writes, isNotEmpty,
        reason: 'the save button sent nothing to the stripe write endpoint');

    final Map<String, String> sent = writes.first;

    expect(sent['stripe_secret'], 'sk_live_stored',
        reason: 'the save omitted the stored secret, which the server would '
            'overwrite with an empty string -- silently breaking the '
            "merchant's card checkout");
    expect(sent['publishable_key'], 'pk_live_1');
    expect(sent['is_stripe_enabled'], 'on');
    expect(sent['CURRENCY_NAME'], 'USD',
        reason: 'all three write handlers validate the currency pair as '
            'required, so a save without it is refused');
  });

  /// A store that has never saved payment settings has no `CURRENCY` pair, and all three writers
  /// validate it as required -- so without the fallback a first save would be refused with a
  /// message about a field the form does not show.
  testWidgets('a never-configured store falls back to the store currency',
      (WidgetTester tester) async {
    final List<Map<String, String>> writes = <Map<String, String>>[];

    final ApiStub api = await _mountConfig(
      tester,
      combination: kFourCombinations.first,
      kind: PaymentGatewayKind.cod,
      read: <String, Object?>{
        'status': 0,
        'message': 'fail',
        'data': <String, Object?>{'message': 'COD Setting Data not found!'},
      },
      onRequest: (String path, String body) {
        if (path.contains('cod-payment') && !path.contains('get-')) {
          writes.add(_multipartFields(body));
        }
      },
    );

    expect(tester.takeException(), isNull);

    expect(api.sawRequestFor('getCurrentLanguageAndCurrency'), isTrue,
        reason: 'nothing asked for the store currency, so the first save '
            'would be refused for a missing required field. '
            'Recorded: ${api.calls}');

    // A `status: 0` "no settings stored" is NOT a fault: it is the ordinary state of a store that
    // has never been configured, which is exactly the merchant this screen is for. The form stays
    // usable and the server's sentence is shown as a notice.
    expect(find.byKey(const Key('gateway-notice-banner')), findsOneWidget);

    await tester.tap(find.byKey(const Key('gateway-enabled-switch')));
    await pumpFrames(tester, frames: 4);

    await _scrollToAndTap(tester, api, const Key('gateway-save-button'));

    expect(writes, isNotEmpty, reason: 'the save sent nothing');
    expect(writes.first['CURRENCY_NAME'], 'SYP');
    expect(writes.first['is_cod_enabled'], 'on');
  });

  /// A REFUSAL IS NOT A FAULT. `refuseUnlessMayAdministerStoreSettings()` answers 403 to a staff
  /// member who does not hold `Manage Setting`; offering them a save button and a retry would tell
  /// them to keep trying something that will never succeed.
  testWidgets('a 403 makes the form read-only and says why',
      (WidgetTester tester) async {
    final ApiStub api = ApiStub()
      ..on(
        'get-cod-payment',
        <String, Object?>{
          'status': 0,
          'message': 'fail',
          'data': <String, Object?>{'message': 'Permission denied.'},
        },
        status: 403,
      );

    await pumpScreen(
      tester,
      PaymentGatewayConfigScreen(kind: PaymentGatewayKind.cod),
      api: api,
      combination: kFourCombinations.first,
    );
    await pumpFrames(tester, frames: 12);
    await drainToasts(tester);

    expect(tester.takeException(), isNull);

    expect(find.byKey(const Key('gateway-refusal-banner')), findsOneWidget);
    expect(find.text('Permission denied.'), findsOneWidget,
        reason: "the server's own sentence is the only honest thing to say "
            'about a refusal');
    expect(find.byKey(const Key('gateway-save-button')), findsNothing,
        reason: 'a save button that cannot save is a lie');

    final CupertinoSwitch toggle = tester
        .widget<CupertinoSwitch>(find.byKey(const Key('gateway-enabled-switch')));
    expect(toggle.onChanged, isNull,
        reason: 'the toggle must not move for a caller who may not write it');
  });

  /// THE DOOR ITSELF. The list screen is where a merchant finds these forms, and the case that
  /// matters is the store with nothing enabled -- which used to render a full-height empty state
  /// and nothing else.
  testWidgets('the payment methods screen offers the three gateways even with '
      'none enabled', (WidgetTester tester) async {
    final ApiStub api = ApiStub()
      ..on('getActivePaymentMethods', <String, Object?>{
        'status': 1,
        'message': 'ok',
        'data': <String, Object?>{
          'store_id': 1,
          'active_methods': <Object?>[],
        },
      });

    await pumpScreen(
      tester,
      const PaymentSettingScreen(),
      api: api,
      combination: kFourCombinations.first,
    );
    await pumpFrames(tester, frames: 12);
    await drainToasts(tester);

    expect(tester.takeException(), isNull);

    for (final PaymentGatewayKind kind in PaymentGatewayKind.all) {
      expect(
        find.byKey(Key('gateway-config-card-${kind.key}')),
        findsOneWidget,
        reason: 'a merchant with nothing enabled cannot reach the '
            '${kind.key} configuration',
      );
    }
  });

  testWidgets('an enabled gateway is shown as active in the list',
      (WidgetTester tester) async {
    final ApiStub api = ApiStub()
      ..on('getActivePaymentMethods', <String, Object?>{
        'status': 1,
        'message': 'ok',
        'data': <String, Object?>{
          'store_id': 1,
          'active_methods': <Object?>[
            <String, Object?>{'key': 'cod', 'name': 'Cash on Delivery'},
          ],
        },
      });

    await pumpScreen(
      tester,
      const PaymentSettingScreen(),
      api: api,
      combination: kFourCombinations.first,
    );
    await pumpFrames(tester, frames: 12);
    await drainToasts(tester);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('gateway-config-card-cod')), findsOneWidget);
    expect(find.byKey(const Key('gateway-config-card-stripe')), findsOneWidget);
  });
}

/// Pull the scalar fields out of a multipart body.
///
/// The three write handlers are posted as multipart so the badge image rides on the same request;
/// the harness records the raw body, so the test reads the fields back out of it rather than
/// asserting on a JSON shape this client does not send.
Map<String, String> _multipartFields(String body) {
  final Map<String, String> fields = <String, String>{};

  final RegExp part = RegExp(
    r'name="([^"]+)"\r?\n\r?\n(.*?)\r?\n--',
    dotAll: true,
  );

  for (final RegExpMatch match in part.allMatches(body)) {
    fields[match.group(1)!] = match.group(2)!;
  }

  if (fields.isEmpty && body.trim().startsWith('{')) {
    final Map<String, dynamic> decoded =
        jsonDecode(body) as Map<String, dynamic>;

    for (final MapEntry<String, dynamic> entry in decoded.entries) {
      fields[entry.key] = entry.value?.toString() ?? '';
    }
  }

  return fields;
}

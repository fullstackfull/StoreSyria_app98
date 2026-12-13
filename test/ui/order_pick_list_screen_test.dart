import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/screen/order_screen/order_pick_list_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `ORD-008` — THE WAREHOUSE WAVE AS THE PICKER MEETS IT.
/// =================================================================================================
///
/// **FOUR STATES, AND THE FOURTH IS THE ONE NO STATUS CHECK AND NO EMPTY CHECK CAN SEE.** The server
/// DROPS an order id it cannot serve — another tenant's, a deleted row, a duplicate, anything past
/// its ceiling — rather than refusing the whole wave, and sends the count back as `refused`. So:
///
///   * the request failed — ERROR BEFORE EMPTY, because a picker told "nothing to pick" when the
///     network dropped walks away from a wave of real orders;
///   * EVERY requested id was dropped, which is the *"Choose at least one order to pick."* refusal —
///     and the refusal envelope carries `refused`, so the screen prints the figure beside the
///     sentence rather than letting a merchant who selected eight believe they selected none;
///   * real orders with nothing pickable in them, the ordinary empty state;
///   * **the wave came back and SOME ids were dropped.** The screen looks correct and is short. A
///     picker who asked for eight orders and is handed six must be told, or they cross the shop
///     floor twice.
///
/// AND A CODELESS SKU IS ORDINARY RATHER THAN EXCEPTIONAL. `products.product_code` is added by a
/// VENDORED module (`ProductBarCode`) and declared by no migration in the host schema, so the server
/// guards every read of it with `Schema::hasColumn()`: on an installation without that module EVERY
/// row is codeless. A screen that hid a blank would leave a picker scanning labels wondering whether
/// the app failed to load one.
void main() {
  setUpAll(() async {
    await initScreenHarness();
    Prefs.setStoreID('7');
  });
  tearDownAll(disposeScreenHarness);
  tearDown(() {
    Get.locale = const Locale('en', 'US');
    resetScreenHarness();
  });

  Map<String, Object?> sku({
    String name = 'Aleppo Soap',
    String? variantName,
    String? code = 'SKU-A',
    int quantity = 8,
    bool backorder = false,
    List<String> orders = const <String>['#1001'],
  }) {
    return <String, Object?>{
      'product_id': 31,
      'variant_id': 0,
      'name': name,
      'variant_name': variantName,
      'code': code,
      'quantity': quantity,
      'backorder': backorder,
      'orders': orders,
    };
  }

  Map<String, Object?> waveBody({
    List<Object?> skus = const <Object?>[],
    List<Object?> orders = const <Object?>[
      <String, Object?>{'id': 1001, 'reference': '#1001'},
    ],
    int units = 8,
    int distinct = 1,
    int returned = 1,
    int refused = 0,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'order pick list',
      'data': <String, Object?>{
        'store_id': 7,
        'locale': 'en',
        'rtl': false,
        'logo': null,
        'orders': orders,
        'skus': skus,
        'units': units,
        'distinct': distinct,
        'returned': returned,
        'refused': refused,
        'max_orders': 50,
      },
    };
  }

  Future<ApiStub> pump(
    WidgetTester tester, {
    required Object answer,
    int status = 200,
    List<int> orderIds = const <int>[1001],
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    final ApiStub api = ApiStub()..on('orders/pick-list', answer, status: status);

    await pumpScreen(
      tester,
      OrderPickListScreen(orderIds: orderIds),
      api: api,
      combination: combination,
    );

    return api;
  }

  testWidgets('it names every order in the query string and shows the walk it got back',
      (tester) async {
    final ApiStub api = await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku()], units: 8, distinct: 1, returned: 2, orders: <Object?>[
        <String, Object?>{'id': 1001, 'reference': '#1001'},
        <String, Object?>{'id': 1002, 'reference': '#1002'},
      ]),
      orderIds: <int>[1001, 1002],
    );

    expect(api.sawRequestFor('orders/pick-list'), isTrue);
    expect(api.sawRequestFor('store_id=7'), isTrue);
    // ONE `orders[]=` PER ID, REPEATED. PHP reads that as an ARRAY; a comma-joined single value
    // would arrive as one unparseable string and the server would answer "Choose at least one
    // order to pick." against a request that named two real orders.
    expect(api.sawRequestFor('orders%5B%5D=1001'), isTrue);
    expect(api.sawRequestFor('orders%5B%5D=1002'), isTrue);
    expect(
      api.sawRequestFor('lang='),
      isTrue,
      reason: 'the admin API never runs `SetLocate`, so every refusal sentence comes back in the '
          'application default unless the client says which language it is rendering in',
    );

    expect(find.text('Pick list'), findsAtLeastNWidgets(1));
    expect(find.text('What to pick'), findsOneWidget);
    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(find.text('#1001'), findsAtLeastNWidgets(1));
    expect(find.text('#1002'), findsOneWidget);
    expect(find.text('Orders in this wave'), findsOneWidget);
  });

  testWidgets('a non-positive id is not sent, so the server cannot count it as dropped',
      (tester) async {
    // A ZERO THIS CLIENT INVENTED WOULD BE COUNTED BY THE SERVER AS A REFUSED ID, and the screen
    // prints that figure — so the app would report that the server dropped one of the merchant's
    // own orders.
    final ApiStub api = await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku()]),
      orderIds: <int>[1001, 0, -4],
    );

    expect(api.sawRequestFor('orders%5B%5D=1001'), isTrue);
    expect(api.sawRequestFor('orders%5B%5D=0'), isFalse);
    expect(api.sawRequestFor('orders%5B%5D=-4'), isFalse);
  });

  testWidgets('a wave the server shortened says so above the walk', (tester) async {
    // **THE STATE NOTHING ELSE CAN SEE.** `status: 1`, a real walk, and two of the ids gone.
    await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku()], returned: 6, refused: 2),
      orderIds: <int>[1001, 1002, 1003, 1004, 1005, 1006, 1007, 1008],
    );

    expect(
      find.text('2 of the orders you asked for are not in this list.'),
      findsOneWidget,
      reason: 'the walk is short and looks correct; this banner is the only thing that can tell a '
          'picker so before they cross the shop floor',
    );
    expect(find.text('Orders requested'), findsOneWidget);
    expect(find.text('8'), findsAtLeastNWidgets(1));
    expect(find.text('Orders included'), findsOneWidget);
  });

  testWidgets('a full refusal shows the sentence AND how many ids were dropped', (tester) async {
    await pump(
      tester,
      answer: <String, Object?>{
        'status': 0,
        'message': 'Choose at least one order to pick.',
        'data': <String, Object?>{'refused': 3},
      },
      orderIds: <int>[2001, 2002, 2003],
    );

    expect(
      find.textContaining('Choose at least one order to pick.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('3 of the orders you asked for are not in this list.'),
      findsOneWidget,
      reason: 'a merchant who selected three orders and is told to choose one would otherwise '
          'conclude the app lost their selection; every id was another tenant\'s, deleted, or past '
          'the ceiling',
    );
    expect(find.text('There is nothing to pick in these orders'), findsNothing);
  });

  testWidgets('a failed request is an error, never "nothing to pick"', (tester) async {
    await pump(
      tester,
      answer: <String, Object?>{'status': 0, 'message': 'Server error'},
      status: 500,
    );

    expect(
      find.text('There is nothing to pick in these orders'),
      findsNothing,
      reason: 'ERROR BEFORE EMPTY — a picker told there is nothing to fetch when the request '
          'failed walks away from a wave of real orders',
    );
    expect(find.text('The pick list could not be loaded.'), findsOneWidget);
  });

  testWidgets('real orders with no pickable lines is the ordinary empty state', (tester) async {
    await pump(
      tester,
      answer: waveBody(skus: <Object?>[], units: 0, distinct: 0),
    );

    expect(find.text('There is nothing to pick in these orders'), findsOneWidget);
    expect(find.text('The pick list could not be loaded.'), findsNothing);
    expect(
      find.text('Orders in this wave'),
      findsOneWidget,
      reason: 'the orders are real and are still named, which is what separates this state from a '
          'wave the server refused',
    );
  });

  testWidgets('a codeless SKU says it has no code rather than showing a blank', (tester) async {
    await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku(code: null)]),
    );

    expect(find.text('Item code'), findsOneWidget);
    expect(
      find.text('No code'),
      findsOneWidget,
      reason: '`products.product_code` comes from a vendored module declared by no host migration, '
          'so on an installation without it every row is codeless — a picker scanning labels has to '
          'know the row has none',
    );
  });

  testWidgets('a backordered SKU warns the units may not be on the shelf', (tester) async {
    // ONE BACKORDERED LINE MAKES THE WHOLE SKU BACKORDERED — the server's rule, and the honest
    // aggregate for a figure that is a sum across the wave.
    await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku(backorder: true)]),
    );

    expect(find.text('Some units may not be on the shelf'), findsOneWidget);
  });

  testWidgets('the wave carries no money anywhere on the screen', (tester) async {
    // A PICKER IS BEING TOLD WHAT TO FETCH OFF A SHELF. The server's builder sends no price, total
    // or currency, and a mixed-currency total across several orders is a figure this platform's
    // metric layer refuses to compute rather than guess — so no screen built on it may print one.
    await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku()]),
    );

    for (final String token in <String>[r'$', '£', '€', 'Total', 'Price']) {
      expect(
        find.textContaining(token),
        findsNothing,
        reason: 'the wave payload carries no money and this screen must not invent any: found '
            '"$token"',
      );
    }
  });

  testWidgets('it renders in Arabic, right to left, without overflowing', (tester) async {
    Get.locale = const Locale('ar', 'SA');

    await pump(
      tester,
      answer: waveBody(skus: <Object?>[sku(backorder: true, code: null)], refused: 1),
      combination: const GoldenCombination(
        'light-rtl',
        dark: false,
        direction: TextDirection.rtl,
      ),
    );

    expect(find.text('قائمة التجهيز'), findsAtLeastNWidgets(1));
    expect(find.text('ما يجب تجهيزه'), findsOneWidget);
    expect(find.text('بلا رمز'), findsOneWidget);
    expect(find.text('قد لا تكون كل الوحدات على الرف'), findsOneWidget);

    expect(
      tester.takeException(),
      isNull,
      reason: 'a RenderFlex overflow surfaces as an exception rather than a failed finder, so a '
          'text assertion alone would pass on a visibly broken screen',
    );
  });

  for (final GoldenCombination combination in kFourCombinations) {
    testWidgets('its tap targets meet the guideline in ${combination.name}', (tester) async {
      // REACHABLE ONLY BY NAVIGATION, so `screen_accessibility_guidelines_test` deliberately does
      // not cover it — its docblock scopes itself to "the list surfaces a merchant starts from".
      if (combination.direction == TextDirection.rtl) {
        Get.locale = const Locale('ar', 'SA');
      }

      await pump(
        tester,
        answer: waveBody(
          skus: <Object?>[sku(), sku(name: 'Olive Oil', code: null, backorder: true)],
          distinct: 2,
          units: 14,
        ),
        combination: combination,
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  }
}

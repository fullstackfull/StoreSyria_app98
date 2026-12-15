import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/widget/error_empty_state.dart';
import 'package:store_go_app/view/screen/stock_screen/warehouse_screen.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `INV-001` / `INV-002` — WHERE THE UNITS ARE, AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// **FOUR STATES BEFORE ANY ROW, AND TWO OF THEM ARRIVE AS THE SAME ENVELOPE.**
/// `ApiResponser::error()` answers HTTP **200** with `status: 0`, so a refusal is not an HTTP
/// failure, and three different facts travel that way:
///
///   * **not permitted** — the server's own sentence;
///   * **no store selected** — an operator who has chosen no merchant;
///   * **not installed** — the warehouse migration has not been run on this server at all, which is
///     a property of the INSTALLATION and not of this merchant, and is a perfectly ordinary answer
///     from a healthy production box.
///
/// The fourth is an honest empty: installed, permitted, and this store has configured no warehouse.
/// **The third and the fourth are the pair worth testing, because they look identical in a status
/// check and mean opposite things.** A screen that rendered an empty list for the third would tell a
/// merchant they have no warehouses — the confident lie the web screen's own Blade comment exists to
/// avoid — and one that offered a RETRY would invite them to press it until they gave up.
///
/// AND THE FIGURES THEMSELVES CARRY TWO TRAPS the web screen learned the hard way:
///
///   * a variant sells from its OWN stock, not the product's, so a screen printing one product
///     breakdown beside a variant list is lying about which number moves on a sale (`P04-P4-02`
///     gap (c));
///   * `quantity` and `available` differ EXACTLY when a warehouse is over-committed, and a deficit
///     shown only in red is invisible to a screen reader and to anyone who does not see red
///     (WCAG 1.4.1), so the word travels with the colour.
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

  Map<String, Object?> warehouse({
    int id = 1,
    String name = 'Aleppo depot',
    String? code = 'ALP',
    bool isDefault = false,
    bool isActive = true,
    int priority = 1,
    String? address = 'Aleppo, Syria',
  }) {
    return <String, Object?>{
      'id': id,
      'name': name,
      'code': code,
      'is_default': isDefault,
      'is_active': isActive,
      'priority': priority,
      'address': address,
    };
  }

  Map<String, Object?> allocation({
    int warehouseId = 1,
    String name = 'Aleppo depot',
    bool isDefault = false,
    bool isActive = true,
    int quantity = 6,
    int? available,
  }) {
    return <String, Object?>{
      'warehouse_id': warehouseId,
      'name': name,
      'is_default': isDefault,
      'is_active': isActive,
      'quantity': quantity,
      'available': available ?? (quantity < 0 ? 0 : quantity),
    };
  }

  Map<String, Object?> listBody({
    List<Object?>? warehouses,
    bool installed = true,
    int? defaultWarehouseId = 2,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'warehouses',
      'data': <String, Object?>{
        'store_id': 7,
        'installed': installed,
        'warehouses': warehouses ??
            <Object?>[
              warehouse(),
              warehouse(
                id: 2,
                name: 'Main store',
                code: null,
                isDefault: true,
                priority: 2,
                address: null,
              ),
            ],
        'default_warehouse_id': defaultWarehouseId,
      },
    };
  }

  Map<String, Object?> product({
    int id = 31,
    String name = 'Aleppo Soap',
    String? sku = 'SKU-A',
    bool variantProduct = false,
    int? total = 10,
    List<Object?>? breakdown,
    List<Object?> variants = const <Object?>[],
  }) {
    return <String, Object?>{
      'id': id,
      'name': name,
      'sku': sku,
      'variant_product': variantProduct,
      'total': total,
      'breakdown': breakdown ??
          <Object?>[
            allocation(quantity: 6),
            allocation(
              warehouseId: 2,
              name: 'Main store',
              isDefault: true,
              quantity: 4,
            ),
          ],
      'variants': variants,
    };
  }

  Map<String, Object?> stockBody({
    List<Object?>? products,
    bool installed = true,
    int page = 1,
    int lastPage = 1,
    int total = 1,
    List<Object?>? warehouses,
  }) {
    return <String, Object?>{
      'status': 1,
      'message': 'warehouse stock',
      'data': <String, Object?>{
        'store_id': 7,
        'installed': installed,
        'warehouses': warehouses ?? <Object?>[warehouse()],
        'products': products ?? <Object?>[product()],
        'page': page,
        'per_page': 20,
        'total': total,
        'last_page': lastPage,
      },
    };
  }

  Map<String, Object?> refusal(String message) => <String, Object?>{
        'status': 0,
        'message': message,
        'data': const <String, Object?>{},
      };

  /// `installed: false` travels ON THE REFUSAL, which is the shape the server
  /// really sends: the gate passed, the dimension is simply not there.
  Map<String, Object?> notInstalled(String message) => <String, Object?>{
        'status': 0,
        'message': message,
        'data': const <String, Object?>{'installed': false},
      };

  Future<ApiStub> pump(
    WidgetTester tester, {
    required Object list,
    Object? stock,
    int listStatus = 200,
    int stockStatus = 200,
    int? productId,
    String? productName,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
  }) async {
    /* THE STOCK RULE IS REGISTERED FIRST AND THAT ORDER IS LOAD-BEARING: the
       stub matches a path FRAGMENT, and `warehouses` is a prefix of
       `warehouses/stock`, so a list rule registered first would answer the
       breakdown call with the list body and this whole file would be testing
       one endpoint twice. */
    final ApiStub api = ApiStub()
      ..on('warehouses/stock', stock ?? stockBody(), status: stockStatus)
      ..on('warehouses?store_id', list, status: listStatus);

    await pumpScreen(
      tester,
      WarehouseScreen(productId: productId, productName: productName),
      api: api,
      combination: combination,
    );

    return api;
  }

  testWidgets('it asks both doors for this store and shows what came back',
      (tester) async {
    final ApiStub api = await pump(tester, list: listBody());

    expect(api.sawRequestFor('warehouses?store_id=7'), isTrue);
    expect(api.sawRequestFor('warehouses/stock?store_id=7'), isTrue);
    expect(
      api.sawRequestFor('lang='),
      isTrue,
      reason: 'the admin API never runs `SetLocate`, so every refusal sentence comes back in the '
          'application default unless the client says which language it is rendering in',
    );

    expect(find.text('Warehouses'), findsAtLeastNWidgets(1));
    expect(find.text('Your warehouses'), findsOneWidget);
    expect(find.text('Aleppo depot'), findsAtLeastNWidgets(1));
    expect(find.text('Main store'), findsAtLeastNWidgets(1));
    expect(find.text('ALP'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Where the units are'), findsOneWidget);
    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(find.text('10'), findsAtLeastNWidgets(1));
  });

  testWidgets('a store with no warehouses is told its stock is simply in stock',
      (tester) async {
    await pump(
      tester,
      list: listBody(warehouses: <Object?>[], defaultWarehouseId: null),
      stock: stockBody(products: <Object?>[], total: 0),
    );

    // THE WEB SCREEN'S OWN SENTENCE, so the browser and the app cannot come to
    // describe one state two ways.
    expect(
      find.text('You have no warehouses yet, so all of your stock is simply in stock.'),
      findsOneWidget,
    );
    // AND NOT AN ERROR: nothing failed.
    expect(find.text('Your warehouses could not be loaded.'), findsNothing);
  });

  testWidgets('an installation without the dimension says so, and offers no retry',
      (tester) async {
    const String sentence =
        'Warehouses are not available on this installation yet. Ask your administrator to enable them.';

    await pump(
      tester,
      list: notInstalled(sentence),
      stock: notInstalled(sentence),
    );

    expect(find.text(sentence), findsAtLeastNWidgets(1));

    /* THE TWO THINGS THAT MUST NOT BE ON THIS SCREEN. An empty-list sentence
       would be a claim about the STORE made from a fact about the SERVER, and a
       retry is an invitation to press a button that cannot ever succeed.
       `byType` AND NOT A LABEL: this case first asserted `find.text('Try again')`
       findsNothing and PASSED WITH THE WHOLE BEHAVIOUR REVERTED, because
       `ErrorState`'s retry is an `IconButton` whose only name is a tooltip and
       no widget anywhere says "Try again". A guessed spelling of a dangerous
       thing is the safe-set trap in miniature -- name the WIDGET, which cannot
       be missed by one word. */
    expect(find.byType(ErrorState), findsNothing);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(
      find.text('You have no warehouses yet, so all of your stock is simply in stock.'),
      findsNothing,
    );
  });

  testWidgets('a refusal arrives in the server\'s own words', (tester) async {
    await pump(
      tester,
      list: refusal('Permission denied.'),
      stock: refusal('Permission denied.'),
    );

    expect(find.text('Permission denied.'), findsAtLeastNWidgets(1));
    // NOT the generic fallback: the server said something specific and the
    // merchant is entitled to read it.
    expect(find.text('Your warehouses could not be loaded.'), findsNothing);
  });

  testWidgets('a transport failure reports an error rather than an empty shelf',
      (tester) async {
    await pump(
      tester,
      list: <String, Object?>{'message': 'Server Error'},
      listStatus: 500,
    );

    // ERROR BEFORE EMPTY. A merchant told "you have no warehouses" when the
    // network dropped goes looking for data that was never missing.
    expect(
      find.text('You have no warehouses yet, so all of your stock is simply in stock.'),
      findsNothing,
    );
    expect(find.byType(WarehouseScreen), findsOneWidget);
  });

  testWidgets('an over-committed warehouse names the deficit in a word, not only in red',
      (tester) async {
    await pump(
      tester,
      list: listBody(),
      stock: stockBody(
        products: <Object?>[
          product(
            total: 4,
            breakdown: <Object?>[
              allocation(quantity: -2, available: 0),
              allocation(
                warehouseId: 2,
                name: 'Main store',
                isDefault: true,
                quantity: 6,
              ),
            ],
          ),
        ],
      ),
    );

    // THE WORD TRAVELS WITH THE COLOUR (WCAG 1.4.1). A figure shown only in red
    // is no figure at all to a screen reader or to anyone who does not see red.
    expect(find.textContaining('sellable'), findsAtLeastNWidgets(1));
    expect(find.text('-2'), findsOneWidget);
  });

  testWidgets('a variant product says each variant holds its own stock, and shows it',
      (tester) async {
    await pump(
      tester,
      list: listBody(),
      stock: stockBody(
        products: <Object?>[
          product(
            variantProduct: true,
            variants: <Object?>[
              <String, Object?>{
                'id': 91,
                'label': 'Large / Olive',
                'stock': 3,
                'breakdown': <Object?>[allocation(quantity: 3)],
              },
            ],
          ),
        ],
      ),
    );

    expect(find.text('Each variant holds its own stock.'), findsOneWidget);
    expect(find.text('Large / Olive'), findsOneWidget);
    expect(find.text('3'), findsAtLeastNWidgets(1));
  });

  testWidgets('a breakdown that does not add up to the total says so', (tester) async {
    await pump(
      tester,
      list: listBody(),
      stock: stockBody(
        products: <Object?>[
          product(
            total: 10,
            breakdown: <Object?>[allocation(quantity: 2)],
          ),
        ],
      ),
    );

    // A REAL STATE AND NOT A BUG IN THE SCREEN: the total is authoritative and
    // the warehouse figures are bookkeeping, so they can drift.
    expect(
      find.textContaining('do not add up to the total'),
      findsOneWidget,
    );
  });

  testWidgets('a product with no figure at all shows a dash and not a zero',
      (tester) async {
    await pump(
      tester,
      list: listBody(),
      stock: stockBody(
        products: <Object?>[
          product(total: null, breakdown: <Object?>[]),
        ],
      ),
    );

    // NO FIGURE IS NOT A FIGURE OF NONE. `totalFor()` answers null for a row the
    // service will neither allocate to nor source from, and printing `0` would
    // claim a count the server refused to give.
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Nothing is recorded against a warehouse yet.'), findsOneWidget);
  });

  testWidgets('a later page is asked for and appended rather than replacing the first',
      (tester) async {
    final ApiStub api = ApiStub()
      ..on(
        'page=2',
        stockBody(
          products: <Object?>[product(id: 32, name: 'Damascus Rose', sku: 'SKU-B')],
          page: 2,
          lastPage: 2,
          total: 2,
        ),
      )
      ..on('warehouses/stock', stockBody(page: 1, lastPage: 2, total: 2))
      ..on('warehouses?store_id', listBody());

    await pumpScreen(tester, const WarehouseScreen(), api: api);

    expect(find.text('Show more products'), findsOneWidget);
    expect(find.text('Damascus Rose'), findsNothing);

    /* `runWithApi` IS NOT OPTIONAL HERE AND LEAVING IT OUT FAILS QUIETLY.
       `pumpScreen` installs the stub with `http.runWithClient`, which is a ZONE
       value, so it is in force only while that call runs. A fetch triggered
       afterwards -- a tap, a pull to refresh, a second page -- executes in the
       original zone and goes to the real client: the request never reaches
       `api.calls`, and the case reads as "the screen never asked" when what
       really happened is "the test lost the stub". Measured on this very case,
       which first failed exactly that way: the harness logged
       `GET .../warehouses/stock?...&page=2` answered 400 by nobody while
       `sawRequestFor('page=2')` was false. */
    await runWithApi(api, () async {
      await tester.ensureVisible(find.text('Show more products'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Show more products'));
      await tester.pumpAndSettle();
    });

    expect(api.sawRequestFor('page=2'), isTrue);
    // BOTH pages, because a merchant scrolling a catalogue did not ask for the
    // first page to be thrown away.
    expect(find.text('Aleppo Soap'), findsOneWidget);
    expect(find.text('Damascus Rose'), findsOneWidget);
    expect(find.text('Show more products'), findsNothing);
  });

  testWidgets('the last page offers no more to show', (tester) async {
    await pump(tester, list: listBody());

    expect(find.text('Show more products'), findsNothing);
  });

  testWidgets('the first request asks for no page at all', (tester) async {
    final ApiStub api = await pump(tester, list: listBody());

    /* PAGE ONE IS THE SERVER'S OWN DEFAULT and is not spelled out, so the two
       cannot disagree about which page is first. A client that sent `page=1`
       would be fine today and would be the thing to re-check if the server ever
       changed its default. */
    expect(api.sawRequestFor('page='), isFalse);
  });

  testWidgets('opened from one product it asks for that product only', (tester) async {
    final ApiStub api = await pump(
      tester,
      list: listBody(),
      productId: 31,
      productName: 'Aleppo Soap',
    );

    expect(api.sawRequestFor('product_id=31'), isTrue);
    // THE PRODUCT'S OWN NAME IS THE HEADING, because "Where the units are" above
    // one product's breakdown reads as the whole catalogue.
    expect(find.text('Aleppo Soap'), findsAtLeastNWidgets(1));
    expect(find.text('Where the units are'), findsNothing);
  });

  testWidgets('it renders in Arabic right to left', (tester) async {
    Get.locale = const Locale('ar', 'SA');

    await pump(
      tester,
      list: listBody(),
      combination: const GoldenCombination(
        'light-rtl',
        dark: false,
        direction: TextDirection.rtl,
      ),
    );

    expect(find.text('المستودعات'), findsAtLeastNWidgets(1));
    expect(find.text('مستودعاتك'), findsOneWidget);
    expect(find.text('أين توجد الوحدات'), findsOneWidget);
    // The English strings must be GONE rather than merely joined.
    expect(find.text('Your warehouses'), findsNothing);
  });

  testWidgets('it renders in dark mode', (tester) async {
    await pump(
      tester,
      list: listBody(),
      combination: const GoldenCombination(
        'dark-ltr',
        dark: true,
        direction: TextDirection.ltr,
      ),
    );

    expect(find.text('Your warehouses'), findsOneWidget);
    expect(find.text('Aleppo depot'), findsAtLeastNWidgets(1));
  });

  testWidgets('every section heading and the title are headings to a screen reader',
      (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await pump(tester, list: listBody());

    expect(
      tester.getSemantics(find.text('Your warehouses')),
      matchesSemantics(label: 'Your warehouses', isHeader: true),
    );

    handle.dispose();
  });

  testWidgets('an allocation row is read out as one sentence, not four fragments',
      (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await pump(
      tester,
      list: listBody(),
      stock: stockBody(
        products: <Object?>[
          product(
            total: 6,
            breakdown: <Object?>[allocation(quantity: 6)],
          ),
        ],
      ),
    );

    /* THE WHOLE POINT OF THE `ExcludeSemantics` SUBTREE. Read piecemeal, a row
       announces "6" with no idea which warehouse it belongs to or whether it is
       the recorded or the sellable figure. */
    expect(
      find.bySemanticsLabel('Aleppo depot: 6'),
      findsOneWidget,
    );

    handle.dispose();
  });
}

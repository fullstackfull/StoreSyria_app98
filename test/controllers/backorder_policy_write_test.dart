import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/controller/product_controller/backorder_policy_controller.dart';

import '../support/screen_harness.dart';

/// `INV-006(c)` — THE BACKORDER-POLICY WRITE CLIENT, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// WHY THE REAL REPOSITORY AND A STUBBED SERVER. The two writes are a contract with doors this app had
/// no client for, and the properties that can break them are invisible to a fake repository:
///
///   1. **THE ONE CHANGED FIELD GOES IN THE BODY; THE STORE DOES NOT TRAVEL AT ALL.**
///      `BackorderPolicyApiController` resolves the store from the signed-in principal
///      (`AdminApiStore::forPrincipal`, which reads `query('store_id')`, never the POST body), so this
///      client sends no `store_id` on either axis. `ApiStub.onRequest` hands back the raw body, which
///      is where this is decidable.
///   2. **THE PRODUCT ID RIDES THE ROUTE, NEVER THE BODY.** A promise posts to
///      `backorder-policy/products/{id}/promise`; the id is a path segment, so a body `product` key
///      could never redirect it. The stub records the URL, which is where this is decidable.
///   3. **THE READ AND THE TWO WRITES SHARE THE `backorder-policy` STEM AND DIFFER BY VERB.** A stub
///      keyed on the path alone would answer a POST with the GET's body and hide a refusal; the rules
///      below are keyed by method, the trap `return_policy_write_test` records.
///
/// The controller's `onInit` fires the GET, so every case stubs both verbs.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The `backorder_policy` envelope every door answers. [storeDefault] and [promisedDate] are what
  /// the server read back; a write echoes the read shape with `outcome: saved`.
  Map<String, Object?> envelope({
    String storeDefault = 'not_allow',
    String promisedDate = '',
    String? outcome,
    String? message,
  }) {
    final data = <String, Object?>{
      'store_default': storeDefault,
      'choices': <String>['not_allow', 'notify_customer', 'allow'],
      'products': <Map<String, Object?>>[
        <String, Object?>{
          'id': 5,
          'name': 'Blue widget',
          'stock_order_status': 'allow',
          'promised_date': promisedDate,
        },
      ],
      'page': 1,
      'per_page': 25,
      'total': 1,
      'last_page': 1,
    };
    if (outcome != null) data['outcome'] = outcome;
    if (message != null) data['message'] = message;

    return <String, Object?>{
      'status': 1,
      'message': message ?? 'backorder_policy',
      'data': data,
    };
  }

  Map<String, Object?> refusal(String message, {String outcome = 'invalid_choice'}) =>
      <String, Object?>{
        'status': 0,
        'message': message,
        'data': <String, Object?>{'outcome': outcome},
      };

  ({BackorderPolicyController controller, ApiStub api, List<({String path, String body})> writes}) open({
    Object? readBody,
    Object? writeBody,
  }) {
    final ApiStub api = ApiStub();
    final List<({String path, String body})> writes = <({String path, String body})>[];

    // The POST rule is keyed by method, so it answers BOTH write doors (default and promise) while the
    // GET rule answers the init read — the same stem, split only by verb.
    api
        .on('backorder-policy', writeBody ?? envelope(outcome: 'saved', message: 'Saved.'),
            method: 'POST')
        .on('backorder-policy', readBody ?? envelope(storeDefault: 'not_allow'), method: 'GET');

    api.onRequest = (path, body) {
      if (path.contains('backorder-policy') && body.isNotEmpty) {
        writes.add((path: path, body: body));
      }
    };

    return (controller: BackorderPolicyController(), api: api, writes: writes);
  }

  test('setting the default posts the choice in the body and sends no store id', () async {
    final o = open(writeBody: envelope(storeDefault: 'allow', outcome: 'saved', message: 'Saved.'));

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.setDefault('allow', 'save failed');
    });

    expect(ok, isTrue);

    final write = o.writes.firstWhere((w) => w.path.contains('/default'));
    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;

    expect(sent['choice'], 'allow', reason: 'the choice is the one field the default write posts');
    expect(sent.containsKey('store_id'), isFalse,
        reason: 'the handler resolves the store from the principal; a body store_id would be dead '
            'weight a later reader could mistake for the thing being authorised');

    expect(o.api.calls.any((c) => c.contains('store_id=')), isFalse);
    expect(o.api.calls.any((c) => c.contains('lang=')), isTrue,
        reason: 'the admin API never runs SetLocate, so the locale has to be asked for');
  });

  test('a successful default save adopts the choice the server read back, not the posted value', () async {
    // The server re-reads through its one authority; the client must show what came back.
    final o = open(writeBody: envelope(storeDefault: 'notify_customer', outcome: 'saved', message: 'Saved.'));

    await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.setDefault('allow', 'save failed');
    });

    expect(o.controller.writeSuccess.value, isTrue);
    expect(o.controller.writeMessage.value, 'Saved.');
    expect(o.controller.page.value.storeDefault, 'notify_customer',
        reason: 'the write door answers the read envelope; the controller adopts it');
  });

  test('a promise posts the date in the body and the product id in the route', () async {
    final o = open(
      writeBody: envelope(storeDefault: 'allow', promisedDate: '2027-01-15', outcome: 'saved', message: 'Date saved.'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.promise(5, '2027-01-15', 'save failed');
    });

    expect(ok, isTrue);

    final write = o.writes.firstWhere((w) => w.path.contains('/promise'));
    expect(write.path, contains('/products/5/promise'),
        reason: 'the product id rides the route, so a body key could never redirect the write');

    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;
    expect(sent['available_from'], '2027-01-15');
    expect(sent.containsKey('store_id'), isFalse);
    expect(sent.containsKey('product'), isFalse,
        reason: 'the id is in the route; a body product key would be a second, forgeable target');

    expect(o.controller.page.value.products.first.promisedDate, '2027-01-15',
        reason: 'the promise write answers the refreshed envelope; the controller adopts it');
  });

  test('an empty date clears a promise and is still a confirmed write', () async {
    final o = open(
      readBody: envelope(storeDefault: 'allow', promisedDate: '2027-01-15'),
      writeBody: envelope(storeDefault: 'allow', promisedDate: '', outcome: 'saved', message: 'Date removed.'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.promise(5, '', 'save failed');
    });

    expect(ok, isTrue);

    final write = o.writes.firstWhere((w) => w.path.contains('/promise'));
    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;
    expect(sent['available_from'], '',
        reason: 'an empty date is how the one control says "remove the promise"');
    expect(o.controller.page.value.products.first.promisedDate, '',
        reason: 'the refreshed envelope carries no date, so the screen shows none');
  });

  test('a refused write keeps the server sentence and changes nothing on screen', () async {
    final o = open(
      readBody: envelope(storeDefault: 'allow'),
      writeBody: refusal('Choose one of the backorder options.'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.setDefault('teleport', 'save failed');
    });

    expect(ok, isFalse);
    expect(o.controller.writeSuccess.value, isFalse);
    expect(o.controller.writeMessage.value, 'Choose one of the backorder options.',
        reason: 'the refusal arrives as HTTP 200 with status 0, so it is read from the envelope');
    expect(o.controller.page.value.storeDefault, 'allow',
        reason: 'a refused write must not move the default the screen shows');
  });

  test('a not_authorised refusal is surfaced as a refusal, not a success', () async {
    final o = open(
      writeBody: refusal('You do not have permission to change the backorder policy.',
          outcome: 'not_authorised'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.promise(5, '2027-01-15', 'save failed');
    });

    expect(ok, isFalse);
    expect(o.controller.writeMessage.value,
        'You do not have permission to change the backorder policy.');
  });
}

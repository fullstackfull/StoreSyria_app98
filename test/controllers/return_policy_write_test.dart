import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/controller/order_controller/return_policy_controller.dart';

import '../support/screen_harness.dart';

/// `RET-02` — THE RETURN-WINDOW WRITE CLIENT, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// WHY THE REAL REPOSITORY AND A STUBBED SERVER. The write is a contract with a door this app had no
/// client for, and the two properties that can break it are invisible to a fake repository:
///
///   1. **THE WINDOW GOES IN THE BODY; THE STORE DOES NOT TRAVEL AT ALL.**
///      `ReturnPolicyApiController::update()` resolves the store from the signed-in principal
///      (`AdminApiStore::forPrincipal`, which reads `query('store_id')`, never the POST body), so this
///      client sends no `store_id` on either axis. A fake repository would prove a method was called;
///      `ApiStub.onRequest` hands back the raw body, which is where this is decidable.
///   2. **THE READ AND WRITE DOORS SHARE `api/admin/return-policy` AND DIFFER ONLY BY VERB.** A stub
///      keyed on the path alone would answer the POST with the GET's body and hide a refusal. The
///      rules below are keyed by method, the same trap `stock_hold_write_test` records.
///
/// The controller's `onInit` fires the GET, so every case stubs both verbs.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  /// The `return_policy` envelope both doors answer. [days] is the window the server read back; the
  /// write echoes the read shape with `outcome: saved`.
  Map<String, Object?> envelope({int days = 14, String? outcome, String? message}) {
    final data = <String, Object?>{
      'window_days': days,
      'default_window_days': 14,
      'max_window_days': 365,
      'basis': 'confirmed_delivery',
      'terms_version': 1,
      'protected_reasons': <String>['Defective goods', 'Incorrect goods', 'Misdescribed goods'],
      'store_id': 7,
      'locale': 'en',
    };
    if (outcome != null) data['outcome'] = outcome;
    if (message != null) data['message'] = message;

    return <String, Object?>{
      'status': 1,
      'message': message ?? 'return policy',
      'data': data,
    };
  }

  Map<String, Object?> refusal(String message, {String outcome = 'invalid_window'}) =>
      <String, Object?>{
        'status': 0,
        'message': message,
        'data': <String, Object?>{'outcome': outcome},
      };

  ({ReturnPolicyController controller, ApiStub api, List<({String path, String body})> writes}) open({
    Object? readBody,
    Object? writeBody,
  }) {
    final ApiStub api = ApiStub();
    final List<({String path, String body})> writes = <({String path, String body})>[];

    api
        .on('return-policy', writeBody ?? envelope(outcome: 'saved', message: 'Return policy saved.'),
            method: 'POST')
        .on('return-policy', readBody ?? envelope(days: 30), method: 'GET');

    api.onRequest = (path, body) {
      if (path.contains('return-policy')) {
        writes.add((path: path, body: body));
      }
    };

    return (controller: ReturnPolicyController(), api: api, writes: writes);
  }

  test('the window travels in the body and the store does not travel at all', () async {
    final o = open(writeBody: envelope(days: 21, outcome: 'saved', message: 'Return policy saved.'));

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.save(21, 'save failed');
    });

    expect(ok, isTrue);

    final write = o.writes.firstWhere((w) => w.body.isNotEmpty);
    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;

    expect(sent['return_window_days'], anyOf(21, '21'),
        reason: 'the day-count is the one field the write posts');
    expect(sent.containsKey('store_id'), isFalse,
        reason: 'the handler resolves the store from the principal; a body store_id would be dead '
            'weight a later reader could mistake for the thing being authorised');

    // The store is not in the query either — the GET and POST both send only lang.
    expect(o.api.calls.any((c) => c.contains('store_id=')), isFalse);
    expect(o.api.calls.any((c) => c.contains('lang=')), isTrue,
        reason: 'the admin API never runs SetLocate, so the locale has to be asked for');
  });

  test('a successful save adopts the figure the server read back, not the posted value', () async {
    // The server clamps/falls back through its one authority; the client must show what came back.
    final o = open(writeBody: envelope(days: 45, outcome: 'saved', message: 'Return policy saved.'));

    await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.save(45, 'save failed');
    });

    expect(o.controller.writeSuccess.value, isTrue);
    expect(o.controller.writeMessage.value, 'Return policy saved.');
    expect(o.controller.view.value.windowDays, 45,
        reason: 'the write door answers the read envelope; the controller adopts it');
  });

  test('a refused save keeps the server sentence and changes no window on screen', () async {
    final o = open(
      readBody: envelope(days: 30),
      writeBody: refusal('Enter a return window between 0 and 365 days.'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.save(999, 'save failed');
    });

    expect(ok, isFalse);
    expect(o.controller.writeSuccess.value, isFalse);
    expect(o.controller.writeMessage.value, 'Enter a return window between 0 and 365 days.',
        reason: 'the refusal arrives as HTTP 200 with status 0, so it is read from the envelope');
    expect(o.controller.view.value.windowDays, 30,
        reason: 'a refused write must not move the figure the screen shows');
  });

  test('a not_authorised refusal is surfaced as a refusal, not a success', () async {
    final o = open(
      writeBody: refusal('You do not have permission to change the return policy.',
          outcome: 'not_authorised'),
    );

    final bool ok = await runWithApi(o.api, () async {
      await o.controller.load();
      return o.controller.save(10, 'save failed');
    });

    expect(ok, isFalse);
    expect(o.controller.writeMessage.value, 'You do not have permission to change the return policy.');
  });
}

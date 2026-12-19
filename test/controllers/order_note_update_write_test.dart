import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/controller/order_controller/order_controller.dart';

import '../support/screen_harness.dart';

/// `ORD-005(c)` — THE ORDER-NOTE EDIT CLIENT, DRIVEN THROUGH THE REAL REPOSITORY.
/// =================================================================================================
///
/// The admin app could ADD and REMOVE a note; it could not CORRECT one. `updateOrderNote` is the
/// edit twin, and the properties that can break it are invisible to a fake repository:
///
///   1. **ONLY THE TEXT MOVES.** The server (`DashboardController::UpdateOrderNote`) rewrites the
///      `notes` column alone and never reads `note_type` — flipping a `private_note` to
///      `to_customer` would disclose something a shopper could then read. So this client must NOT
///      send a `note_type`, and `ApiStub.onRequest` hands back the raw body, which is where that is
///      decidable.
///   2. **THE STORE RIDES THE BODY, like the create/delete note siblings** (the note doors predate
///      the query-string convention and resolve the store from `resolveOwnedStore($request->store_id)`
///      intersected with the caller's own stores). So unlike the backorder write, this client DOES
///      send `store_id` — the sibling shape, not a new rule.
///   3. **A REFUSAL ARRIVES AS HTTP 200 `{status:0}`** (author-only, both permissions), so it lands
///      in `onSuccess`; `apiRefused` is the only thing that can tell it from a save, and the method
///      must return false and claim nothing.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  tearDown(resetScreenHarness);

  Map<String, Object?> saved(String text) => <String, Object?>{
        'status': 1,
        'message': 'Order note updated successfully.',
        'data': <String, Object?>{
          'note': <String, Object?>{
            'id': 3,
            'order_id': 12,
            'customer_id': null,
            'note': text,
            'note_type': 'private_note',
            'status': null,
            'created_at': '2026-12-18T00:00:00.000000Z',
          },
        },
      };

  Map<String, Object?> refusal(String message) => <String, Object?>{
        'status': 0,
        'message': message,
        'data': <String, Object?>{'message': message},
      };

  ({OrderController controller, ApiStub api, List<({String path, String body})> writes}) open({
    Object? writeBody,
  }) {
    final ApiStub api = ApiStub();
    final List<({String path, String body})> writes = <({String path, String body})>[];

    api.on('orders/notes/update', writeBody ?? saved('fixed'), method: 'POST');

    api.onRequest = (path, body) {
      if (path.contains('orders/notes/update') && body.isNotEmpty) {
        writes.add((path: path, body: body));
      }
    };

    return (controller: OrderController(), api: api, writes: writes);
  }

  test('a correction posts note_id and the new text, with the store but no note_type', () async {
    final o = open(writeBody: saved('ships tomorrow'));

    final bool ok = await runWithApi(o.api, () {
      return o.controller.updateOrderNote(noteId: 3, note: 'ships tomorrow');
    });

    expect(ok, isTrue, reason: 'a status:1 envelope is a confirmed save');

    final write = o.writes.single;
    final Map<String, dynamic> sent = jsonDecode(write.body) as Map<String, dynamic>;

    expect(sent['note_id'], 3);
    expect(sent['note'], 'ships tomorrow');
    expect(sent.containsKey('store_id'), isTrue,
        reason: 'the note doors resolve the store from the body (resolveOwnedStore), the sibling '
            'shape the create/delete doors already use');
    expect(sent.containsKey('note_type'), isFalse,
        reason: 'ORD-005: only the text moves; a note_type would be a disclosure, not a correction');
    expect(sent.containsKey('order_id'), isFalse,
        reason: 'the server derives the order from the note; a body order_id is dead weight');
  });

  test('a refused edit arrives as status:0 and returns false, claiming nothing', () async {
    final o = open(
      writeBody: refusal('You do not have permission.'),
    );

    final bool ok = await runWithApi(o.api, () {
      return o.controller.updateOrderNote(noteId: 3, note: 'anything');
    });

    expect(ok, isFalse,
        reason: 'an HTTP-200 {status:0} refusal must be read from the body, not taken as success');
  });

  test('an author refusal (status:0) is likewise a false, not a claimed save', () async {
    final o = open(writeBody: refusal('Permission denied.'));

    final bool ok = await runWithApi(o.api, () {
      return o.controller.updateOrderNote(noteId: 3, note: 'not my note');
    });

    expect(ok, isFalse);
  });
}

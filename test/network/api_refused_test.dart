// WS K. The backend refuses at HTTP 200, so `onSuccess` is where a refusal
// arrives — and 14 closures showed a green success toast for one.
//
// `ApiResponser::error()` on the Laravel side returns 200 with
// `{"status": 0, ...}` by default; 401 has to be passed explicitly and mostly
// is not, because the shipped app force-logs-out on any 401. So the transport
// succeeded and the operation did not, and `Result.fold` cannot tell the
// difference — only the body can.
//
// WHAT `apiRefused` HAS TO GET RIGHT, and why the asymmetry is the whole
// design: it must say YES for every shape the backend really uses to refuse,
// and NO for everything else — including a body with no `status` at all, which
// plenty of this app's endpoints send. Treating absence as a refusal would
// break every one of those screens at once, which is the opposite of the
// compatibility this change exists to preserve.
//
// The refusal values are taken from the backend, not invented: `ApiResponser`
// writes `0`, `FlashSaleController::updateStatus` writes `false`, and a
// JSON-encoded form post can deliver either as a string.

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/network/result.dart';

void main() {
  group('an explicit refusal', () {
    test('the shape ApiResponser::error() really sends', () {
      expect(
        apiRefused(<String, dynamic>{
          'status': 0,
          'message': 'fail',
          'data': {'message': 'Permission denied.'},
        }),
        isTrue,
      );
    });

    test('the boolean shape, which updateStatus sends', () {
      expect(apiRefused(<String, dynamic>{'status': false}), isTrue);
    });

    test('either of those arriving as a string', () {
      expect(apiRefused(<String, dynamic>{'status': '0'}), isTrue);
      expect(apiRefused(<String, dynamic>{'status': 'false'}), isTrue);
      expect(apiRefused(<String, dynamic>{'status': 'Error'}), isTrue);
      expect(apiRefused(<String, dynamic>{'status': 'fail'}), isTrue);
    });
  });

  group('a success is never mistaken for a refusal', () {
    test('the shape ApiResponser::success() sends', () {
      expect(
        apiRefused(<String, dynamic>{'status': 1, 'data': <String, dynamic>{}}),
        isFalse,
      );
    });

    test('and its boolean and string spellings', () {
      expect(apiRefused(<String, dynamic>{'status': true}), isFalse);
      expect(apiRefused(<String, dynamic>{'status': '1'}), isFalse);
      expect(apiRefused(<String, dynamic>{'status': 'success'}), isFalse);
    });
  });

  group('FAILING OPEN is the point, not an oversight', () {
    test('a body with no status at all is NOT a refusal', () {
      expect(
        apiRefused(<String, dynamic>{'data': <String, dynamic>{'id': 7}}),
        isFalse,
        reason: 'Plenty of endpoints send no `status`. Reading absence as a '
            'refusal would break every one of those screens at once, which is '
            'the opposite of what this change is for.',
      );
    });

    test('an explicit null status is not a refusal either', () {
      expect(apiRefused(<String, dynamic>{'status': null}), isFalse);
    });

    test('a non-Map body is not a refusal', () {
      // A list is what Laravel serialises an empty Eloquent collection to, and
      // some endpoints answer with a bare list. There is no status to read.
      expect(apiRefused(<dynamic>[]), isFalse);
      expect(apiRefused('ok'), isFalse);
      expect(apiRefused(null), isFalse);
      expect(apiRefused(42), isFalse);
    });

    test('an unrecognised status value is not a refusal', () {
      // Better to leave a screen behaving exactly as it does today than to
      // start refusing on a value nobody has seen.
      expect(apiRefused(<String, dynamic>{'status': 'pending'}), isFalse);
      expect(apiRefused(<String, dynamic>{'status': 2}), isFalse);
    });
  });

  group('the real envelopes, end to end', () {
    test('a permission denial from the admin API is caught', () {
      // StoreFinanceController::addBalanceApi, verbatim shape.
      expect(
        apiRefused(<String, dynamic>{
          'status': 0,
          'message': 'fail',
          'data': {
            'message':
                'Permission denied. You do not have permission to add balance.',
          },
        }),
        isTrue,
      );
    });

    test('a successful order list is not', () {
      expect(
        apiRefused(<String, dynamic>{
          'status': 1,
          'message': 'success',
          'data': {
            'orders': <dynamic>[],
          },
        }),
        isFalse,
      );
    });
  });

  /// `P04-FL-03` / `J57`. THE ENDPOINT THIS APP USES TO WRITE AN ORDER STATUS DOES NOT SEND
  /// `status` AT ALL, AND THE PREDICATE ABOVE THEREFORE FAILED OPEN ON EVERY ONE OF ITS REFUSALS.
  ///
  /// MEASURED, on repo A's `Api\DashboardController::updateStatus()` -- the handler behind
  /// `API.updateOrderStatusUrl`. All twelve of its `response()->json([...])` exits key the outcome
  /// on **`success`**, and none of them writes a `status` key:
  ///
  ///   HTTP 200  `success: false`  'Validation failed.'                      (a 200! not a 422)
  ///   HTTP 200  `success: false`  'Only a pending order can be cancelled.'
  ///   HTTP 200  `success: false`  'A pending order cannot be returned.'
  ///   HTTP 200  `success: false`  `FulfilmentStateMachine`'s refusal        (owner `H2`/`H4`)
  ///   HTTP 200  `success: false`  `CodSettlementRule`'s refusal             (owner `J57`)
  ///   HTTP 200  `success: true`   'Order already has the requested statuses.'
  ///   HTTP 200  `success: true`   'Order updated successfully.'
  ///   HTTP 403/404/422/500        the four that land in `onFailure` correctly
  ///
  /// So the five HTTP-200 refusals arrive in `onSuccess` and `apiRefused` answered **false** for
  /// each: `OrderController.updateOrderStatus` then set `success = true`, wrote the requested
  /// status onto `orderDetail`, re-fetched the list and showed a GREEN toast. A merchant was told
  /// an order they could not cancel had been cancelled.
  ///
  /// This is strictly worse than a generic failure message, which is what makes it worth a group of
  /// its own: the app did not merely fail to explain the refusal, it reported the opposite outcome.
  /// `order_status_transitions.dart`'s own docblock asserted the protection -- *"answers HTTP 200
  /// with `success: false` ... which `OrderController.updateOrderStatus` already detects
  /// (`apiRefused`)"* -- and it was a comment claiming a guard that did not exist.
  ///
  /// THE ASYMMETRY IS UNCHANGED AND IS WHY THIS IS SAFE: an explicit `success: false` is a
  /// refusal, an explicit `success: true` is not, and a body carrying NEITHER key behaves exactly
  /// as it does today. Nothing starts refusing on absence.
  group('the `success` envelope, which is what the order-status endpoint really sends', () {
    test('the COD evidence refusal -- `J57`, the reason this group exists', () {
      expect(
        apiRefused(<String, dynamic>{
          'success': false,
          'message': 'Record the cash collection before marking this order paid.',
          'data': <String, dynamic>{
            'order_id': 41,
            'product_order_id': '#1041',
            'delivered_status': 1,
            'delivered_status_name': 'Delivered',
            'payment_status': 'Unpaid',
            'updated_at': '2026-12-05T09:00:00.000000Z',
          },
        }),
        isTrue,
        reason: 'A COD order refused the Paid transition must not read as a '
            'success: the app writes the requested status onto the detail '
            'model and toasts green when it does.',
      );
    });

    test('the pending-confirmation refusal -- `J270`', () {
      expect(
        apiRefused(<String, dynamic>{
          'success': false,
          'message': 'This order has a recorded cash collection that is not '
              'yet confirmed, so it cannot be marked paid.',
          'data': <String, dynamic>{'order_id': 41},
        }),
        isTrue,
      );
    });

    test('the fulfilment state machine refusal -- owner `H2`/`H4`', () {
      expect(
        apiRefused(<String, dynamic>{
          'success': false,
          'message': 'This order cannot be moved to that status.',
          'data': <String, dynamic>{'order_id': 41},
        }),
        isTrue,
      );
    });

    test('a validation failure that arrives as HTTP 200, so lands here too', () {
      expect(
        apiRefused(<String, dynamic>{
          'success': false,
          'message': 'Validation failed.',
          'errors': <String, dynamic>{'payment_status': <String>['bad']},
        }),
        isTrue,
      );
    });

    test('and its string spellings, as a form post can deliver them', () {
      expect(apiRefused(<String, dynamic>{'success': 'false'}), isTrue);
      expect(apiRefused(<String, dynamic>{'success': 0}), isTrue);
      expect(apiRefused(<String, dynamic>{'success': '0'}), isTrue);
    });

    test('the success envelope of the SAME endpoint is not a refusal', () {
      expect(
        apiRefused(<String, dynamic>{
          'success': true,
          'message': 'Order updated successfully.',
          'data': <String, dynamic>{
            'order_id': 41,
            'delivered_status': 1,
            'payment_status': 'Paid',
          },
        }),
        isFalse,
      );
    });

    test('including its no-op success, which is a success and not a refusal', () {
      // `Order already has the requested statuses.` -- HTTP 200, `success: true`.
      // Reading this as a refusal would make an idempotent retry look broken.
      expect(
        apiRefused(<String, dynamic>{
          'success': true,
          'message': 'Order already has the requested statuses.',
          'data': <String, dynamic>{'order_id': 41},
        }),
        isFalse,
      );
    });

    test('and its string and numeric spellings', () {
      expect(apiRefused(<String, dynamic>{'success': 'true'}), isFalse);
      expect(apiRefused(<String, dynamic>{'success': 1}), isFalse);
      expect(apiRefused(<String, dynamic>{'success': '1'}), isFalse);
    });

    test('a body with neither key still behaves exactly as it does today', () {
      expect(
        apiRefused(<String, dynamic>{'data': <String, dynamic>{'id': 7}}),
        isFalse,
        reason: 'Failing open on absence is the whole design. Adding a second '
            'key to read must not change that.',
      );
      expect(apiRefused(<String, dynamic>{'success': null}), isFalse);
    });

    test('an unrecognised `success` value is not a refusal either', () {
      expect(apiRefused(<String, dynamic>{'success': 'maybe'}), isFalse);
      expect(apiRefused(<String, dynamic>{'success': 2}), isFalse);
    });

    test('`status` still wins when both are present', () {
      // No endpoint sends both today. If one ever does, `status` is the key
      // `ApiResponser` owns and the one 22 hand-written call sites already read.
      expect(
        apiRefused(<String, dynamic>{'status': 0, 'success': true}),
        isTrue,
      );
    });
  });
}

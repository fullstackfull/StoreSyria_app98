// `INV-008` -- THE CLIENT'S COPY OF THE SHIPMENT VOCABULARY, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// The owner's ruling of 2026-12-05 approves *"proper recorded shipments with an independent shipment
// data model"*, *"order-line quantities and partial fulfilment"*, and asks that order-level
// fulfilment be derived or reconciled *"from authoritative shipment transitions so the two cannot
// silently disagree"*. The server owns every rule: `app/Support/Orders/ShipmentState.php` in repo A
// holds the four states, the four legal single steps, the five derived order-level fulfilments and
// the six reconciliation verdicts, and `OrderShipments` refuses anything else BY NAME inside a
// transaction holding a row lock.
//
// ── SO WHY DOES THE CLIENT HOLD A COPY, AND WHAT IS IT ALLOWED TO DECIDE? ───────────────────────
//
// It decides WHICH CONTROLS TO DRAW, and nothing else. Every control posts, and a refusal is shown
// with the SERVER's own sentence. The reason the screen cannot simply be handed a list of targets is
// the same one `fulfilment_stage_test.dart` records for ORD-008: the `vieworder` payload's added
// keys are ratcheted in repo A
// (`Inv008ShipmentsAreAdditiveForOldClientsContractTest::test_the_added_keys_are_exactly_the_declared_seven`),
// so a `shipment_targets` key would redden a contract gate that exists to keep that payload stable
// for installed clients. Transcribing four adjacency facts here is the cheaper half of that trade,
// and THIS FILE is what stops the transcription drifting.
//
// THE DRIFT RISK IS NAMED RATHER THAN HAND-WAVED. If repo A adds a fifth state, this file keeps
// passing and the app will simply not offer it -- the safe direction, because the server refuses
// what the app should not send and the app under-offers rather than posting a refusal. What it must
// NEVER do is offer a step the server refuses, and `the targets a screen may offer are exactly the
// ones the server permits` measures that exhaustively over the whole 4x4 grid rather than over the
// five pairs this file happens to have thought of.
//
// ── THE OTHER HALF: FAILING CLOSED ──────────────────────────────────────────────────────────────
//
// The shipment tables are DEVELOPMENT AND TEST ONLY until an owner authorises the migration, so an
// app build WILL meet a server that has no shipment tables and one that has them switched off. Both
// answer without the seven keys. An absent payload must therefore read as `unreadable` -- a screen
// that said "fully shipped" because it parsed nothing would stop a merchant packing, which is the
// expensive direction. Every parse case below asserts which way it fails.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_shipment.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// The server's own machine, transcribed from `App\Support\Orders\ShipmentState::TRANSITIONS`:
///
///     draft       => [dispatched, cancelled]
///     dispatched  => [delivered, cancelled]
///     delivered   => []
///     cancelled   => []
///
/// Written as a PREDICATE rather than as the same map again, so a copy-paste of the client's table
/// cannot satisfy it. A DELIVERED parcel is deliberately not cancellable: the goods are with the
/// customer, and undoing that is a RETURN -- a different workflow with an inspection gate of its own
/// (`J40`), which the ruling's *"cancellation, return and exchange consistency"* clause protects.
bool _serverPermits(String from, String to) {
  if (from == 'draft') return to == 'dispatched' || to == 'cancelled';
  if (from == 'dispatched') return to == 'delivered' || to == 'cancelled';

  return false;
}

/// A server-shaped `vieworder` shipment block. The seven keys repo A's `ShipmentPayload::forOrder()`
/// adds, and no others.
Map<String, dynamic> _position({
  String fulfilment = 'partially_shipped',
  int remaining = 2,
  String reconciliation = 'agrees',
  String reconciliationLabel = 'The order status and the recorded shipments agree.',
  List<Map<String, dynamic>>? shipments,
  List<Map<String, dynamic>>? lines,
}) =>
    <String, dynamic>{
      'shipment_fulfilment': fulfilment,
      'shipment_fulfilment_label': 'مشحونة جزئياً',
      'shipment_remaining': remaining,
      'shipment_reconciliation': reconciliation,
      'shipment_reconciliation_label': reconciliationLabel,
      'shipments': shipments ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 7,
              'reference': 'SH-1042-1',
              'carrier': 'Al-Furat Express',
              'tracking_number': 'AF-99881',
              'state': 'dispatched',
              'state_label': 'تمّ الإرسال',
              'warehouse_id': 0,
              'dispatched_at': '2026-12-05 09:10:00',
              'delivered_at': null,
              'cancelled_at': null,
              'notes': null,
              'created_at': '2026-12-05 09:00:00',
              'lines': <Map<String, dynamic>>[
                <String, dynamic>{
                  'line_key': '0',
                  'product_id': 31,
                  'variant_id': 0,
                  'quantity': 1,
                },
              ],
            },
          ],
      'shipment_lines': lines ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'line_key': '0',
              'product_id': 31,
              'variant_id': 0,
              'name': 'Olive oil 1L',
              'ordered': 3,
              'withdrawn': 0,
              'shipped': 1,
              'remaining': 2,
            },
          ],
    };

void main() {
  group('the vocabulary is the server\'s', () {
    test('the four state literals are the server\'s, and there are exactly four', () {
      expect(ShipmentStates.draft, 'draft');
      expect(ShipmentStates.dispatched, 'dispatched');
      expect(ShipmentStates.delivered, 'delivered');
      expect(ShipmentStates.cancelled, 'cancelled');

      // `ShipmentState::RECORDED`, in the server's own order.
      expect(ShipmentStates.recorded,
          <String>['draft', 'dispatched', 'delivered', 'cancelled']);
    });

    test('the departed pair is the server\'s DEPARTED, and a draft parcel has NOT left', () {
      // `ShipmentState::DEPARTED = [DISPATCHED, DELIVERED]`.
      //
      // THIS PAIR IS NOT DECORATION: it is what stops a DRAFT parcel being reported as a
      // divergence. A draft commits its units -- the over-ship bound counts it -- but it has not
      // gone anywhere, so an order whose status has not moved while a packed box sits on a bench
      // AGREES with its parcels. The server's `reconcile()` gained a fourth parameter for exactly
      // this, after the API contract assertion caught the happy path raising a notice.
      expect(ShipmentStates.departed, <String>['dispatched', 'delivered']);

      expect(ShipmentStates.hasLeft('draft'), isFalse);
      expect(ShipmentStates.hasLeft('dispatched'), isTrue);
      expect(ShipmentStates.hasLeft('delivered'), isTrue);
      expect(ShipmentStates.hasLeft('cancelled'), isFalse);
    });

    test('the five order-level fulfilment keys are the server\'s literals', () {
      expect(ShipmentFulfilment.nothingToShip, 'nothing_to_ship');
      expect(ShipmentFulfilment.unshipped, 'unshipped');
      expect(ShipmentFulfilment.partiallyShipped, 'partially_shipped');
      expect(ShipmentFulfilment.fullyShipped, 'fully_shipped');
      expect(ShipmentFulfilment.unreadable, 'unreadable');
      expect(ShipmentFulfilment.all.length, 5);
    });
  });

  group('the targets a screen may offer are exactly the ones the server permits', () {
    test('over the whole 4x4 grid, and not only over the pairs this file thought of', () {
      const List<String> states = ShipmentStates.recorded;
      int permitted = 0;

      for (final from in states) {
        final offered = ShipmentStates.targetsFrom(from);

        for (final to in states) {
          final bool server = _serverPermits(from, to);
          if (server) permitted++;

          expect(
            offered.contains(to),
            server,
            reason: server
                ? 'the app hides $from -> $to, which the server permits: a merchant cannot reach it'
                : 'the app offers $from -> $to, which the server refuses: a round trip spent on a '
                    'refusal, and a control that lies about what is possible',
          );
        }
      }

      // FOUR, counted rather than asserted as a shape -- a predicate that returned false for
      // everything would satisfy every expectation in the loop above.
      //
      // AND THE FIGURE IS WHY THE COUNT IS HERE AT ALL: three comments in this repository said
      // "five legal moves", written from the shape of the table rather than from its cells
      // (`draft` -> dispatched|cancelled, `dispatched` -> delivered|cancelled, two terminals), and
      // this assertion is what refused them. The server quotes no count anywhere, which is the
      // safer habit; all three comments now say four.
      expect(permitted, 4);
    });

    test('a terminal parcel offers nothing, and so does an unrecognised one', () {
      expect(ShipmentStates.targetsFrom('delivered'), isEmpty);
      expect(ShipmentStates.targetsFrom('cancelled'), isEmpty);
      expect(ShipmentStates.targetsFrom(''), isEmpty);
      expect(ShipmentStates.targetsFrom('Draft'), isEmpty);
      expect(ShipmentStates.targetsFrom('in_transit'), isEmpty);
    });

    test('the returned list cannot be mutated by a caller', () {
      // A `List` handed out of a `const` map is a shared object: a screen that sorted it in place
      // would re-order every later reader's controls.
      expect(() => ShipmentStates.targetsFrom('draft').add('delivered'),
          throwsUnsupportedError);
    });
  });

  group('a stored state is read strictly', () {
    test('only the four literals are recognised -- no trimming, no case folding, no coercion', () {
      expect(ShipmentStates.stateOf('draft'), 'draft');
      expect(ShipmentStates.stateOf('delivered'), 'delivered');

      // THE SERVER'S POSTURE, AND THE REASON FOR IT: the only writer of that column stores the four
      // literals, so a value that is not one of them was not written by this product. Guessing which
      // state a human meant is how a workflow invents a state nobody declared -- and the guess would
      // then unlock CONTROLS, which post.
      for (final raw in <Object?>[
        'Draft',
        'DRAFT',
        'draft ',
        ' draft',
        'dispatche',
        '',
        null,
        0,
        1,
        true,
        <String>['draft'],
        <String, String>{'state': 'draft'},
      ]) {
        expect(ShipmentStates.stateOf(raw), '',
            reason: 'the client recognised ${raw.runtimeType} $raw as a shipment state');
      }
    });
  });

  group('the labels are resolved from the key, in the merchant\'s language', () {
    setUpAll(() {
      Get.addTranslations(TranslationService().keys);
    });

    tearDown(() => Get.updateLocale(_en));

    test('every state label differs between the two languages and leaks no key', () {
      for (final state in ShipmentStates.recorded) {
        Get.updateLocale(_en);
        final english = ShipmentStates.labelFor(state);

        Get.updateLocale(_ar);
        final arabic = ShipmentStates.labelFor(state);

        expect(english, isNotEmpty);
        expect(arabic, isNotEmpty);
        expect(english, isNot(arabic),
            reason: '$state renders the same string in both languages, which is what a missing '
                'Arabic entry looks like');

        // GETX RETURNS THE KEY ON A MISS, so an underscore is the signature of a missing entry
        // rather than a translation. The defect `getOrderLabel`'s `default:` records.
        expect(english, isNot(contains('_')));
        expect(arabic, isNot(contains('_')));
      }
    });

    test('an unrecognised state is NAMED, not printed verbatim', () {
      Get.updateLocale(_en);
      expect(ShipmentStates.labelFor('in_transit'), isNot('in_transit'));
      expect(ShipmentStates.labelFor('in_transit'), isNot(contains('_')));

      Get.updateLocale(_ar);
      expect(ShipmentStates.labelFor('in_transit'), isNot(contains('_')));
    });

    test('the three control labels are distinct and bilingual', () {
      Get.updateLocale(_en);
      final english = <String>{
        ShipmentStates.controlLabelFor('dispatched'),
        ShipmentStates.controlLabelFor('delivered'),
        ShipmentStates.controlLabelFor('cancelled'),
      };

      // THREE DISTINCT SENTENCES. Two controls reading the same words is a screen a merchant cannot
      // act on -- and it is what a single shared key would produce.
      expect(english.length, 3);
      for (final label in english) {
        expect(label, isNot(contains('_')));
      }

      Get.updateLocale(_ar);
      final arabic = <String>{
        ShipmentStates.controlLabelFor('dispatched'),
        ShipmentStates.controlLabelFor('delivered'),
        ShipmentStates.controlLabelFor('cancelled'),
      };

      expect(arabic.length, 3);
      expect(arabic.intersection(english), isEmpty,
          reason: 'an Arabic control label is identical to its English one');
    });

    test('"finished" and "cannot be read" are different sentences', () {
      Get.updateLocale(_en);

      final String finished = ShipmentStates.noTargetsReasonFor('delivered');
      final String unreadable = ShipmentStates.noTargetsReasonFor('in_transit');

      expect(ShipmentStates.noTargetsReasonFor('cancelled'), finished);

      // A BLANK CARD WOULD MAKE THEM LOOK LIKE ONE FACT, and they are opposite ones: a delivered
      // parcel genuinely has nowhere to go, while an unreadable stored state is a record nobody can
      // act on and somebody should look at.
      expect(finished, isNot(unreadable));
      expect(finished, isNot(contains('_')));
      expect(unreadable, isNot(contains('_')));
    });

    test('every fulfilment label is bilingual and leaks no key', () {
      for (final fulfilment in ShipmentFulfilment.all) {
        Get.updateLocale(_en);
        final english = ShipmentFulfilment.labelFor(fulfilment);

        Get.updateLocale(_ar);
        final arabic = ShipmentFulfilment.labelFor(fulfilment);

        expect(english, isNot(arabic), reason: '$fulfilment is not translated');
        expect(english, isNot(contains('_')));
        expect(arabic, isNot(contains('_')));
      }
    });
  });

  group('the position parses, and fails CLOSED', () {
    test('the server\'s seven keys parse into the readings the screen draws', () {
      final position = ShipmentPosition.fromJson(_position());

      expect(position.fulfilment, 'partially_shipped');
      expect(position.remaining, 2);
      expect(position.readable, isTrue);
      expect(position.canShipMore, isTrue);
      expect(position.diverges, isFalse);

      expect(position.shipments, hasLength(1));
      expect(position.shipments.single.id, 7);
      expect(position.shipments.single.reference, 'SH-1042-1');
      expect(position.shipments.single.state, 'dispatched');
      expect(position.shipments.single.carrier, 'Al-Furat Express');
      expect(position.shipments.single.trackingNumber, 'AF-99881');
      expect(position.shipments.single.dispatchedAt, '2026-12-05 09:10:00');
      expect(position.shipments.single.deliveredAt, isNull);
      expect(position.shipments.single.hasLeft, isTrue);
      expect(position.shipments.single.targets, <String>['delivered', 'cancelled']);
      expect(position.shipments.single.lines.single.quantity, 1);

      expect(position.lines, hasLength(1));
      expect(position.lines.single.lineKey, '0');
      expect(position.lines.single.ordered, 3);
      expect(position.lines.single.withdrawn, 0);
      expect(position.lines.single.shipped, 1);
      expect(position.lines.single.remaining, 2);
      expect(position.lines.single.name, 'Olive oil 1L');
    });

    test('a payload with NO shipment keys reads unreadable, not "nothing to ship"', () {
      // THE OLD-SERVER AND TABLES-ABSENT CASE, which is not hypothetical: the migration is
      // development-and-test only until an owner authorises it, and a server with the tables
      // switched off answers without these keys.
      //
      // `unreadable` IS THE SAFE DIRECTION. `nothing_to_ship` would tell a merchant their order was
      // finished; `fully_shipped` would stop them packing. The one honest answer is "this could not
      // be read".
      final position = ShipmentPosition.fromJson(<String, dynamic>{'id': 1042});

      expect(position.fulfilment, ShipmentFulfilment.unreadable);
      expect(position.readable, isFalse);
      expect(position.canShipMore, isFalse);
      expect(position.shipments, isEmpty);
      expect(position.lines, isEmpty);
    });

    test('a null payload reads the same way', () {
      expect(ShipmentPosition.fromJson(null).readable, isFalse);
      expect(ShipmentPosition.empty().readable, isFalse);
    });

    test('an unrecognised fulfilment value reads unreadable rather than itself', () {
      final position = ShipmentPosition.fromJson(
          _position(fulfilment: 'half_shipped_ish'));

      expect(position.fulfilment, ShipmentFulfilment.unreadable);
      expect(position.readable, isFalse);
    });

    test('a shipments key that is not a list does not throw', () {
      final body = _position()..['shipments'] = 'none';
      body['shipment_lines'] = <String, dynamic>{'0': 'one'};

      final position = ShipmentPosition.fromJson(body);

      expect(position.shipments, isEmpty);
      expect(position.lines, isEmpty);
      // AND THE REST OF THE READING SURVIVES -- a screen that threw here would show nothing at all.
      expect(position.remaining, 2);
      expect(position.readable, isTrue);
    });

    test('a numeric string survives a re-decoded payload', () {
      // A JSON number arrives as an `int`, a `double` or a numeric STRING depending on the driver
      // and on whether the body has been through a cache.
      final body = _position(remaining: 0);
      body['shipment_remaining'] = '4';
      (body['shipment_lines'] as List).first['ordered'] = '3.0';
      (body['shipment_lines'] as List).first['remaining'] = 2.0;

      final position = ShipmentPosition.fromJson(body);

      expect(position.remaining, 4);
      expect(position.canShipMore, isTrue);
      expect(position.lines.single.remaining, 2);
    });
  });

  group('divergence is the server\'s verdict, reported and never repaired here', () {
    test('`agrees` prints nothing and everything else diverges', () {
      expect(ShipmentPosition.fromJson(_position(reconciliation: 'agrees')).diverges,
          isFalse);

      // THE SERVER'S FIVE NON-AGREEING VERDICTS, by their own literals
      // (`ShipmentState::RECONCILED_*`). Each is a disagreement the server has CLASSIFIED and
      // deliberately not repaired -- nine other doors write `orders.delivered_status`, and what it
      // should mean once parcels exist is an open question for the owner. So the app REPORTS.
      for (final verdict in const <String>[
        'status_claims_dispatch_without_a_shipment',
        'delivered_while_units_remain_unshipped',
        'shipments_recorded_while_the_order_status_has_not_moved',
        'live_shipments_on_a_closed_order',
        'the_shipment_record_could_not_be_read',
      ]) {
        expect(ShipmentPosition.fromJson(_position(reconciliation: verdict)).diverges,
            isTrue,
            reason: '$verdict was not reported as a divergence');
      }
    });

    test('an ABSENT verdict is not a divergence', () {
      // An old server sends no verdict at all. Silence is not a disagreement, and a notice on every
      // order of such an installation is a notice nobody reads by the second week.
      final body = _position()..remove('shipment_reconciliation');

      expect(ShipmentPosition.fromJson(body).diverges, isFalse);
    });

    test('the sentence shown is the SERVER\'s, because its vocabulary is in flight', () {
      final position = ShipmentPosition.fromJson(_position(
        reconciliation: 'live_shipments_on_a_closed_order',
        reconciliationLabel: 'هذا الطلب مُغلق، لكن توجد شحنات عليه ما زالت فعّالة.',
      ));

      expect(position.reconciliationLabel,
          'هذا الطلب مُغلق، لكن توجد شحنات عليه ما زالت فعّالة.');
    });
  });

  group('a line key is the order\'s own key and never an index', () {
    test('string keys that look like numbers stay apart', () {
      // `orders.product_json` is decoded with `json_decode($json, true)`, so a JSON LIST yields
      // '0', '1' and a JSON OBJECT yields whatever keys it holds. `'0'`, `'00'` and `'sku-7'` are
      // three different lines, and an `int` cast would collapse the first two and zero the third --
      // which would attribute a parcel to the wrong product.
      final body = _position(lines: <Map<String, dynamic>>[
        <String, dynamic>{
          'line_key': '0',
          'product_id': 31,
          'variant_id': 0,
          'name': 'A',
          'ordered': 1,
          'withdrawn': 0,
          'shipped': 0,
          'remaining': 1,
        },
        <String, dynamic>{
          'line_key': '00',
          'product_id': 32,
          'variant_id': 0,
          'name': 'B',
          'ordered': 1,
          'withdrawn': 0,
          'shipped': 0,
          'remaining': 1,
        },
        <String, dynamic>{
          'line_key': 'sku-7',
          'product_id': 33,
          'variant_id': 4,
          'name': 'C',
          'ordered': 2,
          'withdrawn': 1,
          'shipped': 0,
          'remaining': 1,
        },
      ]);

      final lines = ShipmentPosition.fromJson(body).lines;

      expect(lines.map((l) => l.lineKey).toList(), <String>['0', '00', 'sku-7']);
      expect(lines.map((l) => l.productId).toList(), <int>[31, 32, 33]);
      expect(lines.last.variantId, 4);
      expect(lines.last.withdrawn, 1);
    });
  });

  group('the record request is the wire body, spelled once', () {
    test('it carries the order id and the units keyed by line key', () {
      final json = ShipmentRecordRequest(
        orderId: 1042,
        units: <String, int>{'0': 2, 'sku-7': 1},
      ).toJson();

      expect(json['order_id'], 1042);
      expect(json['lines'], <String, int>{'0': 2, 'sku-7': 1});
    });

    test('it sends NO store_id', () {
      final json = ShipmentRecordRequest(
        orderId: 1042,
        units: <String, int>{'0': 1},
        reference: 'SH-X',
        carrier: 'C',
        trackingNumber: 'T',
        notes: 'N',
      ).toJson();

      // A TENANT PREDICATE BUILT FROM CALLER-SUPPLIED INPUT IS NOT A TENANT CHECK -- it only
      // compares the caller's own two values, which is the defect class this codebase has produced
      // four separate times. The server derives the store from the ORDER row after the policy has
      // authorised the caller, so a `store_id` here would be at best ignored and at worst read.
      expect(json.containsKey('store_id'), isFalse);
      expect(json.keys.toSet(), <String>{
        'order_id',
        'lines',
        'reference',
        'carrier',
        'tracking_number',
        'notes',
      });
    });

    test('a blank optional field is OMITTED, because absent and empty are different instructions',
        () {
      final json = ShipmentRecordRequest(
        orderId: 1042,
        units: <String, int>{'0': 1},
        reference: '   ',
        carrier: '',
        trackingNumber: null,
      ).toJson();

      // ABSENT means "generate one" for the reference. An empty STRING is a value, and the server's
      // uniqueness check would see two parcels both referenced `''`.
      expect(json.containsKey('reference'), isFalse);
      expect(json.containsKey('carrier'), isFalse);
      expect(json.containsKey('tracking_number'), isFalse);
      expect(json.containsKey('notes'), isFalse);
    });

    test('a value that is given is trimmed', () {
      final json = ShipmentRecordRequest(
        orderId: 1042,
        units: <String, int>{'0': 1},
        reference: '  SH-1042-9  ',
        carrier: ' Al-Furat ',
      ).toJson();

      expect(json['reference'], 'SH-1042-9');
      expect(json['carrier'], 'Al-Furat');
    });

    test('an empty units map is sent as-is rather than suppressed', () {
      // The server refuses it with a sentence that says what to do. Swallowing it in the model would
      // leave a caller with no answer at all -- the SHEET is where an empty parcel is caught, before
      // a request is spent, and that is a judgement about a FORM the server cannot see.
      final json = ShipmentRecordRequest(orderId: 1042, units: <String, int>{}).toJson();

      expect(json['lines'], <String, int>{});
    });
  });
  /// ── THE SERVER'S OWN SENTENCE, AS A FALLBACK AND ONLY AS A FALLBACK ────────────────────────
  ///
  /// `App\Support\Api\ShipmentPayload` sends a `*_label` beside every `*_state` / `*_fulfilment`,
  /// and its header states the rule it follows: the key is the stable machine value, the label is
  /// the display string **in the merchant's own language**. MEASURED in
  /// `OrderStatusContract::localeForRequest()`: "their own language" means `users.language`, the
  /// account's STORED language, falling back to `app()->getLocale()` — it is NOT the phone's
  /// locale, and a merchant changes it on the web, not in this app.
  ///
  /// So "render the label and do not map the enum in the app" would be a REGRESSION here: an
  /// Arabic-speaking merchant whose account language is English would read English labels inside
  /// an Arabic screen. That is exactly the defect `D-30` closed on the plan screen's status row.
  ///
  /// THE OTHER HALF WAS A REAL GAP THOUGH, and these cases are its witnesses: before them,
  /// `shipment_fulfilment_label` was read NOWHERE in `lib/` and the merchant parcel never read
  /// `state_label` at all, so a state this app has not been taught printed the generic
  /// "Not recognised" while the server had already sent a true sentence for it. `ShipmentStates`
  /// is the only vocabulary the app has, and the server's set can grow without it.
  group('a state this app has never heard of', () {
    test('prints the server sentence rather than "not recognised"', () {
      Get.updateLocale(_en);

      final OrderShipment parcel = OrderShipment.fromJson(<String, dynamic>{
        'id': 9,
        'reference': 'SH-2',
        'state': 'held_at_customs',
        'state_label': 'Held at customs',
      });

      // PREMISE: the app really cannot name it — `stateOf` normalises an unknown value away, so
      // the fallback is the only thing that can speak.
      expect(parcel.state, '');
      expect(ShipmentStates.labelFor(parcel.state), isNot('Held at customs'));

      expect(parcel.stateLabel, 'Held at customs');
    });

    test('says "not recognised" when the server sent no sentence either', () {
      Get.updateLocale(_en);

      final OrderShipment parcel = OrderShipment.fromJson(<String, dynamic>{
        'id': 9,
        'reference': 'SH-2',
        'state': 'held_at_customs',
      });

      expect(parcel.stateLabel, ShipmentStates.labelFor(''));
      expect(parcel.stateLabel, isNot(contains('_')),
          reason: 'the machine value reached the merchant');
    });

    /// THE DIRECTION THAT MATTERS MOST. A state the app knows is translated by the app, and the
    /// server's label — resolved from `users.language` — is ignored. The fixture's parcels carry
    /// an Arabic `state_label` deliberately, so this is not hypothetical.
    test('a state the app knows ignores the server label', () {
      Get.updateLocale(_en);

      final OrderShipment parcel = OrderShipment.fromJson(<String, dynamic>{
        'id': 9,
        'reference': 'SH-2',
        'state': 'dispatched',
        'state_label': 'تمّ الإرسال',
      });

      expect(parcel.state, 'dispatched');
      expect(parcel.stateLabel, ShipmentStates.labelFor('dispatched'));
      expect(parcel.stateLabel, isNot('تمّ الإرسال'),
          reason: 'the server resolves its label from `users.language`, so an English account '
              'reading an Arabic phone would get the account language here');
    });

    test('an unknown fulfilment prints the server sentence', () {
      Get.updateLocale(_en);

      final ShipmentPosition position = ShipmentPosition.fromJson(<String, dynamic>{
        'shipment_fulfilment': 'awaiting_customs',
        'shipment_fulfilment_label': 'Awaiting customs clearance',
        'shipment_remaining': 1,
        'shipments': <Map<String, dynamic>>[],
        'shipment_lines': <Map<String, dynamic>>[],
      });

      // THE LOGIC IS UNCHANGED AND ONLY THE SENTENCE MOVES: the position is still `unreadable`
      // and `readable` still answers false, so every path keyed on it still fails closed.
      // `canShipMore` is `remaining > 0` alone — measured, not assumed, and that is why this
      // asserts `readable` rather than the thing a first draft of this comment claimed.
      expect(position.fulfilment, ShipmentFulfilment.unreadable);
      expect(position.readable, isFalse);

      expect(position.fulfilmentLabel, 'Awaiting customs clearance');
    });

    test('a known fulfilment ignores the server sentence', () {
      Get.updateLocale(_en);

      final ShipmentPosition position = ShipmentPosition.fromJson(<String, dynamic>{
        'shipment_fulfilment': 'partially_shipped',
        'shipment_fulfilment_label': 'مشحونة جزئياً',
        'shipment_remaining': 1,
        'shipments': <Map<String, dynamic>>[],
        'shipment_lines': <Map<String, dynamic>>[],
      });

      expect(position.fulfilmentLabel, ShipmentFulfilment.labelFor('partially_shipped'));
      expect(position.fulfilmentLabel, isNot('مشحونة جزئياً'));
    });

    /// FAILING CLOSED IS NOT THE SAME AS NOT KNOWING. A payload carrying none of the seven keys
    /// reads `unreadable`, which the app CAN name, so the fallback must not hijack it.
    test('a payload with no shipment keys keeps the app\'s own unreadable sentence', () {
      Get.updateLocale(_en);

      final ShipmentPosition position = ShipmentPosition.fromJson(<String, dynamic>{'id': 1});

      expect(position.fulfilment, 'unreadable');
      expect(position.fulfilmentLabel, ShipmentFulfilment.labelFor('unreadable'));
    });
  });
}

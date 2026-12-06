// `P02-K12` RESIDUE -- A BODY-BEARING 404 IS NOT A MISSING ENDPOINT, AND THE LATCH READ ONLY THE
// STATUS CODE.
// =================================================================================================
//
// WHAT WAS WRONG, AND IT IS A CLIENT DEFECT RATHER THAN A CONTRACT ONE. The server implements
// `notification/mark-as-read` to answer **404** for an absent or unreadable row -- correct HTTP, and
// what the contract asks for. `NotificationReadState.supportAfterFailure` latched
// `NotificationReadSupport.deviceOnly` for the whole session on `FailureReason.notFound`, derived
// purely from the status code, and its own docblock explains why that looked safe:
//
//     "Laravel matches a route before it runs any middleware, so an unrouted path answers 404 ahead
//      of `custom.auth` -- that is the one answer that distinguishes 'this server has not been
//      widened yet' from 'this server said no'."
//
// True of a ROUTING 404 and false of a HANDLER 404, and the endpoint now has both. So **one stale
// notification id degraded the session**: a merchant tapping a row that had already been deleted
// server-side turned off server-backed read state for every other notification until they restarted
// the app, and nothing told them.
//
// THE DISCRIMINATOR IS THE BODY, AND IT IS THE SAFE SET THAT IS ENUMERATED. A handler answer on this
// API carries the `ApiResponser` envelope -- a recognised `status` or `success` value, which is
// exactly what `apiRefused` already reads. A routing 404 does not: Laravel's own is
// `{"message":"The route ... could not be found."}`, and the other shapes that arrive on a 404 are a
// proxy's HTML page, an empty body, and a JSON array. Hunting for the dangerous spellings would be a
// list short by whichever one nobody thought of -- CLAUDE.md records a census reporting ONE dynamic
// raw-SQL site where there were FIFTEEN for that reason -- so `apiEnvelopePresent` whitelists the
// envelope and **everything else is a routing failure by default**.
//
// WHAT A BODY-BEARING 404 DOES INSTEAD: exactly what a 403 does. The support level is left where it
// was, the optimistic update is rolled back by the caller, and the server's own sentence is shown.
// That is the rule this file's subject already states for a refusal -- *"A refusal is NOT an absence
// and the two must not collapse"* -- now applied to the status code that can be either.

import 'dart:convert';

import 'package:flutter/material.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/translations/en.dart';

Failure<dynamic> classify(String body, {int status = 404}) =>
    NetworkHttps.classifyErrorResponse<dynamic>(http.Response(body, status));

void main() {
  setUpAll(() {
    Get.addTranslations({'en': en});
    Get.locale = const Locale('en', 'US');
    NetworkHttps.onUnauthorized = () async {};
  });

  group('apiEnvelopePresent enumerates the envelope and defaults to absent', () {
    test('a refusal envelope is present, in both spellings and both types', () {
      expect(apiEnvelopePresent(<String, Object?>{'status': 0}), isTrue);
      expect(apiEnvelopePresent(<String, Object?>{'status': '0'}), isTrue);
      expect(apiEnvelopePresent(<String, Object?>{'success': false}), isTrue);
      expect(apiEnvelopePresent(<String, Object?>{'status': 1}), isTrue,
          reason: 'a SUCCESS envelope on an error status is still an envelope: the question is '
              'whether a handler answered, not what it said');
    });

    test('every other shape a 404 arrives in reads as absent', () {
      // Laravel's own routing 404, which is the shape the latch exists for.
      expect(
          apiEnvelopePresent(<String, Object?>{
            'message': 'The route api/admin/notification/mark-as-read could not be found.'
          }),
          isFalse);
      expect(apiEnvelopePresent(<String, Object?>{}), isFalse);
      expect(apiEnvelopePresent(<String, Object?>{'status': null}), isFalse,
          reason: 'an explicit null is no answer, which is `_outcomeOf`\'s rule and must not be '
              'read here as a second vocabulary');
      expect(apiEnvelopePresent(<String, Object?>{'status': 'maybe'}), isFalse,
          reason: 'an unrecognised value is no answer either');
      expect(apiEnvelopePresent(<Object?>[]), isFalse);
      expect(apiEnvelopePresent('<html>404</html>'), isFalse);
      expect(apiEnvelopePresent(null), isFalse);
    });
  });

  group('the classifier reports whether a handler answered', () {
    test('a handler 404 carries the envelope', () {
      final failure = classify(jsonEncode(<String, Object?>{
        'status': 0,
        'message': 'fail',
        'data': <String, Object?>{'message': 'Notification not found.'},
      }));

      expect(failure.reason, FailureReason.notFound);
      expect(failure.carriedApiEnvelope, isTrue);
      expect(failure.message, 'Notification not found.',
          reason: 'the server\'s own sentence is what the merchant should read');
    });

    test('a routing 404 does not', () {
      final failure = classify(jsonEncode(<String, Object?>{
        'message': 'The route api/admin/notification/mark-as-read could not be found.',
      }));

      expect(failure.reason, FailureReason.notFound);
      expect(failure.carriedApiEnvelope, isFalse);
    });

    test('an HTML error page and an empty body do not', () {
      expect(classify('<html><body>404</body></html>').carriedApiEnvelope, isFalse);
      expect(classify('').carriedApiEnvelope, isFalse);
    });

    test('a 403 refusal carries the envelope too, and the flag is not about the status', () {
      final failure = classify(
          jsonEncode(<String, Object?>{'status': 0, 'data': <String, Object?>{'message': 'No.'}}),
          status: 403);

      expect(failure.reason, FailureReason.unauthorized);
      expect(failure.carriedApiEnvelope, isTrue);
    });
  });

  group('the latch fires on a routing 404 and on nothing else', () {
    test('a routing 404 latches deviceOnly', () {
      expect(
        NotificationReadState.supportAfterFailure(
          NotificationReadSupport.unknown,
          FailureReason.notFound,
          carriedApiEnvelope: false,
        ),
        NotificationReadSupport.deviceOnly,
      );
    });

    test('A BODY-BEARING 404 DOES NOT -- this is the defect', () {
      // One stale notification id must not turn the feature off for the session.
      expect(
        NotificationReadState.supportAfterFailure(
          NotificationReadSupport.unknown,
          FailureReason.notFound,
          carriedApiEnvelope: true,
        ),
        NotificationReadSupport.unknown,
      );
    });

    test('a body-bearing 404 does not undo a support level already established', () {
      // The worse half of the same defect: a session that HAD written successfully was dropped
      // back to device-only by one gone row.
      expect(
        NotificationReadState.supportAfterFailure(
          NotificationReadSupport.serverBacked,
          FailureReason.notFound,
          carriedApiEnvelope: true,
        ),
        NotificationReadSupport.serverBacked,
      );
    });

    test('no other reason latches, whether or not a body came with it', () {
      for (final reason in FailureReason.values) {
        if (reason == FailureReason.notFound) continue;

        for (final envelope in <bool>[true, false]) {
          expect(
            NotificationReadState.supportAfterFailure(
              NotificationReadSupport.unknown,
              reason,
              carriedApiEnvelope: envelope,
            ),
            NotificationReadSupport.unknown,
            reason: '$reason with envelope=$envelope must leave the support level alone',
          );
        }
      }
    });

    test('an established support level survives every non-404 failure', () {
      for (final reason in FailureReason.values) {
        if (reason == FailureReason.notFound) continue;

        expect(
          NotificationReadState.supportAfterFailure(
            NotificationReadSupport.serverBacked,
            reason,
            carriedApiEnvelope: false,
          ),
          NotificationReadSupport.serverBacked,
          reason: '$reason must not turn a working feature off',
        );
      }
    });
  });
}

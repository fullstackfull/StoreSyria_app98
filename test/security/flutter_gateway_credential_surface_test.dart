import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// PAYMENT GATEWAY CREDENTIAL CONFIGURATION IS WEB-ONLY — the ratchet that replaces 815 lines of
/// commented-out code.
/// =================================================================================================
///
/// OWNER DECISION `J50` / `I11`, on `P06-07`, verbatim: *"Payment gateway credential configuration
/// remains web-only. Do not revive sensitive Flutter gateway editors under the current
/// authentication model. Remove demonstrably dead commented files only after verifying zero live
/// references. Preserve all approved non-credential Flutter functionality."*
///
/// WHAT WAS REMOVED, AND WHY THIS FILE HAD TO ARRIVE WITH THE REMOVAL. Six files held the COD,
/// Stripe and bank-transfer editors — three screens and their three controllers, **815 lines,
/// 100 per cent commented out, 0 live** (152 + 159 + 169 + 94 + 129 + 112, measured, not quoted).
/// They were deleted under the permission above. But those three screen files were also carrying a
/// ratchet: `screen_state_census_test.dart` classified each one `ScreenKind.dead` and tied that
/// classification to the bytes in both directions, so *"the moment one of them has a live statement
/// this classification fails"*. Deleting the files discharges the row and **removes that guard with
/// it.** A prohibition with nothing asserting it is a prohibition that lasts until the next person
/// who has not read the decision — so the guard is replaced here, aimed at the capability rather
/// than at three filenames, and it is now stronger: it refuses a revival written anywhere, under
/// any name, not just an uncommenting of those three.
///
/// WHY THE PROHIBITION, in one line, so nobody has to go and find the row: this client's Sanctum
/// tokens never expire and every one carries `['*']`, so a gateway secret typed into the phone is a
/// secret held by a credential with no expiry. That is the owner's reason and it is not an
/// engineering preference.
///
/// SAFE SET, NOT DANGEROUS SPELLINGS. A list of forbidden names is always short by the one nobody
/// thought of — `StripeKeyEditor`, a gateway form inside the generic settings screen, a POST added
/// to the existing repository. So the three groups below enumerate what the app IS allowed to have:
/// a fixed set of files in the two payment-settings directories, request verbs that only READ, and
/// exactly one live payment endpoint. Anything else fails by default.
///
/// AND IT ASSERTS THE PRESERVED HALF TOO. *"Preserve all approved non-credential Flutter
/// functionality"* is half the ruling, so the read-only payment-methods list the merchant still has
/// is pinned here as well. A guard that only forbids can be satisfied by deleting the feature.
void main() {
  String code(String path) => codeOnly(File('${packageRoot().path}/$path').readAsStringSync());

  bool isLive(String path) =>
      code(path).replaceAll(RegExp(r'\s'), '').isNotEmpty;

  List<String> dartFilesIn(String dir) {
    final Directory d = Directory('${packageRoot().path}/$dir');
    if (!d.existsSync()) return <String>['<MISSING DIRECTORY: $dir>'];
    final List<String> names = d
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last)
        .where((String n) => n.endsWith('.dart'))
        .toList();
    names.sort();
    return names;
  }

  // ===============================================================================================
  //  1. THE TWO PAYMENT-SETTINGS DIRECTORIES HOLD EXACTLY WHAT THE RULING PERMITS
  // ===============================================================================================

  /// A revived editor has to live somewhere, and this is where both the removed one and any
  /// natural rewrite would go. Spelled as an exact set rather than as "must not contain
  /// cod_screen.dart", so a file called `gateway_keys_screen.dart` fails just as loudly.
  group('the payment-settings directories hold only the read-only surface', () {
    const String screenDir = 'lib/view/screen/setting_screen/payment_setting_screen';
    const String controllerDir =
        'lib/core/controller/setting_controller/payment_setting_controller';

    test('the screen directory is exactly the permitted set', () {
      expect(
        dartFilesIn(screenDir),
        <String>['payment_setting_screen.dart'],
        reason: 'A file arrived in or left the payment-settings SCREEN directory. Owner decision '
            'J50/I11 permits one surface there — the read-only list of active payment methods. '
            'A gateway credential editor, under any filename, is refused: that decision is the '
            "owner's and it was answered no. If a non-credential payment surface is genuinely "
            'wanted here, add it to this set in the same change and say which decision allows it.',
      );
    });

    test('the controller directory is exactly the permitted set', () {
      expect(
        dartFilesIn(controllerDir),
        <String>['payment_setting_controller.dart'],
        reason: 'A file arrived in or left the payment-settings CONTROLLER directory. The three '
            'that used to be here — cod_controller, bank_transfer_controller, stripe_controller — '
            'were 100% commented out and are deleted under J50/I11. See the note at the top of '
            'this file.',
      );
    });

    test('the permitted surface is LIVE, not another commented-out file', () {
      // Both directions. Group 1 would be satisfied by a payment_setting_screen.dart that had
      // itself been commented out, which is how the six files got where they were.
      expect(isLive('$screenDir/payment_setting_screen.dart'), isTrue,
          reason: 'the merchant\'s read-only payment-methods screen has no live statement left, '
              'so the half of J50/I11 that says "preserve all approved non-credential Flutter '
              'functionality" has been lost rather than preserved');
      expect(isLive('$controllerDir/payment_setting_controller.dart'), isTrue,
          reason: 'the payment-settings controller has no live statement left');
    });
  });

  // ===============================================================================================
  //  2. THE PAYMENT-SETTINGS PATH READS AND NEVER WRITES
  // ===============================================================================================

  /// The cheapest revival is not a new screen — it is a `postRequest` added to the repository that
  /// is already there. Verbs are enumerated the safe way round: `getRequest` is the only one
  /// permitted on this path, so a verb this file has never heard of fails too.
  group('nothing on the payment-settings path writes', () {
    const String repository = 'lib/config/repository/payment_setting_repository.dart';
    const String controller =
        'lib/core/controller/setting_controller/payment_setting_controller/payment_setting_controller.dart';

    /// Every `NetworkHttps.<verb>Request(` the file performs, outside comments and strings.
    List<String> verbsIn(String path) => RegExp(r'NetworkHttps\.(\w+)Request\s*\(')
        .allMatches(code(path))
        .map((RegExpMatch m) => m.group(1)!)
        .toList();

    test('PREMISE: the repository really does make a request', () {
      expect(verbsIn(repository), isNotEmpty,
          reason: 'the census found no request at all in the payment-settings repository, so a '
              'clean result below would mean nothing. Either the transport is called through '
              'another name now or this file is reading the wrong path.');
    });

    test('the repository performs reads only', () {
      final List<String> writes =
          verbsIn(repository).where((String v) => v != 'get').toList();

      expect(
        writes,
        isEmpty,
        reason: 'the payment-settings repository performs ${writes.join(', ')} — a WRITE. Owner '
            'decision J50/I11 keeps gateway credential configuration on the web, so this path '
            'reads the active methods and changes nothing. Three commented-out getters for the '
            'COD, bank and Stripe editors used to sit in this file; ruling D-31 deleted them, so '
            'a write here now is a fresh one rather than an uncommenting.',
      );
    });

    test('the controller exposes no write', () {
      final List<String> writes =
          verbsIn(controller).where((String v) => v != 'get').toList();
      expect(writes, isEmpty,
          reason: 'the payment-settings controller performs ${writes.join(', ')}');
    });
  });

  // ===============================================================================================
  //  3. THE API CLASS DECLARES NO LIVE GATEWAY-CREDENTIAL ENDPOINT
  // ===============================================================================================

  /// The last door. `endpoint_call_site_census_test.dart` already proves every request path comes
  /// from an `API.` field and nothing contributes path text of its own, so if the API class holds
  /// no gateway endpoint then no call site can reach one — whatever file it is written in and
  /// whatever it is called. That is why this group is three lines and still covers the general
  /// case.
  group('the endpoint surface has no gateway editor on it', () {
    const String api = 'lib/utils/base_api.dart';

    /// The six the removed editors used. They sat in `base_api.dart` as commented-out
    /// declarations until ruling `D-31` deleted them. `code()` strips comments, so this group
    /// answers about LIVE declarations only — which is the question the ruling asks: a name
    /// nobody can call is not a surface.
    const List<String> gatewayEndpoints = <String>[
      'getCodPaymentUrl',
      'codPaymentUrl',
      'getBankPaymentUrl',
      'bankPaymentUrl',
      'getStripePaymentUrl',
      'stripePaymentUrl',
    ];

    test('PREMISE: the live payment endpoint the merchant still uses is readable here', () {
      // So a pass below cannot come from `codeOnly` having blanked the whole file, or from the
      // path having moved.
      expect(code(api), contains('paymentTypesUrl'),
          reason: 'the one permitted payment endpoint is not live in $api, so either the '
              'read-only payment-methods list has been removed — which J50/I11 forbids — or this '
              'census is not reading the API class any more');
    });

    test('no gateway-credential endpoint is declared live', () {
      final String live = code(api);
      final List<String> revived =
          gatewayEndpoints.where((String name) => live.contains(name)).toList();

      expect(
        revived,
        isEmpty,
        reason: 'these gateway-credential endpoints are declared live in $api: '
            '${revived.join(', ')}. Owner decision J50/I11 keeps gateway credential '
            'configuration web-only, on the stated ground that this client\'s Sanctum tokens '
            'never expire. Reviving the surface is a Phase 06 slice with an independent financial '
            "review attached, and that is the owner's call rather than a code change.",
      );
    });
  });
}

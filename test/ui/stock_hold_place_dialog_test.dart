import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/view/widget/stock_hold_place_dialog.dart';

/// `INV-002` — RESERVING UNITS, AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// The contract with the server is driven in `test/controllers/stock_hold_write_test.dart`; this
/// file is about the surface, because the owner's completion standard for parity is that the app
/// can REACH and USE the functionality — an endpoint and a controller are not parity if a required
/// field is never asked for or the refusal never reaches the screen.
///
/// WHAT EACH CASE EXISTS FOR
///
///   EVERY FIELD THE SERVICE REQUIRES IS ASKED FOR. `StockHolds::place()` refuses an empty
///   reference as `MALFORMED` and a missing date as `NO_EXPIRY`; both come back as sentences about
///   a field, and a form that never asked for the field leaves the merchant with a refusal they
///   cannot act on. Each is asserted by the request NOT being made.
///
///   THE REFUSAL STAYS ON SCREEN WITH THE TYPED VALUES. Ten refusals are possible, every one a
///   permanent fact about this attempt (permission, quota of free units, an expiry past the
///   ceiling). A toast over a closed dialog discards four typed fields to show a sentence that
///   scrolls away.
///
///   THE DATE IS BOUNDED AND THE CLOCK IS INJECTED. A `DateTime.now()` inside the builder makes
///   "tomorrow" depend on when the suite runs — the date-dependent-harness shape that cost this
///   project four false failures on the 1st of a month.
///
///   ARABIC, RIGHT TO LEFT, WITH NO OVERFLOW. `tester.takeException()` is what catches that: a
///   RenderFlex overflow is reported as an exception rather than a failed finder, so a test that
///   only looked for text would pass on a visibly broken dialog.
void main() {
  setUpAll(() => Get.addTranslations({'en': en, 'ar': ar}));
  setUp(() => Get.locale = const Locale('en', 'US'));

  final DateTime fixedToday = DateTime(2026, 6, 15);

  Widget host(Widget Function(BuildContext) build, {TextDirection? direction}) =>
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, _) => MaterialApp(
          home: Directionality(
            textDirection: direction ?? TextDirection.ltr,
            child: Scaffold(body: Builder(builder: build)),
          ),
        ),
      );

  /// Open the dialog and record every submission it makes.
  Future<List<Map<String, Object?>>> open(
    WidgetTester tester, {
    String? refusal,
    TextDirection? direction,
  }) async {
    final List<Map<String, Object?>> submissions = <Map<String, Object?>>[];

    await tester.pumpWidget(host(
      (context) => ElevatedButton(
        onPressed: () => showStockHoldPlaceDialog(
          context: context,
          productName: 'Aleppo Soap',
          today: fixedToday,
          isPlacing: () => false,
          onSubmit: ({
            required int quantity,
            required String holderType,
            required String holderId,
            required String expiresAt,
            String? note,
          }) async {
            submissions.add(<String, Object?>{
              'quantity': quantity,
              'holder_type': holderType,
              'holder_id': holderId,
              'expires_at': expiresAt,
              'note': note,
            });

            return refusal;
          },
        ),
        child: const Text('open'),
      ),
      direction: direction,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    return submissions;
  }

  testWidgets('it asks for the quantity, the reason, the reference and the date', (tester) async {
    await open(tester);

    expect(find.text('How many units'), findsOneWidget);
    expect(find.text('What they are held for'), findsAtLeastNWidgets(1));
    expect(find.text('Reference'), findsOneWidget);
    expect(find.text('Keep it until'), findsOneWidget);
    expect(find.text('Note (optional)'), findsOneWidget);

    // THE PRODUCT IS NAMED. The form is reached from the product, so the merchant has to be able
    // to see which product they are about to promise units of.
    expect(find.text('Aleppo Soap'), findsOneWidget);
  });

  testWidgets('it offers only the two holder types a merchant may place', (tester) async {
    await open(tester);

    expect(find.text('An order waiting to be fulfilled'), findsAtLeastNWidgets(1));

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    expect(find.text('A promise I have made to a customer'), findsAtLeastNWidgets(1));
    expect(
      find.text('A basket'),
      findsNothing,
      reason: '`cart_line` and `unpaid_order` are refused from this door, so offering either '
          'would be a refusal the merchant cannot act on',
    );
  });

  testWidgets('a missing quantity, reference or date never reaches the server', (tester) async {
    final submissions = await open(tester);

    // 1. Nothing typed at all.
    await tester.tap(find.text('Reserve'));
    await tester.pumpAndSettle();

    expect(submissions, isEmpty);
    expect(find.text('Say how many units.'), findsOneWidget);

    // 2. A quantity, but no reference.
    await tester.enterText(find.byType(TextField).first, '3');
    await tester.tap(find.text('Reserve'));
    await tester.pumpAndSettle();

    expect(submissions, isEmpty);
    expect(find.text('Say what the units are being held for.'), findsOneWidget);

    // 3. A reference, but no date — the field the server refuses as `NO_EXPIRY`.
    await tester.enterText(find.byType(TextField).at(1), 'SO-1042');
    await tester.tap(find.text('Reserve'));
    await tester.pumpAndSettle();

    expect(
      submissions,
      isEmpty,
      reason: 'the service answers `NO_EXPIRY` -- "Say when the reservation ends." -- so the form '
          'has to ask for it rather than send a request that cannot succeed',
    );
    expect(find.text('Say when the reservation ends.'), findsOneWidget);
  });

  testWidgets('a complete form sends the date the merchant picked', (tester) async {
    final submissions = await open(tester);

    await tester.enterText(find.byType(TextField).first, '3');
    await tester.enterText(find.byType(TextField).at(1), 'SO-1042');

    // THE CONTENT IS TALLER THAN THE TEST WINDOW, which is exactly why it is scrollable: measured
    // at y=635 in an 800x600 window, so a tap at its centre lands outside the view and silently
    // misses. `ensureVisible` scrolls it in, and the fact that it CAN be scrolled in is itself
    // the property the last case asserts.
    await tester.ensureVisible(find.text('Keep it until'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it until'));
    await tester.pumpAndSettle();

    // The picker opens on the day after the injected clock, which is the shortest reservation the
    // service accepts: it refuses a date that has already passed.
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reserve'));
    await tester.pumpAndSettle();

    expect(submissions, hasLength(1));
    expect(submissions.single['quantity'], 3);
    expect(submissions.single['holder_id'], 'SO-1042');
    expect(submissions.single['holder_type'], StockHolderType.orderFulfilment);
    expect(
      submissions.single['expires_at'],
      '2026-06-16',
      reason: 'date only, ISO, and derived from the INJECTED clock -- a `DateTime.now()` here '
          'would make this assertion a different one every day',
    );
  });

  testWidgets("a refusal stays in the dialog with the server's own words", (tester) async {
    final submissions = await open(
      tester,
      refusal: 'You do not have that many units free to reserve.',
    );

    await tester.enterText(find.byType(TextField).first, '9999');
    await tester.enterText(find.byType(TextField).at(1), 'SO-1042');
    // THE CONTENT IS TALLER THAN THE TEST WINDOW, which is exactly why it is scrollable: measured
    // at y=635 in an 800x600 window, so a tap at its centre lands outside the view and silently
    // misses. `ensureVisible` scrolls it in, and the fact that it CAN be scrolled in is itself
    // the property the last case asserts.
    await tester.ensureVisible(find.text('Keep it until'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it until'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reserve'));
    await tester.pumpAndSettle();

    expect(submissions, hasLength(1));
    expect(
      find.text('You do not have that many units free to reserve.'),
      findsOneWidget,
      reason: "the server's sentence names the thing to change; a paraphrase would be a second "
          'wording of one refusal',
    );
    expect(
      find.text('How many units'),
      findsOneWidget,
      reason: 'the dialog must still be open, with the typed values, for the merchant to correct '
          'the quantity the refusal is about',
    );
    expect(find.text('9999'), findsOneWidget);
  });

  testWidgets('the content scrolls, so the keyboard cannot bury the submit', (tester) async {
    await open(tester);

    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SingleChildScrollView),
      ),
      findsAtLeastNWidgets(1),
      reason: 'AlertDialog does not scroll its content: with the keyboard up, four fields and a '
          'wrapped refusal exceed the space left and the submit goes off the bottom. Measured on '
          "this app's loyalty form at 76px, at the DEFAULT text size.",
    );
  });

  testWidgets('it renders in Arabic, right to left, without overflowing', (tester) async {
    Get.locale = const Locale('ar', 'SA');

    final submissions = await open(
      tester,
      refusal: 'لا تملك هذا العدد من الوحدات المتاحة للحجز.',
      direction: TextDirection.rtl,
    );

    expect(find.text('كم وحدة'), findsOneWidget);
    expect(find.text('المرجع'), findsAtLeastNWidgets(1));
    expect(find.text('احتفظ به حتى'), findsOneWidget);
    expect(find.text('طلب في انتظار التنفيذ'), findsAtLeastNWidgets(1));

    await tester.enterText(find.byType(TextField).first, '2');
    await tester.enterText(find.byType(TextField).at(1), 'SO-7');
    await tester.ensureVisible(find.text('احتفظ به حتى'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('احتفظ به حتى'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('احجز'));
    await tester.pumpAndSettle();

    expect(submissions, hasLength(1));
    expect(find.text('لا تملك هذا العدد من الوحدات المتاحة للحجز.'), findsOneWidget);

    expect(
      tester.takeException(),
      isNull,
      reason: 'a RenderFlex overflow surfaces as an exception, not a failed finder, so a test '
          'that only looked for text would pass on a visibly broken dialog',
    );
  });
}

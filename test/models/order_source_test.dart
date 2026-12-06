import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_source.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';

/// P02-K8 / parity gap G8 — WHICH PATH CREATED THIS ORDER.
///
/// THE GAP, measured in both repositories before anything was written here. The merchant web
/// names the creating path on the order list and on the order detail page; this app did not,
/// although it already RECEIVES the fact. `DashboardController::OrderList` paginates whole
/// `Order` models and hands `$orders->items()` straight to `response()->json`, so every column
/// of the row — `order_source` included — is already on the wire for every order in the list.
/// Nothing in the API had to change for the list; the app simply dropped the key on the floor.
///
/// THE VOCABULARY IS THE SERVER'S, NOT A NEW ONE. `App\Models\Order` declares the sources and one
/// rule for naming them, `Order::orderSourceLabel()`. These tests pin this client's copy of that
/// rule against the server's, value for value.
///
/// **A CORRECTION, 2026-12-06, AND IT IS THE REASON THE RAW ARM NOW EXISTS.** This file said the
/// server declares *"exactly three sources (`pos`, `manual`, `storefront`)"*, and when it was
/// written that was true. Re-measured against `Order::SOURCES` today it declares **SIX**: `phone`
/// and `chat` arrived with `ORD-007` and `import` with `DATA-007`, each with its own merchant-facing
/// wording in `orderSourceLabel()`. So for three real, recorded sources this client answered NULL
/// and **every caller rendered no chip at all** — a merchant looking at an order taken by phone saw
/// the same blank space as on an order that predates the column. The three labels are added below.
///
/// AND THE CLIENT NOW ECHOES AN UNRECOGNISED VALUE RATHER THAN SWALLOWING IT, which is a change of
/// rule and not only of data. The gap above is the argument: three sources were added server-side
/// and this app went silent, with nothing in either repository able to say so. A chip reading `zid`
/// is a worse chip and a much better signal than no chip — somebody files it — whereas silence is
/// indistinguishable from an order with no source. The principle the old assertion stated, *"the
/// client must not name a source its server half does not define"*, is kept: echoing the server's
/// own stored word invents nothing. NULL and BLANK still answer null, because those really are
/// absences.
///
/// THE ABSENCE IS THE POINT. The server's docblock is explicit that there is deliberately no
/// `SOURCE_UNKNOWN`: an order with no source carries NULL, and NULL is the ABSENCE of a record
/// rather than a fourth category — it means the order predates the column. So a legacy order
/// must not be presented as a storefront order, which is the arm the last group here is really
/// pinning. The web's own list card renders the badge only when the label is non-null
/// (`order/partials/kanban-card.blade.php`, the `@if ($ssSource !== null)` arm), and this client
/// matches that rule rather than inventing a "Unknown" chip the web never shows.
void main() {
  setUp(() {
    Get.addTranslations({'en': en, 'ar': ar});
    Get.updateLocale(const Locale('en'));
  });

  tearDown(Get.reset);

  group('every recorded source is named exactly as the server names it', () {
    test('pos', () {
      expect(OrderSource.labelFor('pos'), 'Point of sale');
    });

    test('manual', () {
      expect(OrderSource.labelFor('manual'), 'Entered manually');
    });

    test('storefront', () {
      expect(OrderSource.labelFor('storefront'), 'Storefront');
    });
  });

  group('an unrecorded source is an absence, not a fourth category', () {
    test('null reads as no label at all', () {
      expect(
        OrderSource.labelFor(null),
        isNull,
        reason: 'an order older than the column has no source; naming one would fabricate it',
      );
    });

    test('an empty string reads as no label at all', () {
      expect(OrderSource.labelFor(''), isNull);
    });

    /// CHANGED 2026-12-06, visibly rather than quietly. This asserted `isNull` and the reason it
    /// gave — *"the client must not name a source its server half does not define"* — is still the
    /// rule: the value below is ECHOED, not named. See the header for why swallowing it was the
    /// worse of the two failures.
    test('a value this client does not recognise is echoed, not swallowed', () {
      expect(
        OrderSource.labelFor('marketplace'),
        'marketplace',
        reason: 'the order HAS a recorded source; rendering nothing would make it look like an '
            'order that predates the column, which is how `phone`, `chat` and `import` went '
            'unnamed here for a fortnight',
      );
    });

    test('an echoed value is trimmed, and surrounding whitespace is not a source', () {
      expect(OrderSource.labelFor('  marketplace  '), 'marketplace');
      expect(OrderSource.labelFor('   '), isNull,
          reason: 'whitespace is a blank, and a blank is an absence');
    });

    /// THE THREE THAT WERE MISSING. Their absence is the defect this slice found.
    test('phone', () => expect(OrderSource.labelFor('phone'), 'Taken by phone'));
    test('chat', () => expect(OrderSource.labelFor('chat'), 'Taken in chat'));
    test('import', () => expect(OrderSource.labelFor('import'), 'Imported history'));

    test('all names the server\'s whole vocabulary, in the server\'s order', () {
      // `OrderSource.all` is exposed so a future filter in this app offers the same set. It was
      // three long while the server's was six, so a filter built on it would have hidden half the
      // merchant's orders.
      expect(OrderSource.all,
          <String>['pos', 'manual', 'phone', 'chat', 'storefront', 'import']);
    });
  });

  /// THE ARABIC IS LIFTED FROM THE SERVER'S CATALOGUE, not invented here: the three values below
  /// are what `resources/lang/ar.json` resolves for the server's own three English phrases, so a
  /// merchant reading the web panel in Arabic and the app in Arabic sees one vocabulary.
  group('Arabic renders the server catalogue, not a transliteration', () {
    setUp(() => Get.updateLocale(const Locale('ar')));

    test('pos', () => expect(OrderSource.labelFor('pos'), 'نقطة البيع'));
    test('manual', () => expect(OrderSource.labelFor('manual'), 'مُدخَل يدوياً'));
    test('storefront', () => expect(OrderSource.labelFor('storefront'), 'واجهة المتجر'));

    test('phone', () => expect(OrderSource.labelFor('phone'), 'مأخوذ بالهاتف'));
    test('chat', () => expect(OrderSource.labelFor('chat'), 'مأخوذ بالمحادثة'));
    test('import', () => expect(OrderSource.labelFor('import'), 'سجلّ مستورد'));

    test('an unrecorded source is still an absence in Arabic', () {
      expect(OrderSource.labelFor(null), isNull);
    });
  });
}

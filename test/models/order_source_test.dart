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
/// THE VOCABULARY IS THE SERVER'S, NOT A NEW ONE. `App\Models\Order` declares exactly three
/// sources (`pos`, `manual`, `storefront`) and one rule for naming them,
/// `Order::orderSourceLabel()`, whose `default:` arm returns NULL. These tests pin this client's
/// copy of that rule against the server's, value for value.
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

  group('the three recorded sources are named exactly as the server names them', () {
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

    test('a value the server does not define reads as no label at all', () {
      expect(
        OrderSource.labelFor('marketplace'),
        isNull,
        reason: 'the client must not name a source its server half does not define',
      );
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

    test('an unrecorded source is still an absence in Arabic', () {
      expect(OrderSource.labelFor(null), isNull);
    });
  });
}

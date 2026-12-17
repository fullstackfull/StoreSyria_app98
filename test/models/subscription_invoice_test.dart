// `SAAS-001` -- THE CLIENT'S COPY OF THE SUBSCRIPTION INVOICES, MEASURED AGAINST THE SERVER'S SHAPE.
// =================================================================================================
//
// The server's `SubscriptionInvoices` repository owns the document: the owner predicate, the exact
// two-place money figures, the issuer identity. This file stops the client's reader of that payload
// from drifting from the server's shape.
//
// WHAT THE CLIENT DECIDES: how to display. It computes NO money -- an invoice is a statement, and the
// server sends each figure as a two-place string which the client keeps as a string and never
// re-parses to a float. FAILING CLOSED is pinned: an unreadable payload yields a list that is
// `readable == false` and carries no invoices, distinct from a real, readable empty list.

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/subscription_invoice.dart';

/// A representative list payload as the admin-API door emits it: one invoice with a discount.
Map<String, dynamic> _listData() => <String, dynamic>{
      'invoices': <dynamic>[
        <String, dynamic>{
          'number': 'SS-2026-000002',
          'plan_name': 'Pro',
          'plan_duration': 'Month',
          'currency_code': 'USD',
          'gross_amount': '150.00',
          'discount_amount': '25.00',
          'net_amount': '125.00',
          'coupon_code': 'WELCOME',
          'period_start': '2026-03-01',
          'period_end': '2026-04-01',
          'payment_type': 'stripe',
          'payment_status': 'succeeded',
          'issued_at': '2026-03-01 10:00:00',
        },
      ],
      'total': 1,
    };

/// The single-invoice payload: the summary plus the full-row extras the list omits.
Map<String, dynamic> _fullData() => <String, dynamic>{
      'number': 'SS-2026-000002',
      'plan_name': 'Pro',
      'plan_duration': 'Month',
      'currency_code': 'USD',
      'gross_amount': '150.00',
      'discount_amount': '0.00',
      'net_amount': '150.00',
      'coupon_code': '',
      'period_start': '2026-03-01',
      'period_end': '2026-04-01',
      'payment_type': 'stripe',
      'payment_status': 'succeeded',
      'issued_at': '2026-03-01 10:00:00',
      'plan_id': 7,
      'merchant_name': 'Merchant',
      'merchant_email': 'm@example.test',
      'issuer_name': 'Store Syria',
      'issuer_detail': 'Damascus',
      'tax_note': 'No tax applied.',
    };

void main() {
  group('SubscriptionInvoiceList.fromData', () {
    test('reads the invoices and total', () {
      final list = SubscriptionInvoiceList.fromData(_listData());

      expect(list.readable, isTrue);
      expect(list.total, 1);
      expect(list.invoices.length, 1);
      expect(list.isEmpty, isFalse);

      final row = list.invoices.single;
      expect(row.number, 'SS-2026-000002');
      expect(row.planName, 'Pro');
    });

    test('money stays an exact two-place string and is never re-parsed to a float', () {
      final row = SubscriptionInvoiceList.fromData(_listData()).invoices.single;

      // Kept verbatim as the server quoted them.
      expect(row.grossAmount, '150.00');
      expect(row.discountAmount, '25.00');
      expect(row.netAmount, '125.00');
      expect(row.currencyCode, 'USD');
      // They are strings, not num.
      expect(row.grossAmount, isA<String>());
    });

    test('a discount and a coupon are flagged', () {
      final row = SubscriptionInvoiceList.fromData(_listData()).invoices.single;

      expect(row.hasDiscount, isTrue);
      expect(row.hasCoupon, isTrue);
      expect(row.couponCode, 'WELCOME');
    });

    test('a zero discount and an empty coupon are not flagged', () {
      final row = SubscriptionInvoice.fromJson(_fullData());

      expect(row.hasDiscount, isFalse, reason: '0.00 is not a discount');
      expect(row.hasCoupon, isFalse, reason: 'an empty code is not a coupon');
    });

    test('a list row carries empty full-row extras', () {
      final row = SubscriptionInvoiceList.fromData(_listData()).invoices.single;

      // The list door does not send these; the reader defaults them rather than throwing.
      expect(row.issuerName, isEmpty);
      expect(row.merchantEmail, isEmpty);
      expect(row.taxNote, isEmpty);
      expect(row.planId, isNull);
    });
  });

  group('SubscriptionInvoice.fromJson (full row)', () {
    test('reads the issuer identity, merchant snapshot and tax note the list omits', () {
      final invoice = SubscriptionInvoice.fromJson(_fullData());

      expect(invoice.number, 'SS-2026-000002');
      expect(invoice.planId, 7);
      expect(invoice.merchantName, 'Merchant');
      expect(invoice.merchantEmail, 'm@example.test');
      expect(invoice.issuerName, 'Store Syria');
      expect(invoice.issuerDetail, 'Damascus');
      expect(invoice.taxNote, 'No tax applied.');
    });
  });

  group('fail-closed', () {
    test('a null payload is an unreadable list, not a real empty one', () {
      final list = SubscriptionInvoiceList.fromData(null);

      expect(list.readable, isFalse);
      expect(list.invoices, isEmpty);
      expect(list.total, 0);
      expect(list.isEmpty, isFalse, reason: 'unreadable is NOT a readable empty list');
    });

    test('a readable payload with no invoices is a real empty list', () {
      final list = SubscriptionInvoiceList.fromData(<String, dynamic>{'invoices': <dynamic>[], 'total': 0});

      expect(list.readable, isTrue);
      expect(list.invoices, isEmpty);
      expect(list.isEmpty, isTrue);
    });

    test('empty() is unreadable and carries nothing', () {
      final list = SubscriptionInvoiceList.empty();

      expect(list.readable, isFalse);
      expect(list.invoices, isEmpty);
      expect(list.total, 0);
    });
  });

  group('string coercion', () {
    test('numeric json values coerce to strings without throwing', () {
      final invoice = SubscriptionInvoice.fromJson(<String, dynamic>{
        'number': 'SS-2026-000003',
        'gross_amount': 100, // an int, not a string
        'net_amount': 100,
        'plan_id': '7', // a string where an int is expected
      });

      expect(invoice.grossAmount, '100');
      expect(invoice.netAmount, '100');
      expect(invoice.planId, 7);
    });
  });
}

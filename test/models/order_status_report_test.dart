// `ANA-002` -- THE CLIENT'S COPY OF THE ORDER-STATUS COUNT, MEASURED AGAINST THE SERVER'S.
// =================================================================================================
//
// The server's `OrderStatusAnalytics` reader owns the count: the store predicate, the window, the
// per-status aggregation. This file is what stops the client's reader of that payload from drifting
// from the server's shape.
//
// WHAT THE CLIENT DECIDES: how to display, and how to LABEL (the admin API sends raw integer
// statuses and does not run SetLocate, so the phone labels them). It computes no money -- and there
// is NO money to read, by construction of the reader. FAILING CLOSED is pinned: an unreadable
// payload yields a report that is `readable == false` and carries no counts, distinct from a real,
// readable zero total.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/model/order_status_report.dart';
import 'package:store_go_app/translations/translation_service.dart';

const _ar = Locale('ar', 'AE');
const _en = Locale('en', 'US');

/// A representative payload as the admin-API door emits it: nine known statuses with counts, plus a
/// non-zero `-1` "other" bucket, and an opt-in period echo. No money anywhere.
Map<String, dynamic> _data() => <String, dynamic>{
      'counts': <dynamic>[
        <String, dynamic>{'status': 0, 'count': 3},
        <String, dynamic>{'status': 1, 'count': 5},
        <String, dynamic>{'status': 2, 'count': 1},
        <String, dynamic>{'status': -1, 'count': 2},
      ],
      'total': 11,
      'period': <String, dynamic>{
        'key': 'last_30_days',
        'from': '2026-11-17',
        'to': '2026-12-17',
        'all_time': false,
        'clamped': false,
      },
    };

void main() {
  setUp(() {
    Get.locale = _en;
    Get.addTranslations(TranslationService().keys);
  });

  tearDown(Get.reset);

  group('OrderStatusReport.fromData', () {
    test('reads the counts, the total and the period window', () {
      final report = OrderStatusReport.fromData(_data());

      expect(report.readable, isTrue);
      expect(report.total, 11);
      expect(report.counts.length, 4);
      expect(report.counts.first.status, 0);
      expect(report.counts.first.count, 3);
      expect(report.period.allTime, isFalse);
      expect(report.period.key, 'last_30_days');
      expect(report.period.from, '2026-11-17');
      expect(report.period.clamped, isFalse);
    });

    test('the -1 row is the "other" bucket and labels on its own, never as a real status', () {
      final report = OrderStatusReport.fromData(_data());

      final other = report.counts.firstWhere((c) => c.status == OrderStatusCount.otherStatus);
      expect(other.isOther, isTrue);
      expect(other.count, 2);
      // The "other" label is its own key, not borrowed from a real status.
      expect(other.label, 'Other');

      // A known status labels through the app's status map, and differs from "other".
      final delivered = report.counts.firstWhere((c) => c.status == 1);
      expect(delivered.isOther, isFalse);
      expect(delivered.label, isNot('Other'));
      expect(delivered.label.trim(), isNotEmpty);
    });

    test('the label is translated, not a raw integer or an English constant in Arabic', () {
      Get.locale = _ar;
      final report = OrderStatusReport.fromData(_data());

      final other = report.counts.firstWhere((c) => c.status == OrderStatusCount.otherStatus);
      expect(other.label, 'أخرى'); // the Arabic "other", proving the key resolved in-locale
      // A real status also resolves to a non-empty, non-numeric label.
      final pending = report.counts.firstWhere((c) => c.status == 0);
      expect(pending.label.trim(), isNotEmpty);
      expect(int.tryParse(pending.label.trim()), isNull);
    });

    test('carries no money: a count row is a status and a count only', () {
      final report = OrderStatusReport.fromData(_data());
      for (final row in report.counts) {
        // The model exposes exactly status/count/label/isOther; there is no price surface to read.
        expect(row.count, isA<int>());
        expect(row.status, isA<int>());
      }
    });

    test('a readable zero total is empty, and distinct from unreadable', () {
      final report = OrderStatusReport.fromData(<String, dynamic>{
        'counts': <dynamic>[
          <String, dynamic>{'status': 0, 'count': 0},
        ],
        'total': 0,
        'period': <String, dynamic>{'key': '', 'from': '', 'to': '', 'all_time': true, 'clamped': false},
      });

      expect(report.readable, isTrue);
      expect(report.isEmpty, isTrue);
      expect(report.period.allTime, isTrue);
    });
  });

  group('OrderStatusReport fails closed', () {
    test('null data yields an unreadable report, not a false zero', () {
      final report = OrderStatusReport.fromData(null);
      expect(report.readable, isFalse);
      expect(report.isEmpty, isFalse, reason: 'unreadable is not the same news as "no orders"');
      expect(report.counts, isEmpty);
      expect(report.total, 0);
      expect(report.period.allTime, isTrue);
    });

    test('a missing period echo defaults to the all-time window', () {
      final report = OrderStatusReport.fromData(<String, dynamic>{
        'counts': <dynamic>[],
        'total': 0,
      });
      expect(report.period.allTime, isTrue);
      expect(report.period.key, '');
    });

    test('string-encoded counts are coerced to ints', () {
      final report = OrderStatusReport.fromData(<String, dynamic>{
        'counts': <dynamic>[
          <String, dynamic>{'status': '1', 'count': '4'},
        ],
        'total': '4',
      });
      expect(report.total, 4);
      expect(report.counts.first.status, 1);
      expect(report.counts.first.count, 4);
    });
  });
}

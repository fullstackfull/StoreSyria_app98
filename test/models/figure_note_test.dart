import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/dashboard_model.dart';
import 'package:store_go_app/core/model/figure_note.dart';

/// `P05-MKT-ANA`(f), CLIENT HALF — THE PARSE THAT MAY NOT THROW ON THE FIRST SCREEN AFTER LOGIN.
/// =================================================================================================
///
/// `DashboardData.fromJson` runs on the merchant's dashboard, so a `TypeError` in it is a BLANK
/// DASHBOARD rather than a missing caption — and this app cannot be redeployed alongside the server,
/// so it must survive a payload written by a server older or newer than itself. Repo A's
/// `App\Support\Api\DashboardFigureNotes` records the measurement that makes this concrete: the
/// figures beside these notes are declared `int?` and assigned straight out of `dynamic` with NO type
/// check, so the whole design rests on `figure_notes` being an additive SIBLING key.
///
/// Three properties are asserted here, each with its own failure mode:
///
///   1. **An absent key is an empty map, not a null one.** That is what makes an older backend
///      render every tile exactly as before, with no version check anywhere in the client.
///   2. **A malformed note is dropped, never coerced.** A half-parsed note would print an empty
///      definition beside a real number, which is worse than printing none.
///   3. **A malformed `authoritative` reads as `true`.** This looks like the permissive default and
///      is the conservative one: `false` means "a blocking caveat applies", and inventing that from
///      a bad field would mark a correct figure as untrustworthy in front of a merchant.
///
/// EVERY PAYLOAD IS ROUND-TRIPPED THROUGH `jsonDecode`, for the reason the announcement model's test
/// gives: that is what decides whether `1` arrives as `int` and `true` as `bool`. A hand-written map
/// would let this pass against types the network never produces.
void main() {
  dynamic decoded(Object? payload) => jsonDecode(jsonEncode(payload));

  Map<String, Object?> note({
    Object? period = 'all time',
    Object? basis = 'counts orders placed',
    Object? caveats = const <Object?>[],
    Object? authoritative = true,
  }) =>
      <String, Object?>{
        'period': period,
        'basis': basis,
        'caveats': caveats,
        'authoritative': authoritative,
      };

  group('one note', () {
    test('the four fields arrive as the server sent them', () {
      final FigureNote? parsed = FigureNote.fromJson(decoded(note(
        period: 'the last 7 days',
        basis: 'counts orders per day',
        caveats: <Object?>['excludes cancelled orders'],
        authoritative: false,
      )));

      expect(parsed, isNotNull);
      expect(parsed!.period, 'the last 7 days');
      expect(parsed.basis, 'counts orders per day');
      expect(parsed.caveats, <String>['excludes cancelled orders']);
      expect(parsed.authoritative, isFalse);
    });

    /// NOT an empty note. The caller needs to tell "the server described this figure blankly" from
    /// "the server sent nothing", and only `null` carries the second.
    test('a note that is not an object is null, not a blank note', () {
      for (final Object? shape in <Object?>[
        'all time',
        42,
        true,
        <Object?>['all time'],
        null,
      ]) {
        expect(FigureNote.fromJson(decoded(shape)), isNull,
            reason: 'a $shape is not a note and must not be coerced into one');
      }
    });

    test('a non-string field reads as empty rather than throwing', () {
      final FigureNote? parsed = FigureNote.fromJson(decoded(note(
        period: 7,
        basis: <String, Object?>{'nested': 'object'},
      )));

      expect(parsed, isNotNull);
      expect(parsed!.period, '');
      expect(parsed.basis, '');
      expect(parsed.hasPeriod, isFalse);
      expect(parsed.hasBasis, isFalse);
    });

    test('caveats that is not a list is the empty list, never null', () {
      for (final Object? shape in <Object?>[
        null,
        'excludes cancelled orders',
        <String, Object?>{'0': 'excludes cancelled orders'},
        5,
      ]) {
        final FigureNote? parsed =
            FigureNote.fromJson(decoded(note(caveats: shape)));

        expect(parsed, isNotNull);
        expect(parsed!.caveats, isEmpty,
            reason: 'a $shape is not a caveat list');
        expect(parsed.hasCaveats, isFalse);
      }
    });

    test('a non-string entry inside caveats is dropped and the rest survive', () {
      final FigureNote? parsed = FigureNote.fromJson(decoded(note(
        caveats: <Object?>['real sentence', 7, null, '', 'second sentence'],
      )));

      expect(parsed!.caveats, <String>['real sentence', 'second sentence']);
    });

    /// THE DEFAULT THAT LOOKS WRONG AND IS RIGHT. See the group docblock.
    test('a malformed authoritative flag reads as true', () {
      for (final Object? shape in <Object?>[null, 'false', 0, 1, <Object?>[]]) {
        final FigureNote? parsed =
            FigureNote.fromJson(decoded(note(authoritative: shape)));

        expect(parsed!.authoritative, isTrue,
            reason: 'a $shape must not be read as "a blocking caveat applies"');
      }
    });

    test('authoritative false is honoured when the server really says so', () {
      final FigureNote? parsed =
          FigureNote.fromJson(decoded(note(authoritative: false)));

      expect(parsed!.authoritative, isFalse);
    });

    test('emptiness is about what there is to SAY, and the flag counts alone', () {
      expect(FigureNote.none.isEmpty, isTrue);
      expect(
        FigureNote.fromJson(decoded(note(
          period: '',
          basis: '',
          caveats: const <Object?>[],
          authoritative: false,
        )))!
            .isEmpty,
        isFalse,
        reason: 'a flagged figure is worth an affordance even with no sentences',
      );
      expect(
        FigureNote.fromJson(decoded(note(period: '', basis: 'counts orders')))!
            .isEmpty,
        isFalse,
      );
    });
  });

  group('the whole figure_notes object', () {
    test('every described figure is keyed by its own payload key', () {
      final Map<String, FigureNote> notes = FigureNote.mapFromJson(decoded(
        <String, Object?>{
          'products': note(period: 'as it stands now'),
          'sales': note(period: 'all time'),
          'order': note(period: 'all time'),
          'orderchart': note(period: 'the last 7 days'),
          'visitorchart': note(period: 'the last 15 days'),
        },
      ));

      expect(notes.keys.toSet(), <String>{
        'products',
        'sales',
        'order',
        'orderchart',
        'visitorchart',
      });
      expect(notes['visitorchart']!.period, 'the last 15 days');
    });

    test('an unparseable entry is dropped and its siblings survive', () {
      final Map<String, FigureNote> notes = FigureNote.mapFromJson(decoded(
        <String, Object?>{
          'products': note(period: 'as it stands now'),
          'sales': 'not a note at all',
          'order': <Object?>['also not a note'],
        },
      ));

      expect(notes.keys, <String>['products']);
      expect(notes['products']!.period, 'as it stands now');
    });

    test('anything that is not an object is the empty map', () {
      for (final Object? shape in <Object?>[null, 'notes', 5, <Object?>[]]) {
        expect(FigureNote.mapFromJson(decoded(shape)), isEmpty);
      }
    });
  });

  group('the dashboard payload carrying them', () {
    /// THE COMPATIBILITY ASSERTION. An older backend sends no `figure_notes`, and every tile must
    /// render what it rendered before — which is what `noteFor` answering `FigureNote.none` buys.
    test('a payload with no figure_notes leaves the figures untouched', () {
      final DashboardData data = DashboardData.fromJson(decoded(
        <String, Object?>{'products': 12, 'sales': 7, 'order': 19},
      ));

      expect(data.products, 12);
      expect(data.sales, 7);
      expect(data.order, 19);
      expect(data.figureNotes, isEmpty);
      expect(data.noteFor('products'), same(FigureNote.none));
      expect(data.noteFor('products').isEmpty, isTrue);
    });

    test('the notes parse beside figures that keep their scalar shape', () {
      final DashboardData data = DashboardData.fromJson(decoded(
        <String, Object?>{
          'products': 12,
          'sales': 7,
          'order': 19,
          'figure_notes': <String, Object?>{
            'products': note(period: 'as it stands now', basis: 'counts products'),
            'sales': note(period: 'all time', basis: 'counts delivered orders'),
          },
        },
      ));

      // The figures are STILL bare ints. If a future server folded the note into the figure this
      // assertion is the one that says so, rather than the merchant's blank dashboard.
      expect(data.products, 12);
      expect(data.sales, 7);
      expect(data.order, 19);

      expect(data.noteFor('products').period, 'as it stands now');
      expect(data.noteFor('sales').basis, 'counts delivered orders');
      // A figure the server described nothing about still answers, and answers emptily.
      expect(data.noteFor('order').isEmpty, isTrue);
    });

    test('a figure_notes of the wrong shape does not break the dashboard', () {
      for (final Object? shape in <Object?>['notes', 5, <Object?>[], null]) {
        final DashboardData data = DashboardData.fromJson(decoded(
          <String, Object?>{'products': 12, 'figure_notes': shape},
        ));

        expect(data.products, 12,
            reason: 'the figures must survive a malformed sibling key');
        expect(data.figureNotes, isEmpty);
      }
    });

    test('the notes round-trip back out through toJson', () {
      final DashboardData data = DashboardData.fromJson(decoded(
        <String, Object?>{
          'products': 12,
          'figure_notes': <String, Object?>{
            'products': note(caveats: <Object?>['excludes drafts']),
          },
        },
      ));

      final Map<String, dynamic> out = data.toJson();
      expect(out['figure_notes'], isA<Map<String, dynamic>>());
      expect(
        (out['figure_notes'] as Map<String, dynamic>)['products'],
        <String, dynamic>{
          'period': 'all time',
          'basis': 'counts orders placed',
          'caveats': <String>['excludes drafts'],
          'authoritative': true,
        },
      );
    });

    test('toJson omits the key entirely when there are no notes', () {
      final DashboardData data = DashboardData.fromJson(
        decoded(<String, Object?>{'products': 12}),
      );

      expect(data.toJson().containsKey('figure_notes'), isFalse);
    });
  });
}

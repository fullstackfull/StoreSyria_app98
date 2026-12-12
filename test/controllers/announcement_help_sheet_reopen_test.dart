import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/core/controller/support_controller/announcement_controller.dart';
import 'package:store_go_app/core/model/announcement_model.dart';

/// SUPPORT-002 — THE SECOND OPEN OF THE HELP SHEET MUST NOT THROW.
/// ===========================================================================
///
/// `AnnouncementController.getHelp` clears `helpArticles` FIRST and repopulates
/// it with `helpArticles.value = topics.articles`. That ordering is deliberate
/// and documented on the method: a sheet opened from a second screen while the
/// previous screen's articles are still listed would show the wrong screen's
/// help for as long as the request takes.
///
/// It also creates a failure mode that the FIRST open cannot reveal. The clear
/// runs against whatever list the PREVIOUS open assigned, so a fixed-length or
/// unmodifiable list reaching that field is invisible until the sheet is opened
/// a second time — and then it throws `UnsupportedError` from inside a `Future`,
/// which in this app surfaces as a sheet that simply never fills.
///
/// -----------------------------------------------------------------------------
/// WHY THE HAZARD IS REAL, AND NOT A HYPOTHETICAL ABOUT GETX.
///
/// GetX is asymmetric here, and the asymmetry is the entire point:
///
///   * `<HelpArticle>[].obs` → `RxList([List<E> initial])` → `_value =
///     List.from(initial)`. The CONSTRUCTOR copies, so the field starts
///     growable no matter what it was built from.
///   * `helpArticles.value = topics.articles` → `RxObjectMixin.set value` →
///     `_value = val`. The SETTER does not copy. It rebinds the backing list by
///     reference (get-4.7.3, `rx_impl.dart:98`).
///
/// So the mutability of this field is decided entirely by whatever the model
/// factory returned, and `RxList` itself ships `RxList.empty()`,
/// `RxList.filled()` — both defaulting to `growable: false` — and
/// `RxList.unmodifiable()`. The hazard is one keystroke away in the API.
///
/// `announcement_model.dart` closes it on purpose, and says so at both sites:
/// `HelpTopics.articles` and `AnnouncementModel.announcements` are built with a
/// plain `.toList()`, whose `growable` argument defaults to true. This file
/// pins that promise against the real `clear()` that depends on it, because the
/// promise is a comment and the comment cannot fail.
///
/// -----------------------------------------------------------------------------
/// THE PREMISE GROUP IS LOAD-BEARING, NOT CEREMONY.
///
/// Every assertion below is vacuous if the `RxList` setter ever starts copying
/// its argument — the clears would then always succeed and this file would pass
/// for the wrong reason, permanently and invisibly. So the premise group asserts
/// the copy does NOT happen, and that a fixed-length source really does throw.
/// If a GetX upgrade changes that, the premise reddens and says the hazard class
/// moved, instead of quietly turning this file into a free pass.
void main() {
  dynamic decoded(Object? payload) => jsonDecode(jsonEncode(payload));

  Map<String, Object?> article({String id = 'orders-refund'}) => {
        'id': id,
        'title': 'How refunds work',
        'summary': 'What a refund does to stock and to the invoice.',
        'url': 'https://docs.example.test/$id',
        'locale': 'ar',
        'is_fallback': false,
      };

  dynamic helpPayload({List<Object?>? articles}) => decoded({
        'status': 1,
        'message': 'help',
        'data': {
          'locale': 'ar',
          'surface': 'orders',
          'known': true,
          'articles': articles ?? [article()],
        },
      });

  dynamic announcementPayload() => decoded({
        'status': 1,
        'message': 'announcements',
        'data': {
          'locale': 'ar',
          'live_count': 1,
          'announcements': [
            {
              'id': 7,
              'title': 'Scheduled maintenance tonight',
              'body': 'The panel will be read-only.',
              'severity': 'urgent',
              'starts_at': '2026-11-27 22:00:00',
              'ends_at': '2026-11-27 23:00:00',
              'is_live': true,
            },
          ],
        },
      });

  // ---------------------------------------------------------------------------
  group('PREMISE: the hazard these assertions guard is actually reachable', () {
    // Both of these assert the aliasing BEHAVIOURALLY -- mutate the source
    // list, then look through the Rx -- rather than with `identical(rx.value,
    // source)`. The `value` getter is `@protected` on `RxList`, so reading it
    // from a test earns `invalid_use_of_protected_member` from the analyzer.
    // Writing it does not, which is why the controller's own
    // `helpArticles.value = ...` is clean. Observing the alias is also the
    // stronger assertion: it measures the consequence the clear() depends on
    // instead of an implementation identity.
    test('the RxList setter rebinds by reference and does NOT copy', () {
      final source = <int>[1, 2, 3];
      final rx = <int>[].obs;

      rx.value = source;
      source.add(4);

      expect(
        rx.length,
        4,
        reason: 'RxObjectMixin.set value assigns `_value = val` with no copy, '
            'so the Rx and the source are the same list. That is why the '
            'mutability of the assigned list decides whether a later clear() '
            'succeeds. If this is now 3, GetX has started copying and every '
            'clear() assertion in this file has become vacuous — re-point '
            'them rather than deleting this premise.',
      );
      expect(rx.last, 4);
    });

    test('the constructor, unlike the setter, DOES copy', () {
      final source = <int>[1, 2, 3];
      final rx = source.obs;

      source.add(4);

      expect(
        rx.length,
        3,
        reason: 'RxList([initial]) does `_value = List.from(initial)`, so the '
            'field always starts growable and detached. Only the setter can '
            'introduce a fixed-length backing list, which is what narrows this '
            'file to the two model factories.',
      );
    });

    test('a fixed-length backing list really does make clear() throw', () {
      final rx = <int>[].obs;

      rx.value = <int>[1, 2, 3].toList(growable: false);

      expect(
        () => rx.clear(),
        throwsUnsupportedError,
        reason: 'this is the exact throw the two assertions below exist to '
            'rule out; if a fixed-length list no longer throws on clear(), '
            'this whole file is measuring nothing',
      );
    });
  });

  // ---------------------------------------------------------------------------
  group('the help sheet survives being opened twice', () {
    test('HelpTopics.fromJson returns a list that can be cleared', () {
      final topics = HelpTopics.fromJson(helpPayload());
      final rx = <HelpArticle>[].obs;

      // Exactly what getHelp does on a successful first open.
      rx.value = topics.articles;
      expect(rx, hasLength(1));

      // And exactly what it does first on the second open.
      expect(() => rx.clear(), returnsNormally);
      expect(rx, isEmpty);
    });

    test('the controller\'s own field drives clear → populate → clear → '
        'populate', () {
      // Constructed directly rather than through `Get.put`, so `onInit` — and
      // therefore the announcements fetch — never runs. No network is touched.
      final controller = AnnouncementController();

      expect(controller.helpArticles, isEmpty);

      // First open.
      controller.helpArticles.clear();
      controller.helpArticles.value =
          HelpTopics.fromJson(helpPayload()).articles;
      expect(controller.helpArticles, hasLength(1));

      // Second open: the clear that reads the FIRST open's backing list. This
      // is the line that throws when a model factory returns a fixed-length
      // list, and nothing before it does.
      expect(
        () => controller.helpArticles.clear(),
        returnsNormally,
        reason: 'getHelp clears before it fetches, so a fixed-length list from '
            'the previous open throws here — on the second open of the sheet, '
            'never the first',
      );
      expect(controller.helpArticles, isEmpty);

      controller.helpArticles.value = HelpTopics.fromJson(
        helpPayload(articles: [article(id: 'orders-cancel')]),
      ).articles;
      expect(controller.helpArticles, hasLength(1));
      expect(controller.helpArticles.first.id, 'orders-cancel');

      // A third open, because the repopulate above went through the same
      // setter and a regression could be introduced at either call site.
      expect(() => controller.helpArticles.clear(), returnsNormally);
    });

    test('an empty help corpus is cleared without throwing too', () {
      // The common case: most screens have no articles yet, and Laravel
      // serialises an empty collection as a JSON array.
      final topics = HelpTopics.fromJson(helpPayload(articles: const []));
      final rx = <HelpArticle>[].obs;

      rx.value = topics.articles;
      expect(rx, isEmpty);
      expect(() => rx.clear(), returnsNormally);
    });
  });

  // ---------------------------------------------------------------------------
  group('the announcement feed list is growable on the same grounds', () {
    // `getAnnouncements` does not clear today, but it assigns through the same
    // non-copying setter and `announcement_model.dart` makes the growable
    // promise at BOTH sites. Pinning only one would leave the other's comment
    // unenforced.
    test('AnnouncementModel.fromJson returns a list that can be cleared', () {
      final model = AnnouncementModel.fromJson(announcementPayload());
      final controller = AnnouncementController();

      controller.announcements.value = model.announcements;
      expect(controller.announcements, hasLength(1));

      expect(() => controller.announcements.clear(), returnsNormally);
      expect(controller.announcements, isEmpty);
    });

    test('and so does the empty feed, which is the normal day', () {
      final model = AnnouncementModel.fromJson(decoded({
        'status': 1,
        'message': 'announcements',
        'data': {'locale': 'ar', 'live_count': 0, 'announcements': []},
      }));
      final rx = <Announcement>[].obs;

      rx.value = model.announcements;
      expect(() => rx.clear(), returnsNormally);
    });
  });
}

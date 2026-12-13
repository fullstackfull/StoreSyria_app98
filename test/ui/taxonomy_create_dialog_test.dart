import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:store_go_app/translations/ar.dart';
import 'package:store_go_app/translations/en.dart';
import 'package:store_go_app/view/widget/taxonomy_create_dialog.dart';

/// `P02-K8` — CREATING A BRAND OR A LABEL FROM THE PRODUCT FORM, AS THE MERCHANT MEETS IT.
/// =================================================================================================
///
/// The controller contract is driven in `test/controllers/product_taxonomy_write_test.dart`; this
/// file is about the surface, because the owner's completion standard for parity is that the app
/// can REACH and USE the functionality — an endpoint plus a controller is not parity if the button
/// has no name or the refusal never reaches the screen.
///
/// WHAT EACH CASE EXISTS FOR
///
///   THE TRIGGER IS ICON-ONLY, so its name is the whole of its accessibility. `G4` measured this
///   app at ZERO `Semantics`/`semanticLabel` hits across 198 files, and an unlabelled `IconButton`
///   reaches TalkBack and VoiceOver as "button". Both the tooltip and the `Semantics` label are
///   asserted, because a tooltip alone is not read by every screen reader.
///
///   THE REFUSAL STAYS ON SCREEN. Both doors are gated on `Create Product Brand` /
///   `Create Product Label`, which are NOT the list permissions, and the brand door also refuses on
///   the plan storage quota. Those refusals are permanent, so a toast that scrolls away while the
///   dialog closes and discards the typed name is the wrong shape. The test asserts the dialog is
///   STILL OPEN with the server's sentence in it.
///
///   THE DOOR'S OWN RULES ARE ENFORCED BEFORE THE REQUEST. `logo` is `required` server-side, and an
///   empty name fails `name` validation — both would come back as the validator's own English
///   sentence, which no `.tr` can translate. Asserted by the request NOT being made.
///
///   ARABIC, RIGHT TO LEFT, WITH NO OVERFLOW. `tester.takeException()` is what catches that: a
///   RenderFlex overflow is reported as an exception rather than a failed finder, so a test that
///   only looked for text would pass on a visibly broken dialog.
void main() {
  setUpAll(() => Get.addTranslations({'en': en, 'ar': ar}));
  setUp(() => Get.locale = const Locale('en', 'US'));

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

  group('the picker\'s create affordance', () {
    testWidgets('is an icon button that tells a screen reader what it does', (tester) async {
      await tester.pumpWidget(host((context) => taxonomyCreateButton(
            semanticLabel: 'add_brand'.tr,
            onPressed: () {},
          )));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Add a brand'), findsOneWidget,
          reason: 'the icon button has no tooltip, so a sighted merchant has no way to learn what '
              'it does either');
      expect(
        find.bySemanticsLabel('Add a brand'),
        findsAtLeastNWidgets(1),
        reason: 'an icon-only control with no Semantics label reaches TalkBack as "button" -- the '
            'G4 finding this app was measured at zero of',
      );
    });

    testWidgets('names itself in Arabic when the merchant is in Arabic', (tester) async {
      Get.locale = const Locale('ar', 'SA');

      await tester.pumpWidget(host(
        (context) => taxonomyCreateButton(semanticLabel: 'add_label'.tr, onPressed: () {}),
        direction: TextDirection.rtl,
      ));
      await tester.pumpAndSettle();

      expect(find.byTooltip('إضافة ملصق'), findsOneWidget,
          reason: 'the Arabic merchant gets the English name, or a raw translation key');
      expect(tester.takeException(), isNull);
    });
  });

  group('the create dialog', () {
    /// Opens the dialog and records what it was asked to send.
    Future<List<String>> open(
      WidgetTester tester, {
      required bool requiresLogo,
      String? Function(String name)? answer,
      String? logoToPick,
      TextDirection direction = TextDirection.ltr,
    }) async {
      final List<String> submitted = <String>[];

      await tester.pumpWidget(host(
        (context) => ElevatedButton(
          onPressed: () => showTaxonomyCreateDialog(
            context: context,
            title: requiresLogo ? 'create_brand'.tr : 'create_label'.tr,
            nameLabel: requiresLogo ? 'brand_name'.tr : 'label_name'.tr,
            nameHint: requiresLogo ? 'enter_brand_name'.tr : 'enter_label_name'.tr,
            requiresLogo: requiresLogo,
            onSubmit: ({required name, logoPath}) async {
              submitted.add(name);
              return answer?.call(name);
            },
            pickLogo: () async => logoToPick,
          ),
          child: const Text('open'),
        ),
        direction: direction,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      return submitted;
    }

    testWidgets('refuses an empty name itself, without troubling the server', (tester) async {
      final List<String> submitted = await open(tester, requiresLogo: false);

      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(submitted, isEmpty,
          reason: 'an empty name was posted, and the door answers its own English validator '
              'sentence that no translation can reach');
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('New label'), findsOneWidget, reason: 'the dialog closed on a local error');
    });

    testWidgets('will not post a brand with no logo, because the door requires one',
        (tester) async {
      final List<String> submitted = await open(tester, requiresLogo: true);

      await tester.enterText(find.byType(TextFormField).first, 'Aleppo Works');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(submitted, isEmpty,
          reason: '`logo` is required server-side; posting without it wastes a round trip and '
              'returns a sentence in the wrong language');
      expect(find.text('Choose a logo image first'), findsOneWidget);
    });

    testWidgets('posts once the logo is chosen, and closes on a success', (tester) async {
      final List<String> submitted = await open(
        tester,
        requiresLogo: true,
        logoToPick: '/tmp/logo.png',
      );

      await tester.enterText(find.byType(TextFormField).first, 'Aleppo Works');
      await tester.tap(find.text('Choose a logo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(submitted, <String>['Aleppo Works']);
      expect(find.text('New brand'), findsNothing,
          reason: 'the dialog stayed open after a success, so the merchant cannot tell it worked');
    });

    testWidgets('keeps the server\'s refusal ON SCREEN and keeps what was typed', (tester) async {
      final List<String> submitted = await open(
        tester,
        requiresLogo: false,
        answer: (_) => 'Plan storage limit is over so please upgrade the plan.',
      );

      await tester.enterText(find.byType(TextFormField).first, 'Ramadan');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(submitted, <String>['Ramadan'], reason: 'premise: the request was made');
      expect(find.text('Plan storage limit is over so please upgrade the plan.'), findsOneWidget,
          reason: 'the refusal never reached the screen, so the merchant sees a dialog that did '
              'nothing');
      expect(find.text('New label'), findsOneWidget,
          reason: 'the dialog closed on a permanent refusal, discarding the typed name');
      expect(find.text('Ramadan'), findsOneWidget,
          reason: 'the typed name was cleared, so the merchant retypes it to read the same '
              'refusal again');
    });

    testWidgets('scrolls its content, so the keyboard cannot bury the submit', (tester) async {
      // `AlertDialog` DOES NOT SCROLL ITS CONTENT. With the keyboard up, a field plus a logo row
      // plus a wrapped refusal sentence exceeds the space left and the last control goes off the
      // bottom with nothing to scroll -- the shape measured at 76px on the loyalty form, at the
      // DEFAULT text size. `keyboard_and_large_text_scroll_test`'s census found this file; the
      // fix is a scroll view and this is what asserts it rather than the census being silenced.
      await open(tester, requiresLogo: true, logoToPick: '/tmp/logo.png');

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
        reason: 'the dialog content has no scroll primitive',
      );
    });

    testWidgets('renders in Arabic, right to left, without overflowing', (tester) async {
      Get.locale = const Locale('ar', 'SA');

      await open(
        tester,
        requiresLogo: true,
        logoToPick: '/tmp/logo.png',
        direction: TextDirection.rtl,
        answer: (_) => 'لا تملك صلاحية تنفيذ هذا الإجراء.',
      );

      expect(find.text('علامة تجارية جديدة'), findsOneWidget);
      expect(find.text('اختر شعاراً'), findsOneWidget);
      expect(find.text('إنشاء'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'a RenderFlex overflow is an exception, not a missing finder -- without this a '
              'visibly broken Arabic dialog passes every other assertion here');

      await tester.enterText(find.byType(TextFormField).first, 'علامة');
      // THE LOGO IS CHOSEN FIRST, because this is the brand dialog: without it the submit stops at
      // the door's own `logo` rule and the server's sentence never arrives. A first draft omitted
      // this tap and read as "the refusal did not reach the screen", which is a true statement
      // about the wrong refusal.
      await tester.tap(find.text('اختر شعاراً'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();

      expect(find.text('لا تملك صلاحية تنفيذ هذا الإجراء.'), findsOneWidget,
          reason: 'the Arabic merchant does not see the server\'s refusal');
      expect(tester.takeException(), isNull);
    });
  });
}

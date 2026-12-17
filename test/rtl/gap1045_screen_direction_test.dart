import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// `GAP-1045` / `J46` / `J47` — THE TWO NEW MERCHANT SCREENS MUST MIRROR, AND THE
/// CENSUS MUST NOT BE SATISFIED BY PROSE ABOUT THEM.
/// =============================================================================
///
/// Arabic is this platform's primary language and this app's DEFAULT and FALLBACK
/// locale (`TranslationService.fallbackLocale`). A physical `left`/`right` never
/// mirrors, so a padding or an alignment written that way puts a label on the
/// wrong side of an Arabic screen — and the screen still renders, so nothing
/// fails. That is the whole reason this is a source census and not a pumped test.
///
/// THIS IS `announcement_screen_direction_test.dart`'S DISCIPLINE OVER THIS
/// SLICE'S TWO SCREENS, AND DELIBERATELY NOT A WIDER ONE. That file's own closing
/// note says widening it to all of `lib/view` is a better instrument and a
/// SEPARATE change, because "a ratchet whose first run reddens on somebody else's
/// drift gets suppressed rather than read". So the subject set here is exactly the
/// two screens `GAP-1045` adds, declared below; `directional_positioning_test.dart`
/// is the repository-wide half and already asserts zero physical `Positioned`
/// across `lib/`.
///
/// -----------------------------------------------------------------------------
/// THE COMMENT STRIP IS THE POINT OF THIS FILE'S CARE, AND IT IS ALREADY LOAD
/// BEARING HERE RATHER THAN HYPOTHETICALLY.
///
/// `release_notes_screen.dart` carries a docblock that says, in prose, that it
/// pins no direction — and to say so it NAMES `EdgeInsets.only(left:)`,
/// `TextAlign.left` and `Alignment.centerLeft`. A census over raw source fails
/// against that correct file, and the obvious "fix" is to delete the explanation.
/// The mirror image is worse: a census that reads comments can be SATISFIED by
/// prose about the thing it measures, which is the hazard CLAUDE.md records eight
/// times in four syntaxes. So every assertion below reads `commentsStripped`
/// source, and the premise proves the strip really ran.
///
/// AND THE PREMISE IS A CONTROL, NOT A LENGTH. `commentsStripped` is
/// LENGTH-PRESERVING BY DESIGN — it blanks a comment rather than deleting it, so
/// offsets still line up — and the announcement file records that a
/// `code.length < raw.length` assertion could never pass for any input and failed
/// against correct code at 14309 vs 14309. The control here instead runs the real
/// detector over a fixture that genuinely contains a forbidden literal, in both
/// directions: it must FIND it in the fixture's code and must NOT find it in the
/// fixture's comment. A detector that had quietly stopped working reads exactly
/// like a clean run otherwise.
void main() {
  /// The screens this slice adds, each with a comment phrase that must be blanked.
  ///
  /// The phrase is chosen per file because the premise has to be anchored in text
  /// that is really there: the release-notes screen names a physical form while
  /// explaining it does not use one, and the features screen's own docblock
  /// carries the `J47` disclosure rule. If either comment is rewritten, re-point
  /// the anchor rather than deleting the premise.
  const Map<String, String> screens = <String, String>{
    'lib/view/screen/release_notes_screen/release_notes_screen.dart':
        'no `TextAlign.left`',
    'lib/view/screen/my_features_screen/my_features_screen.dart':
        'J47',
  };

  /// Physical forms that never mirror.
  const List<String> forbidden = <String>[
    'TextAlign.left',
    'TextAlign.right',
    'Alignment.centerLeft',
    'Alignment.centerRight',
    'Alignment.topLeft',
    'Alignment.topRight',
    'EdgeInsets.only(left',
    'EdgeInsets.only(right',
    'EdgeInsets.fromLTRB',
    'Positioned(',
    'textDirection:',
  ];

  List<String> physicalFormsIn(String code) =>
      forbidden.where(code.contains).toList();

  test('CONTROL: the detector finds a physical form in code and not in a comment',
      () {
    // The same two readings a real screen can produce, as a fixture, so this
    // file's instrument is measured rather than assumed.
    const live = 'Widget b() => Padding(padding: EdgeInsets.only(left: 8));';
    const commented = '// we used to write EdgeInsets.only(left: 8) here\n'
        'Widget b() => Padding(padding: EdgeInsetsDirectional.only(start: 8));';

    expect(physicalFormsIn(commentsStripped(live)), <String>['EdgeInsets.only(left'],
        reason: 'the detector must see a physical form that really is code; if '
            'this fails, every per-screen assertion below is a free pass');
    expect(physicalFormsIn(commentsStripped(commented)), isEmpty,
        reason: 'the detector must not be satisfied — or broken — by prose about '
            'the form it measures');
  });

  screens.forEach((String path, String commentPhrase) {
    final String name = path.split('/').last;

    group(name, () {
      late String raw;
      late String code;

      setUpAll(() {
        raw = File('${packageRoot().path}/$path').readAsStringSync();
        code = commentsStripped(raw);
      });

      test('PREMISE: the screen exists and the comment strip removed something',
          () {
        expect(raw, isNotEmpty);
        expect(raw.length, greaterThan(1000));

        expect(raw, contains(commentPhrase),
            reason: 'this premise is pinned to a real comment in the screen; if '
                'that comment is rewritten, re-point the anchor rather than '
                'deleting the premise');
        expect(code, isNot(contains(commentPhrase)),
            reason: 'the strip left a comment visible, so every assertion below '
                'is reading prose as code');
      });

      test('it pins no physical direction', () {
        expect(physicalFormsIn(code), isEmpty,
            reason: 'these never mirror, so an Arabic merchant reads this screen '
                'laid out for English: ${physicalFormsIn(code)}');
      });

      test('it uses the directional forms it should', () {
        expect(code, contains('EdgeInsetsDirectional'),
            reason: 'the screen has padding, and the directional form is what '
                'resolves start/end against the ambient direction');
        expect(code, contains('CrossAxisAlignment.start'),
            reason: 'a column of text left-aligned by hand reads as ragged-right '
                'in Arabic; start resolves');
      });
    });
  });

  /// EVERY LABEL CARRIES WORDS FROM THE TRANSLATION MAPS, NOT ONLY A SHAPE.
  ///
  /// Asserted on the SOURCE rather than by pumping, for the reason the
  /// announcement file gives: the property is "a translated key is passed to the
  /// widget", and a pumped test looking for text passes on a label that happens to
  /// equal its own key.
  test('the release-notes screen builds its chrome from translated keys', () {
    final String code = commentsStripped(
      File('${packageRoot().path}/lib/view/screen/release_notes_screen/'
              'release_notes_screen.dart')
          .readAsStringSync(),
    );

    for (final String key in <String>[
      'release_notes',
      'no_release_notes',
      'release_version',
      'released_on',
    ]) {
      expect(code, contains("'$key'"),
          reason: 'the `$key` label is not read from the translation maps, so an '
              'Arabic merchant reads an English string');
    }

    // THE FAILURE MESSAGE IS ASSERTED WHERE IT IS SET, NOT WHERE IT IS SHOWN, and the first
    // version of this case looked in the wrong file -- which is worth keeping rather than
    // quietly moving, because it is the shape of the error: the screen renders
    // `controller.errorMessage` and owns no wording of its own, so a key-presence census over
    // the SCREEN would have to be satisfied by a string the screen does not contain. The
    // controller supplies the fallback sentence; it is the file that must carry the key.
    final String controller = commentsStripped(
      File('${packageRoot().path}/lib/core/controller/support_controller/'
              'release_notes_controller.dart')
          .readAsStringSync(),
    );
    expect(controller, contains("'release_notes_failed'"),
        reason: 'the controller falls back to a hard-coded English sentence when the request '
            'fails, so an Arabic merchant reads English at exactly the moment they need to '
            'understand what went wrong');
  });

  test('the features screen builds its chrome from translated keys, and prints '
      'the server sentence as sent', () {
    final String code = commentsStripped(
      File('${packageRoot().path}/lib/view/screen/my_features_screen/'
              'my_features_screen.dart')
          .readAsStringSync(),
    );

    final String controller = commentsStripped(
      File('${packageRoot().path}/lib/core/controller/support_controller/'
              'feature_availability_controller.dart')
          .readAsStringSync(),
    );
    expect(controller, contains("'my_features_failed'"),
        reason: 'the controller falls back to a hard-coded English sentence when the request '
            'fails — see the release-notes case above for why this is asserted on the '
            'controller and not the screen');

    for (final String key in <String>[
      'my_features',
      'no_features_listed',
      'features_available_count',
      'feature_on',
      'feature_off',
    ]) {
      expect(code, contains("'$key'"),
          reason: 'the `$key` label is not read from the translation maps, so an '
              'Arabic merchant reads an English string');
    }

    // AND THE ONE STRING THAT MUST **NOT** BE TRANSLATED HERE. `sentence` arrives
    // from the server already rendered in the locale the app asked for, which is
    // the whole reason the door sends it: an installed copy that translated the
    // outcome itself would show the wording it was compiled with for as long as
    // the merchant never updates. `.tr` on it would look up a key that is a
    // sentence and return the sentence unchanged — silently correct today and
    // wrong the moment the operator rewords it.
    expect(code, isNot(contains('sentence.tr')),
        reason: 'the server sentence must be printed as sent, not looked up in '
            'the maps compiled into this app');
  });
}

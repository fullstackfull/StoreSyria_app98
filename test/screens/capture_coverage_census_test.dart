// P02-XC-02 / P02-K15 — EVERY SURFACE THIS SUITE MOUNTS CAN PRODUCE AN IMAGE.
// =================================================================================================
//
// WHY A CENSUS AND NOT A COUNT. `P02-XC-02` is the Mandatory Visual Evidence requirement, and its
// Flutter half rests on a figure: how many surfaces of this app can be rendered to a PNG in a
// container with no device. The answer is measurable in one command --
//
//     SS_CAPTURE_DIR=<dir> flutter test test/screens/
//
// -- which writes one PNG per surface per configuration and is how the figure in the row was
// measured. But a figure measured by a command nobody re-runs is a figure that rots, and the way
// it rots is specific: somebody adds a test that MOUNTS a screen through `pumpScreen` and never
// calls `captureScreen`. The suite stays green, the screen is driven, and it quietly becomes a
// surface for which no image can be produced -- which is the exact gap `P02-XC-02` names.
//
// SO THE SUBJECT SET IS DERIVED AND NOTHING IS EXCLUDED BY NAME. Every `*_test.dart` under
// `test/screens/` that calls `pumpScreen(` is in the population; the ones that deliberately do not
// capture are declared below WITH THEIR REASON, and the declared set is asserted in both
// directions, so a file cannot be added to it silently and cannot stay in it once it does capture.
//
// This is the same hole, in the same shape, as the two already recorded on this branch: a census
// that reads the right directory and then recognises its subject by a filename
// (`endsWith('_screen.dart')` in the state census) or skips it by one
// (`lib/network/network.dart` in the three forced-logout censuses). Here the recogniser is a CALL,
// and the population is the filesystem.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// The files that mount a surface and deliberately take no picture of it, each with the reason.
///
/// A behavioural test of a surface that IS captured elsewhere belongs here: a second capture of
/// the same screen is not evidence, it is a duplicate. A surface that NOTHING captures does not
/// belong here -- it belongs in a capture file, or in `PHASE-2.5-COVERAGE-MATRIX` as blocked.
const Map<String, String> kNoCaptureWithReason = <String, String>{
  // THE ONE SURFACE THE WIDGET HARNESS GENUINELY CANNOT PHOTOGRAPH, and it is measured in that
  // file's own header: `PdfPreview` rasterises through the `printing` plugin's platform channel,
  // which a widget test does not provide, so the body never resolves and the screen holds two
  // `Text` widgets. A capture of that is a picture of a shimmer. Blocked on a device.
  'invoice_viewer_capture_test.dart':
      'PdfPreview needs the printing plugin platform channel; the body is a placeholder in a '
      'widget test, so a capture would be coverage without evidence. Blocked on a device.',

  // Behavioural tests of surfaces captured elsewhere. The capture name is given so the claim can
  // be checked rather than taken.
  'customer_lifetime_value_test.dart':
      'behaviour on the customer detail surface, captured as flutter-customer-detail by '
      'detail_screens_capture_test.dart',
  'order_fulfilment_stage_workflow_test.dart':
      'behaviour on the order detail surface, captured as order-detail-fulfilment-packed by '
      'order_fulfilment_stamp_test.dart',
  'product_price_parity_test.dart':
      'behaviour on the products surface, captured as flutter-products by '
      'screen_mount_matrix_test.dart and populated_screen_capture_test.dart',
  'tax_label_correctness_test.dart':
      'behaviour on the tax surface, captured as flutter-tax-list by '
      'operations_screen_capture_test.dart',
};

void main() {
  /// Every `*_test.dart` under `test/screens/`, from the filesystem.
  List<File> screenTestFiles() {
    final dir = Directory('${packageRoot().path}/test/screens');

    final files = dir
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.endsWith('_test.dart'))
        .toList();

    files.sort((File a, File b) => a.path.compareTo(b.path));
    return files;
  }

  String basename(File f) => f.path.split('/').last;

  /// Files that mount a surface, and whether each takes a picture of it.
  ///
  /// Comments and string literals are blanked first, because this very file names both calls many
  /// times in prose and a naive grep would read its own header as coverage.
  ({List<String> mounts, List<String> captures}) census() {
    final mounts = <String>[];
    final captures = <String>[];

    for (final File file in screenTestFiles()) {
      final String code = codeOnly(file.readAsStringSync());

      if (code.contains('pumpScreen(')) mounts.add(basename(file));
      if (code.contains('captureScreen(')) captures.add(basename(file));
    }

    return (mounts: mounts, captures: captures);
  }

  group('P02-XC-02 — a surface that is mounted can be photographed', () {
    test('every file that mounts a surface captures it, or says why not', () {
      final result = census();

      final silent = result.mounts
          .where((String f) => !result.captures.contains(f))
          .where((String f) => !kNoCaptureWithReason.containsKey(f))
          .toList();

      expect(
        silent,
        isEmpty,
        reason:
            'these files drive a merchant surface and no image of it can ever be produced, so '
            'P02-XC-02 has no evidence for whatever they changed. Either add a `captureScreen` '
            'call -- the run is `SS_CAPTURE_DIR=<dir> flutter test test/screens/` -- or declare '
            'the file in `kNoCaptureWithReason` with the reason a picture would not be evidence: '
            '$silent',
      );
    });

    test('the declared exceptions are exactly the files that need them', () {
      // BOTH DIRECTIONS. Without the second half a file could keep its exemption after someone
      // gave it a capture, and the next reader would believe a surface was unphotographable when
      // it is not -- which is how the invoice viewer's genuine limit would stop being credible.
      final result = census();

      final needing = result.mounts
          .where((String f) => !result.captures.contains(f))
          .toSet();

      expect(
        kNoCaptureWithReason.keys.toSet(),
        needing,
        reason:
            'the declared no-capture set does not match the measured one.\n'
            '  declared but now capturing (remove them): '
            '${kNoCaptureWithReason.keys.toSet().difference(needing)}\n'
            '  measured but undeclared (handle them in the case above): '
            '${needing.difference(kNoCaptureWithReason.keys.toSet())}',
      );

      for (final MapEntry<String, String> entry in kNoCaptureWithReason.entries) {
        expect(
          File('${packageRoot().path}/test/screens/${entry.key}').existsSync(),
          isTrue,
          reason: '${entry.key} is declared here and does not exist, so this map is stale',
        );
        expect(entry.value.trim().length, greaterThan(20),
            reason: '${entry.key} has no real reason recorded');
      }
    });

    test('premise: the census reads the suite and both calls are found', () {
      // A census that matched neither call would report "all covered" for ever. These are the two
      // measured populations, pinned low enough to be a sanity floor rather than a second ratchet
      // on the exact figures, which the capture run itself reports.
      final result = census();

      expect(result.mounts.length, greaterThanOrEqualTo(28),
          reason: 'only ${result.mounts.length} files call pumpScreen, where the measured number '
              'is 30. The census has stopped reading test/screens/');
      expect(result.captures.length, greaterThanOrEqualTo(24),
          reason: 'only ${result.captures.length} files call captureScreen, where the measured '
              'number is 25');
    });

    test('the detector does not read its own prose', () {
      expect(codeOnly('// pumpScreen( and captureScreen(').contains('pumpScreen('), isFalse);
      expect(codeOnly("final s = 'captureScreen(';").contains('captureScreen('), isFalse);
      expect(codeOnly('await pumpScreen(tester, x);').contains('pumpScreen('), isTrue);
    });
  });
}

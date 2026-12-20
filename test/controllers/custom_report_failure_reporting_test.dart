// ANA-003 — THE CUSTOM-REPORT CONTROLLER HANDS EVERY FAILURE BACK FOR DISPLAY.
// =================================================================================================
//
// WHY THIS FILE EXISTS. `test/security/denial_not_empty_success_test.dart` scans every failure
// handler in `lib/` and asserts that the set which reports ONLY to the log is exactly the known,
// justified entries. When ANA-003's `custom_report_controller.dart` landed, that census flagged it
// as a THIRD log-only file — because its four handlers report through their RETURN VALUE
// (`CustomReportWriteResult` / `CustomReportResult`), which is the third genuine mechanism the
// census's `reportsToTheMerchant` recogniser deliberately does not model (the same mechanism the
// FCM and stock-hold entries use). The recogniser is kept strict on purpose; the proper way to
// retire such an entry is to PROVE the merchant is told, then record the entry with that proof —
// which is what the stock-hold precedent did and what this file is for.
//
// WHAT IS PROVED, per handler, in the direction the prohibition names (a failure must not be
// silently discarded into the log and then read by the merchant as "nothing here"):
//
//   load()      -> errorMessage is SET and hasData stays false  -> the screen shows the error,
//                  not a false "no reports yet" (custom_report_screen.dart:73-76).
//   save()      -> returns CustomReportWriteResult.offline (ok == false, displayable)  -> the
//                  dialog prints it beside the field (custom_report_screen.dart:555-557).
//   runReport() -> returns a CustomReportResult with readable == false and a non-empty error  ->
//                  the result sheet shows the server's sentence.
//   remove()    -> returns a CustomReportWriteResult with ok == false  -> the list screen toasts
//                  it (custom_report_screen.dart:303-304).
//
// HOW IT RUNS. `CustomReportController` takes its repository through the constructor, so a canned
// subclass returning a `Failure` drives the real production methods — no Get.put, no GetStorage, no
// HTTP, no pump. onInit (which auto-loads) is never fired because the controller is constructed
// directly rather than registered. Same lever as shipping_state_transitions_test.dart.

import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/config/repository/custom_report_repository.dart';
import 'package:store_go_app/core/controller/order_controller/custom_report_controller.dart';
import 'package:store_go_app/core/model/custom_report_model.dart';
import 'package:store_go_app/network/result.dart';

/// Answers every custom-report endpoint with one canned result.
class _CannedCustomReportRepository extends CustomReportRepository {
  _CannedCustomReportRepository(this.result);

  final Result<Map<String, dynamic>> result;

  @override
  Future<Result<Map<String, dynamic>>> library() async => result;

  @override
  Future<Result<Map<String, dynamic>>> save(Map<String, dynamic> body) async => result;

  @override
  Future<Result<Map<String, dynamic>>> remove(String name) async => result;

  @override
  Future<Result<Map<String, dynamic>>> run(String name) async => result;
}

void main() {
  const Failure<Map<String, dynamic>> transportFailure =
      Failure<Map<String, dynamic>>(FailureReason.network, 'boom');

  const CustomReportDefinition definition = CustomReportDefinition(
    name: 'daily',
    dimension: 'order_status',
    measures: <String>['count'],
    orderState: null,
  );

  CustomReportController controller() =>
      CustomReportController(repository: _CannedCustomReportRepository(transportFailure));

  test('load() hands the failure to errorMessage, never a false empty', () async {
    final c = controller();

    await c.load();

    expect(c.errorMessage.value.isNotEmpty, isTrue,
        reason: 'a failed read must set errorMessage so the screen shows the error '
            'rather than a false "no reports yet".');
    expect(c.hasData, isFalse,
        reason: 'a failed read must not read as a populated, readable library.');
  });

  test('save() returns a displayable offline outcome, not a silent success', () async {
    final c = controller();

    final CustomReportWriteResult result = await c.save(definition);

    expect(result.ok, isFalse,
        reason: 'a failed save must not come back ok; the dialog branches on ok.');
    expect(result, same(CustomReportWriteResult.offline),
        reason: 'the transport failure is handed back as the offline outcome for display, '
            'not discarded to the log.');
  });

  test('runReport() returns an unreadable result carrying the failure sentence', () async {
    final c = controller();

    final CustomReportResult result = await c.runReport('daily');

    expect(result.readable, isFalse,
        reason: 'a failed run must be unreadable so the result sheet shows the error state.');
    expect(result.error.isNotEmpty, isTrue,
        reason: 'the failure must carry a sentence for the merchant, not only a log line.');
  });

  test('remove() returns a non-ok outcome the list screen can toast', () async {
    final c = controller();

    final CustomReportWriteResult result = await c.remove('daily');

    expect(result.ok, isFalse,
        reason: 'a failed delete must not come back ok; the list screen toasts the non-ok outcome.');
  });
}

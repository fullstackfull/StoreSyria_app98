#!/usr/bin/env python3
"""
BITE ROSTER FOR `INV-008`'s FLUTTER LIMB (2026-12-05).

The owner's ruling of 2026-12-05 approves recorded shipments with partial fulfilment and asks for
*"the intended merchant-facing workflow"* with *"Flutter parity where required by the original
plan"*. The Dart limb is a model, a repository, two controller methods, a panel on the order screen
and a record sheet, covered by `test/models/order_shipment_test.dart` (27 cases) and
`test/screens/order_shipment_workflow_test.dart` (22 cases).

WHY THIS FILE EXISTS. Both suites were GREEN on their first real run, and in this repository a
suite that is green on the first run is the shape a test that passes for the wrong reason takes.
The project rule is stricter than the vendored TDD skill's: after the fix, REVERT it and confirm
the test goes red again. Doing that by hand once proves nothing a month from now, so each revert
is a row here and the whole roster is re-runnable.

    python3 tool/mutate_inv008_shipments.py            # every row
    python3 tool/mutate_inv008_shipments.py --list      # what it would do
    python3 tool/mutate_inv008_shipments.py 3 7         # two rows by index

WHY NOT A GENERIC MUTATION TOOL. Every row below is a plausible WRONG IMPLEMENTATION of a decision
this slice actually made -- an index posted where a line key belongs, a clamp removed, a refusal
adopted, the server's pre-rendered label printed instead of the key. A random operator mutation
("change `>` to `>=`") measures coverage; these measure whether the test would have caught the
mistake somebody would really make.

THE RESTORE IS A `finally` AND THE ORIGINAL BYTES ARE HELD IN MEMORY, so an interrupted run leaves
the tree as it found it. Dart has no compiled-template cache, so unlike the Blade roster in repo A
there is no mtime hazard here -- `flutter test` recompiles from source every run.
"""

import argparse
import io
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

MODEL = 'lib/core/model/order_shipment.dart'
SHEET = 'lib/view/new_widgets/order_shipment_bottom_sheet.dart'
SCREEN = 'lib/view/screen/order_screen/order_detail_screen.dart'
CONTROLLER = 'lib/core/controller/order_controller/order_controller.dart'
BASE_API = 'lib/utils/base_api.dart'

T_MODEL = 'test/models/order_shipment_test.dart'
T_FLOW = 'test/screens/order_shipment_workflow_test.dart'


class Mutation:
    def __init__(self, name, path, old, new, test_file, filter=None, expect='caught'):
        self.name = name
        self.path = path
        self.old = old
        self.new = new
        self.test_file = test_file
        self.filter = filter
        self.expect = expect


MUTATIONS = [
    # ── the state machine: the half that must never OVER-offer ───────────────────────────────────
    Mutation(
        name='a dispatched parcel may be dispatched again (the server refuses it by name)',
        path=MODEL,
        old='    dispatched: <String>[delivered, cancelled],',
        new='    dispatched: <String>[delivered, cancelled, dispatched],',
        test_file=T_MODEL,
        filter='over the whole 4x4 grid',
    ),
    Mutation(
        name='a DELIVERED parcel becomes cancellable (undoing a delivery is a RETURN, with an '
             'inspection gate of its own)',
        path=MODEL,
        old='    delivered: <String>[],',
        new='    delivered: <String>[cancelled],',
        test_file=T_MODEL,
        filter='over the whole 4x4 grid',
    ),
    Mutation(
        name='a draft parcel counts as departed, so the happy path raises a divergence notice',
        path=MODEL,
        old='  static const List<String> departed = <String>[dispatched, delivered];',
        new='  static const List<String> departed = <String>[draft, dispatched, delivered];',
        test_file=T_MODEL,
        filter='the departed pair',
    ),
    Mutation(
        name='a stored state is trimmed and case-folded before it is recognised',
        path=MODEL,
        old='    return recorded.contains(raw) ? raw : \'\';',
        new='    final tidied = raw.trim().toLowerCase();\n'
            '    return recorded.contains(tidied) ? tidied : \'\';',
        test_file=T_MODEL,
        filter='only the four literals are recognised',
    ),

    # ── failing closed ───────────────────────────────────────────────────────────────────────────
    Mutation(
        name='an unreadable payload reads as "nothing to ship" instead',
        path=MODEL,
        old="""      fulfilment: ShipmentFulfilment.all.contains(fulfilment)
          ? fulfilment
          : ShipmentFulfilment.unreadable,""",
        new="""      fulfilment: ShipmentFulfilment.all.contains(fulfilment)
          ? fulfilment
          : ShipmentFulfilment.nothingToShip,""",
        test_file=T_MODEL,
        filter='a payload with NO shipment keys reads unreadable',
    ),
    Mutation(
        name='an absent reconciliation verdict is reported as a divergence',
        path=MODEL,
        old="  bool get diverges => reconciliation.isNotEmpty && reconciliation != _agrees;",
        new="  bool get diverges => reconciliation != _agrees;",
        test_file=T_MODEL,
        filter='an ABSENT verdict is not a divergence',
    ),

    # ── the wire body ────────────────────────────────────────────────────────────────────────────
    Mutation(
        name='a blank reference is sent as an empty string (absent means "generate one")',
        path=MODEL,
        old="        if ((reference ?? '').trim().isNotEmpty) 'reference': reference!.trim(),",
        new="        'reference': (reference ?? '').trim(),",
        test_file=T_MODEL,
        filter='a blank optional field is OMITTED',
    ),
    Mutation(
        name='the request carries a store_id, which is a tenant predicate built from caller input',
        path=MODEL,
        old="        'order_id': orderId,\n        'lines': units,",
        new="        'order_id': orderId,\n        'store_id': 1,\n        'lines': units,",
        test_file=T_MODEL,
        filter='it sends NO store_id',
    ),

    # ── the sheet ────────────────────────────────────────────────────────────────────────────────
    Mutation(
        name='the plus control stops being disabled at the ceiling, so a merchant can ask for '
             'more than remains',
        path=SHEET,
        old='          enabled: chosen < line.remaining,',
        new='          enabled: true,',
        test_file=T_FLOW,
        # BOTH plus-control cases, because the two mechanisms cover for each other: with the
        # disabled flag gone the CLAMP still caps the posted body, so the "stops at remaining" case
        # alone stays green. A filter narrow enough to miss the case that names the mechanism is how
        # a roster reports a survivor that is really a missing filter.
        filter='the plus control',
    ),
    Mutation(
        # A DECLARED SURVIVOR, AND THE ROSTER IS WHERE THAT BELONGS RATHER THAN A COMMENT.
        #
        # Removing the clamp inside `_change` changes nothing a test can see, because the plus
        # control is DISABLED at the ceiling and the third tap never reaches the handler. The run
        # above is what measured that: it SURVIVED, and the honest reading is not "the test is
        # weak" but "the clamp is the second of two mechanisms".
        #
        # IT IS KEPT ANYWAY, and the reason is specific rather than "defence in depth": `_change`
        # is reachable from anything that calls it with a delta, and a later refactor of the
        # stepper into a text field or a slider would arrive with no disabled state at all. The
        # mutation above is the one that measures the mechanism a merchant actually meets; this row
        # exists so that nobody deletes the clamp on the evidence of a green suite, and so that a
        # future change which makes the clamp load-bearing shows up here as a row flipping to
        # CAUGHT.
        name='the quantity clamp inside _change is removed (SURVIVOR: the control is disabled at '
             'the ceiling, so the clamp is the second of two mechanisms)',
        path=SHEET,
        old='      _units[line.lineKey] = next > line.remaining ? line.remaining : next;',
        new='      _units[line.lineKey] = next;',
        test_file=T_FLOW,
        filter="the plus control stops at the server's own remaining",
        expect='survived',
    ),
    Mutation(
        name='the sheet closes on a refusal, so the merchant must re-pick every line',
        path=SHEET,
        old="""    if (!ok) return;

    Navigator.of(context).pop();""",
        new="""    Navigator.of(context).pop();""",
        test_file=T_FLOW,
        filter="a refusal keeps the sheet open",
    ),
    Mutation(
        name='an empty parcel is POSTed, spending a request to be told about a form the server '
             'cannot see',
        path=SHEET,
        old="""    if (_chosen <= 0) {
      setState(() {});
      return;
    }""",
        new="""    if (_chosen < 0) {
      setState(() {});
      return;
    }""",
        test_file=T_FLOW,
        filter='an empty parcel posts NOTHING',
    ),
    Mutation(
        name='a fully shipped line is offered a quantity control',
        path=SHEET,
        old='      widget.position.lines.where((line) => line.remaining > 0).toList(growable: false);',
        new='      widget.position.lines.toList(growable: false);',
        test_file=T_FLOW,
        filter='a line with nothing left gets no stepper',
    ),

    # ── the panel ────────────────────────────────────────────────────────────────────────────────
    Mutation(
        name="the panel prints the SERVER's pre-rendered label, which arrives in the application "
             "default language rather than the merchant's",
        path=SCREEN,
        old="""                      position.fulfilmentLabel,
                      key: const Key('shipment-fulfilment-label'),""",
        new="""                      detail.shipments.reconciliationLabel.isEmpty
                          ? 'مشحونة جزئياً'
                          : 'مشحونة جزئياً',
                      key: const Key('shipment-fulfilment-label'),""",
        test_file=T_FLOW,
        filter='the shipments panel reads from the KEY in light-ltr',
    ),
    Mutation(
        name='the reconciliation notice fires on the happy path too',
        path=SCREEN,
        old='            if (position.diverges) ...[',
        new='            if (!position.diverges || position.diverges) ...[',
        test_file=T_FLOW,
        filter='an agreeing order prints NO reconciliation notice',
    ),
    Mutation(
        # THE ENDPOINT, NOT THE CALL. An earlier draft of this row rewrote the screen's call into
        # `updateOrderStatus(...)` and did not COMPILE, which proves nothing about the test: a
        # mutation that will not build never runs. Re-pointing the URL constant is the same wrong
        # implementation expressed in code that does build -- and it is the realistic mistake,
        # because the two constants sit nine lines apart in `base_api.dart`.
        name='the state write is re-pointed at the ORDER-STATUS door, which writes '
             'delivered_status',
        path=BASE_API,
        old="  static String updateOrderShipmentStateUrl = '/orders/shipment-state';",
        new="  static String updateOrderShipmentStateUrl = '/orders/update-status';",
        test_file=T_FLOW,
        filter='pressing deliver posts the order id',
    ),
    Mutation(
        name='a control loses its 44dp box',
        path=SCREEN,
        old="""              child: InkWell(
                key: Key('shipment-move-${parcel.id}-$target'),""",
        new="""              child: InkWell(
                key: Key('shipment-move-${parcel.id}-$target-moved'),""",
        test_file=T_FLOW,
        filter='every shipment control clears 44dp',
    ),

    # ── the controller ───────────────────────────────────────────────────────────────────────────
    Mutation(
        # THE REFUSAL CHECK, NOT THE PARSE GUARD. An earlier draft of this row removed
        # `_adoptShipmentPosition`'s `if (!position.readable) return;` and SURVIVED -- correctly,
        # because that guard is the second of two mechanisms: a refusal never reaches the adoption
        # path at all, since `apiRefused(data)` returns first. The run that measured this is the
        # reason the row now mutates the mechanism the test is really about.
        #
        # `ApiResponser::error()` answers HTTP **200** with `status: 0`, so a refusal lands in
        # `onSuccess` and ONLY `apiRefused` tells it apart. This is the exact defect
        # `order_controller.dart`'s own comment records for `updateOrderStatus`.
        name='a refusal is read as a success, so a parcel the server refused to deliver looks '
             'delivered',
        path=CONTROLLER,
        old="""      result.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_update_shipment'.tr),
            );
            return;
          }""",
        new="""      result.fold(
        onSuccess: (data) {
          if (false) {
            success = false;
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'failed_to_update_shipment'.tr),
            );
            return;
          }""",
        test_file=T_FLOW,
        filter='a refusal',
    ),
]


def run(mutation):
    path = ROOT / mutation.path
    original = io.open(path, encoding='utf-8').read()

    occurrences = original.count(mutation.old)
    if occurrences != 1:
        return 'ANCHOR', '%d occurrences of the anchor in %s' % (occurrences, mutation.path)

    command = ['flutter', 'test', mutation.test_file]
    if mutation.filter:
        command += ['--plain-name', mutation.filter]

    try:
        io.open(path, 'w', encoding='utf-8').write(
            original.replace(mutation.old, mutation.new))

        result = subprocess.run(
            command, cwd=str(ROOT), capture_output=True, text=True, timeout=1800)
    finally:
        io.open(path, 'w', encoding='utf-8').write(original)

    tail = (result.stdout or '').strip().splitlines()
    tail = tail[-1] if tail else '(no output)'

    # A COMPILE ERROR IS NOT A CATCH. A mutation that will not build proves nothing about the test,
    # so it is reported separately rather than counted as evidence.
    if 'Compilation failed' in (result.stdout or '') + (result.stderr or ''):
        return 'COMPILE', tail

    return ('CAUGHT' if result.returncode != 0 else 'SURVIVED'), tail


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('rows', nargs='*', type=int)
    parser.add_argument('--list', action='store_true')
    args = parser.parse_args()

    if args.list:
        for index, mutation in enumerate(MUTATIONS):
            print('%2d  %-14s %s' % (index, pathlib.Path(mutation.path).name, mutation.name))
        return 0

    chosen = [MUTATIONS[i] for i in args.rows] if args.rows else MUTATIONS
    failures = 0

    for mutation in chosen:
        verdict, tail = run(mutation)
        expected = mutation.expect.upper()
        ok = verdict == expected

        if not ok:
            failures += 1

        print('%-9s %-9s %s' % (verdict, 'ok' if ok else 'UNEXPECTED', mutation.name))
        if not ok:
            print('          %s' % tail)

    print('\n%d of %d as expected.' % (len(chosen) - failures, len(chosen)))

    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())

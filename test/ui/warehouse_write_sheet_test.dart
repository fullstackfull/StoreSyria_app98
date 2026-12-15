import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/warehouse_model.dart';
import 'package:store_go_app/view/widget/warehouse_write_sheet.dart';

import '../support/golden_harness.dart';
import '../support/screen_harness.dart';

/// `INV-001` / `INV-003` — THE WAREHOUSE WRITE SHEET, WHICH IS THE HALF THIS APP DID NOT HAVE.
/// =================================================================================================
///
/// The read doors shipped earlier the same day with a note saying the writes never would. They do,
/// and this file asserts the four properties that are the sheet's own rather than the server's:
///
///  1. **THE DEFAULT WAREHOUSE IS WITHHELD FROM A SET AND OFFERED FOR A MOVE.** Its figure is the
///     DERIVED remainder, so the server refuses a figure set against it and accepts a move out of
///     it. A picker that offered it for a SET would teach a merchant to read a refusal as a fault;
///     one that withheld it from a MOVE would hide the only way to record a first pallet, because
///     the default holds the whole stock until something is allocated.
///  2. **`0` IS A FIGURE AND AN EMPTY FIELD IS NOT.** A SET of `0` clears the allocation and the
///     server answers success. The sheet must send it rather than treat it as nothing to send.
///  3. **A REFUSAL PRINTS THE SERVER'S OWN SENTENCE.** Six different refusals reach one callback,
///     so the boolean alone cannot say which happened; `failureReason` is read back for the words.
///     The membership-tier sheet shipped the other way first and its own guard refused it.
///  4. **THE CONTROLS MEET THE TOUCH GUIDELINE IN ALL FOUR COMBINATIONS.** `44.h` resolves to
///     exactly 44.0 on one surface and under the guideline on another, which this app's suite has
///     already caught once on a new control.
void main() {
  setUpAll(initScreenHarness);
  tearDownAll(disposeScreenHarness);
  setUp(resetScreenHarness);

  Warehouse warehouse({
    int id = 1,
    String name = 'Aleppo depot',
    bool isDefault = false,
    bool isActive = true,
  }) {
    return Warehouse(
      id: id,
      name: name,
      code: null,
      isDefault: isDefault,
      isActive: isActive,
      priority: id,
      address: null,
    );
  }

  /// Two warehouses: #1 named, #2 the DEFAULT whose figure is derived.
  List<Warehouse> theStoresWarehouses() => <Warehouse>[
    warehouse(),
    warehouse(id: 2, name: 'Main store', isDefault: true),
  ];

  WarehouseProductStock product({bool variantProduct = false, int held = 6}) {
    return WarehouseProductStock(
      id: 11,
      name: 'Olive soap',
      sku: 'SOAP-1',
      variantProduct: variantProduct,
      total: 100,
      breakdown: <WarehouseAllocation>[
        WarehouseAllocation(
          warehouseId: 1,
          name: 'Aleppo depot',
          isDefault: false,
          isActive: true,
          quantity: held,
          available: held,
        ),
        WarehouseAllocation(
          warehouseId: 2,
          name: 'Main store',
          isDefault: true,
          isActive: true,
          quantity: 100 - held,
          available: 100 - held,
        ),
      ],
      variants: variantProduct
          ? <WarehouseVariantStock>[
              const WarehouseVariantStock(
                id: 71,
                label: 'Large',
                stock: 40,
                breakdown: <WarehouseAllocation>[],
              ),
            ]
          : <WarehouseVariantStock>[],
    );
  }

  /// Opens the sheet over a bare host and hands back what the save was told.
  Future<Map<String, int>?> open(
    WidgetTester tester, {
    required WarehouseWriteMode mode,
    WarehouseProductStock? row,
    List<Warehouse>? warehouses,
    int? defaultWarehouseId = 2,
    bool refuse = false,
    String? reason,
    GoldenCombination combination = const GoldenCombination(
      'light-ltr',
      dark: false,
      direction: TextDirection.ltr,
    ),
    Future<void> Function(WidgetTester)? edit,
  }) async {
    Map<String, int>? sent;
    final ApiStub api = ApiStub();

    await pumpScreen(
      tester,
      Builder(
        builder: (BuildContext context) => Center(
          child: TextButton(
            onPressed: () => showWarehouseWriteSheet(
              context: context,
              mode: mode,
              product: row ?? product(),
              warehouses: warehouses ?? theStoresWarehouses(),
              defaultWarehouseId: defaultWarehouseId,
              failureReason: reason == null ? null : () => reason,
              onSave:
                  ({
                    required int warehouseId,
                    required int toWarehouseId,
                    required int quantity,
                    required int variantId,
                  }) async {
                    sent = <String, int>{
                      'warehouse_id': warehouseId,
                      'to_warehouse_id': toWarehouseId,
                      'quantity': quantity,
                      'variant_id': variantId,
                    };

                    return !refuse;
                  },
            ),
            child: const Text('open'),
          ),
        ),
      ),
      api: api,
      combination: combination,
    );

    await runWithApi(api, () async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      if (edit != null) {
        await edit(tester);
      }
    });

    return sent;
  }

  group('which warehouses each mode may name', () {
    testWidgets('a SET omits the derived default and says why', (tester) async {
      await open(tester, mode: WarehouseWriteMode.set);

      expect(find.text('Set stock at a warehouse'), findsOneWidget);

      /* THE DEFAULT IS ABSENT FROM WHAT THE MERCHANT CAN PICK, asserted by
         OPENING the picker rather than by reading the closed one: a closed
         dropdown renders only its selected entry, so a `findsNothing` on the
         default's name would pass whether or not it is in the list. */
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();

      expect(
        find.text('Aleppo depot'),
        findsWidgets,
        reason: 'the only settable warehouse is not offered at all',
      );
      expect(
        find.text('Main store · Default'),
        findsNothing,
        reason:
            'the default warehouse is offered for a SET, so the merchant '
            'will meet a refusal the screen could have prevented',
      );

      await tester.tap(find.text('Aleppo depot').last);
      await tester.pumpAndSettle();

      /* AND THE SENTENCE THAT REPLACES THE REFUSAL, which also tells them what
         they CAN do with the default. */
      expect(
        find.textContaining('holds whatever is left over'),
        findsOneWidget,
      );
    });

    testWidgets('a MOVE offers the default at both ends', (tester) async {
      await open(tester, mode: WarehouseWriteMode.move);

      expect(find.text('Move stock between warehouses'), findsOneWidget);

      expect(
        find.byType(DropdownButtonFormField<int>),
        findsNWidgets(2),
        reason: 'a move needs a from and a to',
      );

      /* BOTH ENDS OFFER THE DEFAULT. Opened, for the reason the SET case gives. */
      for (int i = 0; i < 2; i++) {
        await tester.tap(find.byType(DropdownButtonFormField<int>).at(i));
        await tester.pumpAndSettle();

        expect(
          find.text('Main store · Default'),
          findsWidgets,
          reason:
              'picker $i withholds the default from a MOVE, which hides the '
              'only way to record a first pallet — the default holds the '
              'whole stock until something is allocated',
        );
        expect(find.text('Aleppo depot'), findsWidgets, reason: 'picker $i');

        await tester.tap(find.text('Main store · Default').last);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a store with only a default says so instead of showing an '
        'empty picker', (tester) async {
      await open(
        tester,
        mode: WarehouseWriteMode.set,
        warehouses: <Warehouse>[
          warehouse(id: 2, name: 'Main store', isDefault: true),
        ],
      );

      expect(find.textContaining('only a default warehouse'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<int>), findsNothing);

      /* AND THE SAVE IS DISABLED RATHER THAN OFFERED. A button that cannot do
         anything is a button a merchant presses twice. */
      final ElevatedButton save = tester.widget(find.byType(ElevatedButton));
      expect(save.onPressed, isNull);
    });
  });

  group('the figure', () {
    testWidgets('a SET opens at what that warehouse already holds', (
      tester,
    ) async {
      await open(tester, mode: WarehouseWriteMode.set, row: product(held: 6));

      expect(
        find.widgetWithText(TextField, '6'),
        findsOneWidget,
        reason:
            'the field opened empty, so a merchant correcting one unit has to retype '
            'the whole figure',
      );
    });

    testWidgets('a SET of zero is SENT and is not treated as an empty field', (
      tester,
    ) async {
      final Map<String, int>? sent = await open(
        tester,
        mode: WarehouseWriteMode.set,
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '0');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      expect(
        sent,
        isNotNull,
        reason:
            'a quantity of 0 was swallowed, so a merchant cannot empty a shelf — the '
            'server accepts it and deletes the row',
      );
      expect(sent!['quantity'], 0);
      expect(sent['warehouse_id'], 1);
      expect(sent['variant_id'], 0);
    });

    testWidgets('a MOVE of zero is refused with a sentence about the move', (
      tester,
    ) async {
      final Map<String, int>? sent = await open(
        tester,
        mode: WarehouseWriteMode.move,
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '0');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      expect(sent, isNull, reason: 'a move of no units was sent to the server');

      /* NOT "that is not a whole number", which would be false about `0`. */
      expect(find.textContaining('could not be moved'), findsOneWidget);
      expect(find.textContaining('whole number'), findsNothing);
    });

    testWidgets('a blank field is refused as a non-figure', (tester) async {
      final Map<String, int>? sent = await open(
        tester,
        mode: WarehouseWriteMode.set,
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      expect(sent, isNull);
      expect(find.text('Enter a whole number.'), findsOneWidget);
    });

    testWidgets('a variant product sends the variant it was asked about', (
      tester,
    ) async {
      final Map<String, int>? sent = await open(
        tester,
        mode: WarehouseWriteMode.set,
        row: product(variantProduct: true),
        edit: (WidgetTester t) async {
          await t.tap(find.text('The product itself'));
          await t.pumpAndSettle();
          await t.tap(find.text('Large').last);
          await t.pumpAndSettle();
          await t.enterText(find.byType(TextField), '4');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      expect(sent, isNotNull);
      expect(
        sent!['variant_id'],
        71,
        reason:
            'the sheet wrote against the PRODUCT while the merchant was looking at a '
            'variant — a variant sells from its own stock, which is `P04-P4-02` '
            "gap (c)'s whole subject",
      );
      expect(sent['quantity'], 4);
    });
  });

  group('refusals', () {
    testWidgets(
      'the same warehouse at both ends is refused before a round trip',
      (tester) async {
        final Map<String, int>? sent = await open(
          tester,
          mode: WarehouseWriteMode.move,
          edit: (WidgetTester t) async {
            /* THE DESTINATION IS CHANGED TO THE SOURCE, which is the only way a
             merchant reaches this guard: the sheet opens with two different
             warehouses selected. */
            await t.tap(find.byType(DropdownButtonFormField<int>).at(1));
            await t.pumpAndSettle();
            await t.tap(find.text('Aleppo depot').last);
            await t.pumpAndSettle();

            await t.enterText(find.byType(TextField), '3');
            await t.pump();
            await t.tap(find.byType(ElevatedButton));
            await t.pumpAndSettle();
          },
        );

        expect(
          sent,
          isNull,
          reason: 'a move to the same warehouse reached the server',
        );
        expect(find.text('Pick two different warehouses.'), findsWidgets);
      },
    );

    testWidgets('a MOVE with only one warehouse says so instead of answering '
        'about the figure', (tester) async {
      /* **FOUND BY THIS CASE RATHER THAN REASONED OUT.** The sheet used to leave
         its "to" picker unselected and then answer *"enter a whole number"* for
         a figure that was a perfectly good number — a refusal about the wrong
         thing. */
      final Map<String, int>? sent = await open(
        tester,
        mode: WarehouseWriteMode.move,
        warehouses: <Warehouse>[warehouse()],
        defaultWarehouseId: null,
      );

      expect(sent, isNull);
      expect(find.text('Pick two different warehouses.'), findsOneWidget);
      expect(find.textContaining('whole number'), findsNothing);

      final ElevatedButton save = tester.widget(find.byType(ElevatedButton));
      expect(
        save.onPressed,
        isNull,
        reason: 'a move with nowhere to move to is still offered as a button',
      );
    });

    testWidgets("a refused save prints the SERVER's sentence and keeps the "
        'sheet open', (tester) async {
      await open(
        tester,
        mode: WarehouseWriteMode.set,
        refuse: true,
        reason:
            'That would put more units at your warehouses than this '
            'product holds.',
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '99');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      expect(
        find.textContaining('more units at your warehouses'),
        findsOneWidget,
        reason:
            'the sheet printed its own generic sentence over the one the server '
            'sent, so six different refusals read the same',
      );

      /* THE SHEET STAYS OPEN so the merchant can correct the figure they can
         still see, rather than being returned to a list with a toast. */
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('a refusal with no sentence still says something', (
      tester,
    ) async {
      await open(
        tester,
        mode: WarehouseWriteMode.move,
        refuse: true,
        reason: '',
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '2');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      /* AN EMPTY REASON IS NOT A SILENT FAILURE. The server always sends a
         sentence, but a transport failure reaches the same callback, and a sheet
         that showed nothing would look like a dead button. */
      expect(find.text('Those units could not be moved.'), findsOneWidget);
    });
  });

  /* WHAT A SCREEN READER IS TOLD, WHICH THE CENSUS DELIBERATELY DOES NOT ASK.
     `test/a11y/semantics_breadth_census_test.dart` asserts that this file carries
     a MARKER -- its own header calls that a measure of attention, not of defects.
     These two cases are the attention: they drive the tree and read what the
     markers actually say. */
  group('what the sheet announces', () {
    testWidgets('the two MOVE pickers say which is the source', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();

      await open(tester, mode: WarehouseWriteMode.move);

      /* A `DropdownButtonFormField` announces its SELECTED ITEM. Both pickers
         here start on a warehouse of the same store, so without a label of their
         own the two read as two warehouse names with nothing saying which one
         stock leaves -- the one misread on this sheet that loses stock. */
      /* THE DROPDOWNS' OWN NODES, NOT `bySemanticsLabel`. Measured by deleting
         `label:` from the picker: a `bySemanticsLabel` finder stayed GREEN,
         because it matched the VISIBLE `Text` above the field, which is there
         either way -- so that version asserted the sighted labels differ and
         never read the control's name at all. */
      final Finder pickers = find.byType(DropdownButtonFormField<int>);
      expect(pickers, findsNWidgets(2));

      final SemanticsNode from = tester.getSemantics(pickers.at(0));
      final SemanticsNode to = tester.getSemantics(pickers.at(1));

      expect(
        from.label,
        contains('Move from'),
        reason:
            'the SOURCE picker announces only the warehouse it reads, so a '
            'screen reader user is never told which end stock leaves',
      );
      expect(
        to.label,
        contains('Move to'),
        reason: 'the DESTINATION picker announces only the warehouse it reads',
      );

      handle.dispose();
    });

    testWidgets('a refusal is announced and not only painted', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();

      await open(
        tester,
        mode: WarehouseWriteMode.move,
        refuse: true,
        reason: 'That warehouse does not hold that many units.',
        edit: (WidgetTester t) async {
          await t.enterText(find.byType(TextField), '2');
          await t.pump();
          await t.tap(find.byType(ElevatedButton));
          await t.pumpAndSettle();
        },
      );

      final SemanticsNode notice = tester.getSemantics(
        find.ancestor(
          of: find.text('That warehouse does not hold that many units.'),
          matching: find.byType(Semantics),
        ).first,
      );

      expect(
        notice.getSemanticsData().flagsCollection.isLiveRegion,
        isTrue,
        reason:
            'the refusal is painted but not announced, so a blind merchant '
            "presses Save, hears nothing, and cannot tell a refusal from a "
            'write that went through',
      );

      handle.dispose();
    });
  });

  group('the sheet in every combination', () {
    for (final GoldenCombination combination in kFourCombinations) {
      testWidgets('renders and meets the touch guideline (${combination.name})', (
        tester,
      ) async {
        await open(
          tester,
          mode: WarehouseWriteMode.move,
          combination: combination,
        );

        expect(find.byType(ElevatedButton), findsOneWidget);
        expect(tester.takeException(), isNull);

        for (final Finder button in <Finder>[
          find.byType(ElevatedButton),
          find.byType(TextButton).last,
        ]) {
          final Size size = tester.getSize(button);

          expect(
            size.height,
            greaterThanOrEqualTo(kMinInteractiveDimension),
            reason:
                'a control is under the touch guideline in ${combination.name} — '
                '`44.h` resolves to exactly 44.0 on one surface and below it on '
                'another, which is why these are pinned to the constant',
          );
        }
      });
    }
  });
}

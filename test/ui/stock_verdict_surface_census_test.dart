import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// `P2-07-10` / `P4-F116` / `G7` — EVERY SURFACE THAT DECIDES "IS THIS IN STOCK" MUST GO THROUGH
/// THE ONE RULE, AND A FOURTH SURFACE MUST NOT BE ABLE TO ARRIVE WITHOUT ONE.
/// =================================================================================================
///
/// `lib/core/stock/stock_state.dart` is the web's rule
/// (`resources/views/product/list.blade.php:115-129`) transcribed once: read `products.stock_status`
/// only when `track_stock == 0`; for a tracked product ignore that column and compare the live
/// quantity to the per-store threshold. It exists because the column is written **only** from
/// merchant input at create and update and is **never recomputed when stock drains through an
/// order**, so a product sold down to zero still carries `in_stock`.
///
/// THE RULE WAS WRITTEN ONCE AND ADOPTED THREE TIMES, IN THREE SEPARATE PASSES, AND EACH TIME THE
/// SURFACE THAT HAD NOT ADOPTED IT WAS STILL SHIPPING THE ORIGINAL DEFECT:
///
///   * `product_widget.dart` (the list card) and `product_detail_screen.dart` adopted it under
///     `P2-07-10`.
///   * `product_picker_bottom_sheet.dart` — the MANUAL-ORDER picker — did not, and there the stale
///     column was not merely the label but the **selection gate**
///     (`canSelect = stock == 'in_stock' || stock == 'on_backorder'`), so the merchant's own app
///     offered them a sale of goods that were not there. Closed as `P4-F116`.
///   * `product_detail_screen.dart` had adopted the rule and then consumed four states with a
///     three-branch chain, so a variant product fell through to an `else` that printed the RAW
///     column — the literal `in_stock` — to the merchant in both languages.
///
/// Three passes, three surfaces, one rule. The fourth surface is the one this file is for.
///
/// -------------------------------------------------------------------------------------------------
/// THE SAFE SET IS ENUMERATED, NOT THE DANGEROUS ONE. `CLAUDE.md` records a concatenation census
/// keyed on dangerous spellings that reported **one** dynamic raw-SQL site where there were
/// **fifteen**, because a list of dangerous spellings is always short by the one nobody thought
/// of. So this test does not hunt for `== 'in_stock'`, or for any other shape a careless surface
/// might use. It names the four files that may touch the stored column at all, and every other
/// file in `lib/` that mentions it is a finding **by default** — including one written in a
/// spelling nobody has invented yet.
///
/// COMMENTS ARE STRIPPED, AND THAT IS LOAD-BEARING HERE RATHER THAN DEFENSIVE. The three fixes
/// above each left a docblock quoting the defective code verbatim — `canSelect = stock ==
/// 'in_stock'` appears in `product_picker_bottom_sheet.dart` as prose about what it used to do.
/// A census reading comments would therefore be **broken by the commit that fixed the thing it
/// measures**, which is the trap `CLAUDE.md` names eight times. `commentsStripped` keeps string
/// literals (so `'in_stock'` in real code is still found) and blanks comments (so `'in_stock'` in
/// prose is not).
void main() {
  /// The ONE file that owns the rule.
  const ruleFile = 'lib/core/stock/stock_state.dart';

  /// The call every verdict surface must make.
  const ruleCall = 'resolveStockState(';

  /// TWO TIERS, BECAUSE "MAY NAME THE COLUMN" AND "MAY NAME ITS VALUES" ARE DIFFERENT RIGHTS.
  ///
  /// A CARRIER hands the column to something that judges it. It may name `stockStatus` and must
  /// NOT contain any of the column's three values — a file holding `'in_stock'` is either the
  /// rule, an editor, or a surface making a verdict, and there is no fourth reason. That is a
  /// tighter invariant than "is in the allow list", and it is what stops a carrier quietly
  /// becoming a judge.
  ///
  /// `products_screen.dart` WAS FOUND BY THIS CENSUS AND NOT BY ME. The first run reported it as
  /// an offender; reading it showed a single line, `stockStatus: product.stockStatus`, handing
  /// the column (and the threshold) to the card that judges it. So it is a carrier, and the
  /// census doing its job was what forced the classification rather than letting me assume the
  /// set I already had in mind was complete.
  const carriers = <String, String>{
    'lib/core/model/product_model.dart':
        'parses `stock_status` off the wire and serialises it back; a model may carry a column '
            'without judging it',
    'lib/view/screen/product_screen/products_screen.dart':
        'hands `stockStatus` and the per-store threshold to `allProductsListItemWidget`, which is '
            'the surface that judges them',
  };

  /// An EDITOR writes the column from merchant input, so it legitimately names the values too.
  /// It must NOT go through the rule: the rule answers "is this in stock", and an editor asks
  /// "what do you declare it to be", which is the one question the stored column is the right
  /// answer to.
  const editors = <String, String>{
    'lib/view/screen/product_screen/add_new_product_screen.dart':
        'offers the three values as options and writes the chosen one',
    'lib/core/controller/product_controller/add_product_controller.dart':
        "the editor's state and its POST body",
  };

  /// The surfaces that render a stock VERDICT to the merchant. Each must call the rule.
  ///
  /// This list is asserted to be complete in the other direction too, below: a new verdict
  /// surface cannot be added without either calling the rule or appearing here.
  const verdictSurfaces = <String>[
    'lib/view/screen/product_screen/product_widget.dart',
    'lib/view/screen/product_screen/product_detail_screen.dart',
    'lib/view/new_widgets/product_picker_bottom_sheet.dart',
  ];

  /// Any mention of the stored column, in real code.
  final columnMentions = RegExp(
    r"stockStatus|stock_status|'in_stock'|'out_of_stock'|'on_backorder'|"
    r'"in_stock"|"out_of_stock"|"on_backorder"',
  );

  Map<String, String> libCode() {
    final out = <String, String>{};
    for (final File f in libDartFiles()) {
      // The translation maps are the copy, not a verdict, and they necessarily contain every key.
      if (relative(f).startsWith('lib/translations/')) continue;
      out[relative(f)] = commentsStripped(f.readAsStringSync());
    }
    return out;
  }

  test('every file that names the stored column either owns it, writes it, or calls the rule', () {
    final offenders = <String>[];

    libCode().forEach((path, code) {
      if (!code.contains(columnMentions)) return;
      if (path == ruleFile) return;
      if (carriers.containsKey(path)) return;
      if (editors.containsKey(path)) return;
      if (code.contains(ruleCall)) return;

      offenders.add(path);
    });

    expect(
      offenders,
      isEmpty,
      reason: 'These files decide something from `products.stock_status` without going through '
          '`resolveStockState()`:\n  ${offenders.join('\n  ')}\n\n'
          'That column is written ONLY from merchant input at create and update and is NEVER '
          'recomputed when stock drains through an order, so reading it directly tells the '
          'merchant a sold-out product is in stock -- and if the value also gates an action, it '
          'sells goods that are not there (P4-F116). Either call the rule in '
          '`$ruleFile`, or, if the file only HANDS the column to something that judges it, add it '
          'to `carriers` WITH its reason -- and then it may not name any of the three values.',
    );
  });

  /// THE CARRIER RIGHT IS NARROW AND THIS IS WHERE IT IS ENFORCED. A file permitted to name
  /// `stockStatus` because it only passes it along must not start comparing it: the moment it
  /// holds `'in_stock'`, it is making a verdict and belongs on the other side of the line. This
  /// is the assertion that keeps `carriers` from being a loophole rather than a classification.
  test('a carrier may name the column but not its values', () {
    final values = RegExp(
      "'in_stock'|'out_of_stock'|'on_backorder'|"
      r'"in_stock"|"out_of_stock"|"on_backorder"',
    );
    final code = libCode();
    final judging = <String>[];

    carriers.forEach((path, _) {
      final src = code[path];
      if (src == null) return;
      if (src.contains(values)) judging.add(path);
    });

    expect(
      judging,
      isEmpty,
      reason: 'These files are listed as CARRIERS -- permitted to name `stockStatus` only because '
          'they hand it to something that judges it -- and they now hold one of its three '
          'values:\n  ${judging.join('\n  ')}\n\nA file that compares the column is making a '
          'verdict and must call `resolveStockState()` instead.',
    );
  });

  test('each known verdict surface still calls the rule', () {
    final code = libCode();

    for (final path in verdictSurfaces) {
      expect(
        code[path],
        isNotNull,
        reason: '$path is listed as a stock-verdict surface and no longer exists under lib/. If '
            'it was renamed, move the entry; if it was deleted, delete the entry -- do not leave '
            'a stale name here, because a census that silently covers nothing is worse than no '
            'census.',
      );
      expect(
        code[path]!.contains(ruleCall),
        isTrue,
        reason: '$path renders a stock verdict to the merchant and has stopped calling '
            '`resolveStockState()`. All three of this app\'s stock surfaces reached the same '
            'rule by three separate passes, each of which found the un-adopted surface still '
            'shipping the original defect; this is the assertion that stops a fourth pass being '
            'needed.',
      );
    }
  });

  /// THE SAFE SET MUST NOT OUTLIVE ITS REASON. A `permitted` entry for a file that no longer
  /// mentions the column is a licence nobody is using, and the next reader takes it as evidence
  /// that the file is expected to be special. `CLAUDE.md` records the same ratchet shape failing
  /// in exactly this direction in the Laravel repository's known-outcomes gate.
  test('no permitted entry has outlived its reason', () {
    final code = libCode();
    final stale = <String>[];

    for (final entry in <String>[...carriers.keys, ...editors.keys, ruleFile]) {
      final src = code[entry];
      if (src == null) {
        stale.add('$entry (no longer under lib/)');
        continue;
      }
      if (!src.contains(columnMentions)) {
        stale.add('$entry (no longer names the column)');
      }
    }

    expect(
      stale,
      isEmpty,
      reason: 'These entries no longer need to be permitted:\n  '
          '${stale.join('\n  ')}\n\nDelete them, so the safe set keeps meaning what it says.',
    );
  });

  /// A PREMISE, because the two tests above both pass trivially if the stripper eats the literals
  /// or the file walk finds nothing. Both have a failure mode that reads as success.
  test('premise: the census can see real code and cannot see prose', () {
    final code = libCode();

    expect(code.length, greaterThan(50), reason: 'the lib walk found almost nothing');
    expect(
      code[ruleFile],
      contains("'out_of_stock'"),
      reason: 'the stripper blanked a real string literal, so every assertion above is vacuous',
    );
    expect(
      commentsStripped("// canSelect = stock == 'in_stock';\nvar x = 1;"),
      isNot(contains('in_stock')),
      reason: 'the stripper leaves comments in, so the docblocks the three fixes left behind -- '
          'which quote the defective code verbatim -- would be read as the defect itself',
    );
    expect(
      commentsStripped("var s = 'in_stock'; // and a comment\n"),
      contains("'in_stock'"),
    );
  });
}

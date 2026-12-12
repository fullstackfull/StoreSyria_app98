
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/source_tree.dart';

/// THE INVERTED CENSUS — every request call site must take its path from the `API` class.
/// =================================================================================================
///
/// WHY A SECOND CENSUS WHEN `endpoint_contract_test.dart` ALREADY HAS ONE. That file's
/// `nothing bypasses the API class` group hunts for DANGEROUS SPELLINGS: a line matching
/// `endPoint\s*=\s*["']/`, a line matching `(get|post|put|delete|patch)Request\(["']/`, and the
/// literal `/api/`. CLAUDE.md's rule is that a list of dangerous spellings is always short by the
/// one nobody thought of, and **this one is — measured, not argued.** Two mutations, each a real
/// shape, were applied to `customer_repository.dart` and both censuses were run:
///
///   | mutation                                              | dangerous-set | this file |
///   |-------------------------------------------------------|---------------|-----------|
///   | a literal on its own line inside a multi-line call     | **MISSED**    | CAUGHT    |
///   | a literal as the named `endPoint:` argument            | **MISSED**    | CAUGHT    |
///   | a literal assigned to a variable NOT named `endPoint`  | **MISSED**    | CAUGHT    |
///
/// The first is missed because the scan is per-LINE and wants the quote on the same line as the
/// `(`. The second because `multipartRequest` is not in its verb list at all — and the list also
/// names `patchRequest`, which this app does not have. The third because `endPoint` is the only
/// variable name it knows.
///
/// SO THIS FILE ENUMERATES THE SAFE SET INSTEAD. A call site is SAFE only when its endpoint
/// expression is built from `API.` fields and contributes no path text of its own. Anything else
/// — a literal, a concatenation, an interpolation of something that is not an `API` field, a bare
/// variable this file cannot trace back to one — is UNACCOUNTED **by default**, so a spelling
/// nobody thought of fails rather than passes.
///
/// WHY IT MATTERS, and it has already happened once: `order_repository.dart` carried
/// `"/orders/update-status"`, `"/orders/notes/create"` and `"/orders/notes/delete"` as literals.
/// They were absent from this app's contract AND from repo A's manifest — three live endpoints the
/// server had no record of the app calling, which the server could therefore have renamed or
/// deleted with every test in both repositories green and the failure landing on a merchant's
/// phone. `endpoint_contract_test.dart`'s own header records that discovery.
///
/// WHAT IT CANNOT SEE, stated rather than implied:
///   * a path assembled at RUNTIME from data (a response field, remote config). No static census
///     can see that, and nothing in this app does it — `only base_api.dart knows the /api/ base
///     path` in the sibling file is the guard for the absolute-URL form.
///   * a bare identifier whose assignment is in another file or is conditional: the resolver takes
///     the nearest PRECEDING assignment in the same file and gives up after four hops, and an
///     unresolved identifier is reported as UNACCOUNTED rather than assumed safe.
///   * `lib/network/network.dart` itself, which is skipped: it is the transport, and its
///     `String endPoint` is a PARAMETER supplied by the call sites this file checks.
void main() {
  /// Comment stripping that is STRING-AWARE, which the sibling file's `codeLines` is not: it
  /// blanks a line only when the line STARTS with `//`, so a trailing comment survives and a
  /// `//` inside a string literal would blank a real line. CLAUDE.md records eight censuses
  /// satisfied or broken by prose about the thing they measure.
  String stripComments(String src) {
    final out = StringBuffer();
    var i = 0;

    while (i < src.length) {
      final c = src[i];

      if (c == '"' || c == "'") {
        out.write(c);
        i++;
        while (i < src.length) {
          if (src[i] == r'\') {
            out.write(src.substring(i, (i + 2).clamp(0, src.length)));
            i += 2;
            continue;
          }
          out.write(src[i]);
          final ch = src[i];
          i++;
          if (ch == c || ch == '\n') break;
        }
        continue;
      }

      if (src.startsWith('//', i)) {
        var j = src.indexOf('\n', i);
        if (j < 0) j = src.length;
        out.write(' ' * (j - i));
        i = j;
        continue;
      }

      if (src.startsWith('/*', i)) {
        var j = src.indexOf('*/', i + 2);
        j = j < 0 ? src.length : j + 2;
        for (final ch in src.substring(i, j).split('')) {
          out.write(ch == '\n' ? '\n' : ' ');
        }
        i = j;
        continue;
      }

      out.write(c);
      i++;
    }

    return out.toString();
  }

  /// The text between the parentheses of a call whose `(` is at [open]. String-aware, so a `)`
  /// inside a literal does not end the argument list early.
  String argsOf(String src, int open) {
    var depth = 0;

    for (var i = open; i < src.length; i++) {
      final c = src[i];

      if (c == '(') {
        depth++;
      } else if (c == ')') {
        depth--;
        if (depth == 0) return src.substring(open + 1, i);
      } else if (c == '"' || c == "'") {
        i++;
        while (i < src.length && src[i] != c) {
          if (src[i] == r'\') i++;
          i++;
        }
      }
    }

    return src.substring(open + 1);
  }

  /// Top-level comma split, so a `Map<String, String>` or a nested call stays one argument.
  List<String> splitArgs(String a) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;

    for (var i = 0; i < a.length; i++) {
      final c = a[i];

      if (c == '(' || c == '[' || c == '{') {
        depth++;
      } else if (c == ')' || c == ']' || c == '}') {
        depth--;
      } else if (c == '"' || c == "'") {
        i++;
        while (i < a.length && a[i] != c) {
          if (a[i] == r'\') i++;
          i++;
        }
      } else if (c == ',' && depth == 0) {
        parts.add(a.substring(start, i).trim());
        start = i + 1;
      }
    }

    parts.add(a.substring(start).trim());
    return parts.where((p) => p.isNotEmpty).toList();
  }

  final identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  final uriParse = RegExp(r'^Uri\.parse\s*\((.*)\)$', dotAll: true);

  /// Unwrap `Uri.parse(...)`, then replace a bare identifier with the right-hand side of its
  /// NEAREST PRECEDING assignment in the same file.
  ///
  /// NEAREST PRECEDING, not last-in-file: a file with seven methods each assigning `endPoint`
  /// otherwise resolves all seven call sites to the LAST one, which reports six wrong paths and
  /// hides whatever the first six really were. That was a real bug in the first draft of this
  /// scan, caught because `customer_repository.dart` reported the same expression seven times.
  String resolve(String expr, String body, int before) {
    var e = expr.trim();

    for (var hop = 0; hop < 4; hop++) {
      final u = uriParse.firstMatch(e);
      if (u != null) {
        e = u.group(1)!.trim();
        continue;
      }

      if (!identifier.hasMatch(e)) break;

      final assign = RegExp(
        r'(?:^|[;{}\n])[ \t]*(?:final\s+|const\s+|var\s+|String\??\s+|final\s+String\s+)?'
        '${RegExp.escape(e)}'
        r'\s*=\s*([^;]+);',
        dotAll: true,
      );

      RegExpMatch? best;
      for (final m in assign.allMatches(body)) {
        if (m.start < before) best = m;
      }

      if (best == null) break;
      e = best.group(1)!.trim();
    }

    return e;
  }

  /// The literal characters an expression contributes OUTSIDE any `${...}` or `$ident`
  /// interpolation. `'${API.taxListUrl}${API.storeIdUrl}'` contributes nothing; `'/deleteproduct'`
  /// contributes a path.
  String literalText(String expr) {
    final out = StringBuffer();

    for (final m in RegExp(r'''(["'])((?:\\.|(?!\1).)*)\1''', dotAll: true).allMatches(expr)) {
      var s = m.group(2)!;
      s = s.replaceAll(RegExp(r'\$\{[^{}]*\}'), '');
      s = s.replaceAll(RegExp(r'\$[A-Za-z_][A-Za-z0-9_]*'), '');
      out.write(s);
    }

    return out.toString();
  }

  /// The request-initiating constructs, with WHICH argument carries the endpoint. `-1` means a
  /// named `endPoint:` argument; `1` is `http.MultipartRequest('POST', uri)`, whose FIRST
  /// argument is the HTTP METHOD — reading argument 0 there reports `'POST'` as a rogue path,
  /// which is how the first draft produced three false findings.
  const verbs = <String, int>{
    r'(?:NetworkHttps\.)?(?:get|post|put|delete|patch)Request': 0,
    r'(?:NetworkHttps\.)?multipartRequest': -1,
    r'http\.(?:get|post|put|delete|patch|read)': 0,
    r'http\.MultipartRequest': 1,
  };

  final call = RegExp(
    '(${verbs.keys.map((p) => '(?<![A-Za-z0-9_])$p').join('|')})' r'\s*\(',
  );

  /// Classify every request call site under lib/. Returns `(safe, unaccounted)`.
  (List<String>, List<String>) census({String? extraFile, String? extraSource}) {
    final safe = <String>[];
    final unaccounted = <String>[];

    final sources = <String, String>{
      for (final f in libDartFiles())
        if (relative(f) != 'lib/network/network.dart')
          relative(f): f.readAsStringSync(),
      if (extraFile != null) extraFile: extraSource!,
    };

    for (final entry in sources.entries) {
      final src = stripComments(entry.value);

      for (final m in call.allMatches(src)) {
        final name = m.group(1)!;
        var which = 0;
        for (final v in verbs.entries) {
          if (RegExp('^(?:${v.key})\$').hasMatch(name)) {
            which = v.value;
            break;
          }
        }

        final open = src.indexOf('(', m.end - 1);
        final parts = splitArgs(argsOf(src, open));

        String? arg;
        if (which == -1) {
          for (final p in parts) {
            if (p.startsWith('endPoint:')) arg = p.substring('endPoint:'.length).trim();
          }
        } else if (which < parts.length) {
          arg = parts[which];
        }
        arg ??= '<no argument found>';

        final named = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*\s*:\s*(.*)$', dotAll: true).firstMatch(arg);
        if (named != null && !arg.startsWith('http')) arg = named.group(1)!.trim();

        final resolved = resolve(arg, src, m.start);
        final literal = literalText(resolved);
        final line = '\n'.allMatches(src.substring(0, m.start)).length + 1;
        final where = '${entry.key}:$line  $name  ->  $resolved';

        // A path segment contributed by the expression itself: letters right after a slash, or
        // letters at the very start of the literal text. A query fragment such as `?id=` or
        // `&per_page=10` contributes no PATH, which is why the test is not "any letter at all".
        final contributesPath =
            RegExp(r'/[A-Za-z]').hasMatch(literal) || RegExp(r'^[A-Za-z]').hasMatch(literal);

        if (resolved.contains('API.') && !contributesPath) {
          safe.add(where);
        } else {
          unaccounted.add(where);
        }
      }
    }

    return (safe, unaccounted);
  }

  group('every request call site takes its path from the API class', () {
    test('the scan found the call sites, so a green result is not vacuous', () {
      final (safe, unaccounted) = census();

      expect(
        safe.length + unaccounted.length,
        greaterThanOrEqualTo(70),
        reason: 'Only ${safe.length + unaccounted.length} request call sites were found under '
            'lib/. This scan has stopped matching the repository and every assertion below '
            'would pass vacuously. Check whether a request verb was renamed.',
      );
    });

    test('no call site contributes a path of its own', () {
      final (_, unaccounted) = census();

      expect(
        unaccounted,
        isEmpty,
        reason: 'These request call sites build a path that does not come from `API`. Declare it '
            'in lib/utils/base_api.dart, add it to endpoint_contract_test.dart and to '
            'client-endpoints.json, and tell the integrator to regenerate repo A\'s manifest at '
            'tests/Support/ApiContract/manifests/flutter-endpoints.json. A path only this '
            'repository knows about is a route the server can rename with every test in both '
            'repositories green and the failure landing on an installed phone.\n'
            '${unaccounted.join('\n')}',
      );
    });

    /// THE SELF-TEST. A census that cannot catch anything reports the same clean result as a
    /// codebase with nothing to catch, and the two are indistinguishable without this.
    ///
    /// All three shapes below are ones the sibling file's dangerous-spelling scan MISSES, which
    /// is the whole reason this file exists. They are fed in as an extra in-memory source rather
    /// than written to disk, so the check needs no mutation of a tracked file.
    test('it catches the three spellings the dangerous-set scan misses', () {
      for (final probe in <String, String>{
        'a literal assigned to a variable not named endPoint':
            'void f() { String url = "/sneaky/one"; NetworkHttps.getRequest(url); }',
        'a literal on its own line inside a multi-line call':
            'void f() { NetworkHttps.postRequest(\n  "/sneaky/two",\n  {},\n); }',
        'a literal as the named endPoint argument':
            'void f() { NetworkHttps.multipartRequest(endPoint: "/sneaky/three", fields: {}); }',
      }.entries) {
        final (_, unaccounted) = census(
          extraFile: 'probe/${probe.key}.dart',
          extraSource: probe.value,
        );

        expect(
          unaccounted.where((u) => u.contains('sneaky')),
          hasLength(1),
          reason: 'the census did not catch: ${probe.key}',
        );
      }
    });

    /// AND THE OTHER DIRECTION, because a scan that flags everything also reports "clean"
    /// impossible to achieve and would simply be turned off. The shapes this app really uses
    /// must stay SAFE.
    test('it does not flag the shapes this app legitimately uses', () {
      for (final probe in <String, String>{
        'two API fields interpolated together':
            r'void f() { String endPoint = "${API.taxListUrl}${API.storeIdUrl}";'
            ' NetworkHttps.getRequest(endPoint); }',
        'an API field with a query fragment and a record id':
            r'void f() { String endPoint = "${API.customerOrdersUrl}?id=$customerId'
            r'${API.andPageUrl}$page&per_page=10"; NetworkHttps.getRequest(endPoint); }',
        'an API field passed directly':
            'void f() { NetworkHttps.deleteRequest(API.deleteTaxUrl); }',
      }.entries) {
        final (safe, unaccounted) = census(
          extraFile: 'probe/${probe.key}.dart',
          extraSource: probe.value,
        );

        expect(
          unaccounted.where((u) => u.contains('probe/')),
          isEmpty,
          reason: 'the census wrongly flagged a legitimate shape: ${probe.key}',
        );
        expect(safe.where((s) => s.contains('probe/')), hasLength(1));
      }
    });
  });

  // ===============================================================================================
  //  THE OTHER DIRECTION: EVERY DECLARED ENDPOINT HAS A CALLER
  // ===============================================================================================

  /// WHY BOTH DIRECTIONS, AND WHY THIS ONE WAS MISSING. The group above proves no call site invents
  /// a path. It is silent about a path that is DECLARED and called by nothing — and that is a real
  /// shape here rather than a tidiness question: `INV-008`'s seven `customer_shipment*` keys were
  /// on the wire, parsed by nothing, for as long as it took somebody to notice. A constant is the
  /// same failure one layer down. It publishes a dependency to repo A's manifest — the server is
  /// then holding a route open for a client that never calls it — while no test in either
  /// repository says the feature does not exist.
  ///
  /// SAFE SET, NOT A HUNT. The safe set is *declared and referenced somewhere outside this file*.
  /// Anything else is unaccounted BY DEFAULT and has to be named below with a reason, so a
  /// constant added ahead of its caller fails rather than passes.
  ///
  /// IT MEASURES REFERENCES AND NOT REACHABILITY, which is stated rather than implied: a constant
  /// used only by a repository method that nothing calls would pass here. That next layer is what
  /// a human trace is for, and this file cannot do it with a regular expression.
  group('every endpoint the API class declares is used', () {
    /// Declarations that have no reference outside `base_api.dart`, each with the reason it is
    /// allowed to. **Adding to this map is a decision**: the alternative is to delete the constant
    /// or to build the caller, and both are usually right.
    const Map<String, String> declaredWithoutACaller = <String, String>{
      'mainCategoryUrl':
          'a QUERY FRAGMENT (`&maincategory_id=`) and not a path, kept because '
              '`endpoint_contract_test.dart` pins its value and the server still accepts the '
              'parameter. Nothing in lib/ appends it today: the product list filters by category '
              'rather than by main category. Delete it, or build the filter — do not leave it '
              'here silently.',
    };

    ({Map<String, String> declared, Set<String> referenced}) apiCensus() {
      final String apiPath = '${packageRoot().path}/lib/utils/base_api.dart';
      final String api = stripComments(File(apiPath).readAsStringSync());

      final Map<String, String> declared = <String, String>{};
      for (final RegExpMatch m
          in RegExp(r"""static\s+String\s+(\w+)\s*=\s*(['"])(.*?)\2""").allMatches(api)) {
        declared[m.group(1)!] = m.group(3)!;
      }

      final Set<String> referenced = <String>{};
      for (final File f in libDartFiles()) {
        if (f.path == apiPath) continue;

        for (final RegExpMatch m
            in RegExp(r'API\.(\w+)').allMatches(stripComments(f.readAsStringSync()))) {
          referenced.add(m.group(1)!);
        }
      }

      return (declared: declared, referenced: referenced);
    }

    test('PREMISE: both halves of the comparison found something', () {
      final census = apiCensus();

      expect(census.declared.length, greaterThanOrEqualTo(100),
          reason: 'only ${census.declared.length} declarations were parsed out of base_api.dart, '
              'so an empty unaccounted set below would mean nothing. The declaration syntax has '
              'changed, or the comment stripper has blanked the file.');
      expect(census.referenced.length, greaterThanOrEqualTo(80),
          reason: 'only ${census.referenced.length} distinct `API.` references were found under '
              'lib/, so every declaration would read as uncalled. This scan has stopped matching '
              'the repository.');
    });

    test('a declared endpoint with no caller is named or does not exist', () {
      final census = apiCensus();

      final List<String> orphans = census.declared.keys
          .where((String name) => !census.referenced.contains(name))
          .where((String name) => !declaredWithoutACaller.containsKey(name))
          .toList();

      expect(
        orphans,
        isEmpty,
        reason: 'these endpoint constants are declared and called by nothing: '
            '${orphans.join(', ')}. A constant that arrives ahead of its caller publishes a '
            'dependency to repo A\'s manifest for a feature that does not exist, and no test in '
            'either repository says so. Build the caller, delete the constant, or add it to '
            '`declaredWithoutACaller` with the reason.',
      );
    });

    /// THE OTHER DIRECTION OF THE SAME MAP. An exception that has quietly acquired a caller is an
    /// exception nobody will remove, and the list then reads as longer than the truth.
    test('nothing in the exception list has acquired a caller', () {
      final census = apiCensus();

      for (final String name in declaredWithoutACaller.keys) {
        expect(census.declared.containsKey(name), isTrue,
            reason: '`$name` is listed as declared-without-a-caller and is no longer declared at '
                'all. Remove the entry.');
        expect(census.referenced.contains(name), isFalse,
            reason: '`$name` now HAS a caller, so it is an ordinary endpoint. Remove the entry '
                'rather than leaving a list that overstates what is unused.');
      }
    });

    /// THE SELF-TEST. A census that cannot catch anything reads exactly like a clean codebase.
    test('it would catch a constant added ahead of its caller', () {
      final census = apiCensus();

      // A name nothing can reference, measured through the SAME comparison the assertion uses.
      const String invented = 'stockFiguresUrlNotBuiltYet';

      expect(census.referenced.contains(invented), isFalse);
      expect(
        <String>{...census.declared.keys, invented}
            .where((String n) => !census.referenced.contains(n))
            .where((String n) => !declaredWithoutACaller.containsKey(n))
            .toList(),
        <String>[invented],
        reason: 'the comparison does not isolate an uncalled declaration, so the assertion above '
            'cannot fail and is not evidence of anything',
      );
    });
  });
}

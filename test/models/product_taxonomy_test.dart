import 'package:flutter_test/flutter_test.dart';
import 'package:store_go_app/core/model/product_taxonomy.dart';

/// `N-C2` -- THE BRAND AND LABEL PICKER'S VOCABULARY, AND THE THREE-STATE WRITE.
/// =================================================================================================
///
/// THE FIXTURES ARE THE SERVER'S OWN SHAPES, read from `Api\DashboardController::ProductBrandList()`
/// and `ProductLabelList()` and from `ApiResponser::success()` rather than invented here: the list
/// body is `{status: 1, message: 'successfull', data: [...], max_price: 0}` with `data` a JSON
/// ARRAY, a brand row is `{id, name, slug, logo, status, is_popular}` and a label row is
/// `{id, name, slug, status}` -- three keys, because `product_labels` has no `logo` and no
/// `is_popular` column.
///
/// THE HALF THAT IS NOT ABOUT PARSING IS THE REASON THIS FILE EXISTS. `absent` / `present-empty` /
/// `present-owned` are three different requests to the same server rule, and the posted value is
/// the only place the difference is visible. A test that only drove the parser would prove the
/// picker reads the list and say nothing about whether saving a price silently removes a brand.
void main() {
  group('a row from either door', () {
    test('reads the brand shape the door really sends', () {
      final ProductTaxonomyTerm? term = ProductTaxonomyTerm.fromJson(<String, dynamic>{
        'id': 4,
        'name': 'Damascus Steel',
        'slug': 'damascus-steel',
        'logo': 'uploads/brand/4.png',
        'status': 1,
        'is_popular': 1,
      });

      expect(term, isNotNull);
      expect(term!.id, 4);
      expect(term.name, 'Damascus Steel');
      expect(term.isActive, isTrue);
    });

    test('reads the label shape, which has neither logo nor is_popular', () {
      final ProductTaxonomyTerm? term = ProductTaxonomyTerm.fromJson(<String, dynamic>{
        'id': 9,
        'name': 'Clearance',
        'slug': 'clearance',
        'status': 1,
      });

      expect(term, isNotNull);
      expect(term!.id, 9);
      expect(term.name, 'Clearance');
    });

    test('reads status in BOTH spellings, because no cast decides it', () {
      // `product_brands.status` is a `tinyInteger` with no Eloquent cast, so PDO decides: emulated
      // prepares answer `"0"`, native ones `0`. Reading one spelling would have shown every brand
      // as disabled on half the possible server configurations.
      expect(
        ProductTaxonomyTerm.fromJson(<String, dynamic>{'id': 1, 'name': 'A', 'status': 0})!.isActive,
        isFalse,
      );
      expect(
        ProductTaxonomyTerm.fromJson(<String, dynamic>{'id': 1, 'name': 'A', 'status': '0'})!
            .isActive,
        isFalse,
        reason: 'the string spelling of a disabled row read as active, so the picker would offer a '
            'disabled brand with no mark on it',
      );
      expect(
        ProductTaxonomyTerm.fromJson(<String, dynamic>{'id': 1, 'name': 'A', 'status': '1'})!
            .isActive,
        isTrue,
      );
    });

    test('an absent status is ACTIVE, not disabled', () {
      // The column defaults to 1. A missing key marking a working brand "unavailable" is the
      // failure direction that costs the merchant a usable choice.
      expect(
        ProductTaxonomyTerm.fromJson(<String, dynamic>{'id': 1, 'name': 'A'})!.isActive,
        isTrue,
      );
    });

    test('drops a row that could not be chosen', () {
      // An item with no label and an id the server refuses is worse than a row the merchant never
      // sees: they would pick it, lose the whole save to `Brand not found.`, and have nothing to
      // correct on the form.
      for (final dynamic unusable in <dynamic>[
        <String, dynamic>{'id': 0, 'name': 'Zero'},
        <String, dynamic>{'id': -3, 'name': 'Negative'},
        <String, dynamic>{'id': null, 'name': 'No id'},
        <String, dynamic>{'id': 5, 'name': '   '},
        <String, dynamic>{'id': 5},
        <String, dynamic>{'name': 'No id at all'},
        'a string row',
        42,
        null,
        <dynamic>[],
      ]) {
        expect(ProductTaxonomyTerm.fromJson(unusable), isNull,
            reason: 'an unusable row became a choosable item: $unusable');
      }
    });

    test('accepts a string id, because the same driver question applies to it', () {
      expect(ProductTaxonomyTerm.fromJson(<String, dynamic>{'id': '7', 'name': 'A'})!.id, 7);
    });
  });

  group('the list body', () {
    test('parses the door\'s real envelope', () {
      final List<ProductTaxonomyTerm> terms = ProductTaxonomyTerm.listFrom(<String, dynamic>{
        'status': 1,
        'message': 'successfull',
        'data': <dynamic>[
          <String, dynamic>{'id': 2, 'name': 'Aleppo Soap', 'status': 1},
          <String, dynamic>{'id': 3, 'name': 'Bardo', 'status': 0},
        ],
        'max_price': 0,
      });

      expect(terms, hasLength(2));
      expect(terms.map((t) => t.name), <String>['Aleppo Soap', 'Bardo']);
      expect(terms.last.isActive, isFalse,
          reason: 'a disabled brand is LISTED by the door rather than hidden, so that a product '
              'whose brand was since disabled still shows it instead of reading as "no brand"');
    });

    test('keeps the server\'s order and does not re-sort', () {
      // Two sorts of one set is a disagreement waiting to happen: Dart's `compareTo` is UTF-16
      // code-unit order, which puts every Arabic name after every Latin one and matches no MySQL
      // collation, so a bilingual catalogue would be ordered differently in the app than on the
      // web for no reason either screen could explain.
      final List<ProductTaxonomyTerm> terms = ProductTaxonomyTerm.listFrom(<String, dynamic>{
        'status': 1,
        'data': <dynamic>[
          <String, dynamic>{'id': 1, 'name': 'زين'},
          <String, dynamic>{'id': 2, 'name': 'Alpha'},
          <String, dynamic>{'id': 3, 'name': 'أبجد'},
        ],
      });

      expect(terms.map((t) => t.name), <String>['زين', 'Alpha', 'أبجد']);
    });

    test('an empty catalogue is an empty list and NOT an error', () {
      // The door answers `{status: 1, data: []}` for a merchant who has created no brands yet --
      // deliberately, rather than `error()`, which is HTTP 200 with `{status: 0}` and would have
      // arrived as a refusal and shown an error where "no brands yet" belongs.
      expect(
        ProductTaxonomyTerm.listFrom(<String, dynamic>{'status': 1, 'data': <dynamic>[]}),
        isEmpty,
      );
    });

    test('survives every shape that is not a list of rows', () {
      // Laravel serialises an empty Eloquent collection as `[]` and an object as `{}`, and this
      // app has already been bitten by a parser handed the wrong one.
      for (final dynamic body in <dynamic>[
        <String, dynamic>{'status': 1, 'data': <String, dynamic>{}},
        <String, dynamic>{'status': 1, 'data': 'none'},
        <String, dynamic>{'status': 0, 'message': 'Forbidden.'},
        <String, dynamic>{},
        'not json at all',
        null,
      ]) {
        expect(ProductTaxonomyTerm.listFrom(body), isEmpty,
            reason: 'threw or invented rows for: $body');
      }
    });

    test('drops only the unusable rows and keeps the rest', () {
      final List<ProductTaxonomyTerm> terms = ProductTaxonomyTerm.listFrom(<String, dynamic>{
        'status': 1,
        'data': <dynamic>[
          <String, dynamic>{'id': 1, 'name': 'Good'},
          <String, dynamic>{'id': 0, 'name': 'Bad id'},
          'junk',
          <String, dynamic>{'id': 2, 'name': 'Also good'},
        ],
      });

      expect(terms.map((t) => t.id), <int>[1, 2]);
    });
  });

  group('the three-state field -- what is posted', () {
    test('untouched posts NOTHING, which is what keeps a stored brand', () {
      const ProductTaxonomySelection selection = ProductTaxonomySelection.untouched();

      expect(selection.postedValue, isNull);

      final Map<String, String> fields = <String, String>{'name': 'Shirt'};
      selection.writeTo(fields, 'brand_id');

      expect(fields.containsKey('brand_id'), isFalse,
          reason: 'the key was posted for a field nobody touched. `UpdateProduct()` writes what it '
              'is given, so a merchant editing a price would have lost the brand');
      expect(fields, <String, String>{'name': 'Shirt'});
    });

    test('cleared posts the key EMPTY, which is what removes a brand', () {
      const ProductTaxonomySelection selection = ProductTaxonomySelection.cleared();

      expect(selection.postedValue, '');

      final Map<String, String> fields = <String, String>{};
      selection.writeTo(fields, 'brand_id');

      expect(fields, <String, String>{'brand_id': ''},
          reason: 'an empty value is PRESENT to `Request::has()`, which is the only way this API '
              'can be told to clear the column -- `ConvertEmptyStringsToNull` turns it into null '
              'on the far side, so a value test there cannot tell it from an absent key');
    });

    test('a chosen row posts its id', () {
      expect(const ProductTaxonomySelection.term(12).postedValue, '12');

      final Map<String, String> fields = <String, String>{};
      const ProductTaxonomySelection.term(12).writeTo(fields, 'label_id');

      expect(fields, <String, String>{'label_id': '12'});
    });

    test('the three states are three different requests', () {
      // The whole point, stated as one assertion: no two of them post the same thing.
      final Set<String> posted = <String>{
        const ProductTaxonomySelection.untouched().postedValue ?? '<absent>',
        const ProductTaxonomySelection.cleared().postedValue ?? '<absent>',
        const ProductTaxonomySelection.term(1).postedValue ?? '<absent>',
      };

      expect(posted, hasLength(3));
    });

    test('writeTo REMOVES a key an earlier assignment left behind', () {
      // Defensive, and cheap: the composer assembles every other column unconditionally, so a
      // future edit that assigns `brand_id` above this call must not survive an untouched field.
      final Map<String, String> fields = <String, String>{'brand_id': '99'};
      const ProductTaxonomySelection.untouched().writeTo(fields, 'brand_id');

      expect(fields.containsKey('brand_id'), isFalse);
    });
  });

  group('what the picker shows', () {
    final List<ProductTaxonomyTerm> terms = <ProductTaxonomyTerm>[
      const ProductTaxonomyTerm(id: 4, name: 'Damascus Steel', isActive: true),
      const ProductTaxonomyTerm(id: 5, name: 'Retired', isActive: false),
    ];

    test('an untouched field shows the product\'s own stored row', () {
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.untouched(),
          storedId: 4,
          terms: terms,
        ),
        terms.first,
      );
    });

    test('an untouched field on a product with no brand shows the "none" row', () {
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.untouched(),
          storedId: null,
          terms: terms,
        ),
        ProductTaxonomyTerm.none,
      );
    });

    test('an untouched field whose stored row is NOT in the list shows nothing at all', () {
      // THE STATE THAT HAS TO BE ITS OWN: a brand that was deleted, or that this list does not
      // cover, or a list that was refused outright. Rendering `none` would claim the product has
      // no brand -- a claim this app cannot make -- and the honest answer is the hint, with the
      // key omitted on save so the column is left exactly as it is.
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.untouched(),
          storedId: 77,
          terms: terms,
        ),
        isNull,
      );
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.untouched(),
          storedId: 4,
          terms: const <ProductTaxonomyTerm>[],
        ),
        isNull,
        reason: 'with a refused or empty list there is no row to show, and inventing one would '
            'feed `DropdownButtonFormField` a value that matches no item -- which is an assertion '
            'failure, not a blank field',
      );
    });

    test('a cleared field shows the "none" row even when a brand is stored', () {
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.cleared(),
          storedId: 4,
          terms: terms,
        ),
        ProductTaxonomyTerm.none,
      );
    });

    test('a chosen field shows that row, and a disabled one is still choosable', () {
      expect(
        ProductTaxonomySelection.displayTerm(
          selection: const ProductTaxonomySelection.term(5),
          storedId: 4,
          terms: terms,
        ),
        terms.last,
      );
    });

    test('picking the "none" row CLEARS rather than leaving the field alone', () {
      expect(
        ProductTaxonomySelection.fromPicked(ProductTaxonomyTerm.none),
        const ProductTaxonomySelection.cleared(),
      );
      expect(
        ProductTaxonomySelection.fromPicked(null),
        const ProductTaxonomySelection.cleared(),
        reason: 'a dropdown that hands back null has still been INTERACTED with, so treating it as '
            'untouched would make removing a brand impossible -- which is the live web defect this '
            'field exists to avoid repeating');
      expect(
        ProductTaxonomySelection.fromPicked(terms.first),
        const ProductTaxonomySelection.term(4),
      );
    });
  });
}

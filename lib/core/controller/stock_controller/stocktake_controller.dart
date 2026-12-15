import 'package:get/get.dart';
import 'package:store_go_app/config/repository/stocktake_repository.dart';
import 'package:store_go_app/core/model/stocktake_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// `INV-003` — the stocktake screen's state, its read and its two writes.
///
/// **THE THREE OUTCOMES ARE KEPT APART, AND THAT IS THE WHOLE DESIGN HERE.**
/// `ApiResponser::error()` answers HTTP **200** with `status: 0`, so a refusal
/// and a success arrive down the same pipe — and several different facts arrive
/// as `status: 0`:
///
///   1. **not permitted** — `outcome: not_authorised`, the gate,
///   2. **no store selected** — `outcome: no_store`, an operator who has chosen
///      no merchant,
///   3. **the count was stale** — `outcome: figure_moved`, which is not a
///      failure of the app or the network but a fact about the shelf, and the
///      refusal carries the NEW figure so the merchant can count again.
///
/// All of them are reported in the SERVER's words ([writeMessage] /
/// [errorMessage]), never flattened into one generic sentence. The alternative
/// has already cost this project: the segment tier door's first Flutter half
/// wrote the server's sentence into a field no view read, so five different
/// refusals all printed one *"could not save"*. `denial_not_empty_success_test`
/// is the census that catches that shape.
///
/// **A SUCCESS IS ALSO NOT ONE FACT.** `counted` and `adjusted` moved the
/// column; `unchanged` is a count that AGREED and wrote nothing. The screen must
/// say which, so [writeOutcome] is kept beside [writeSuccess] — a controller that
/// reported only "saved" would tell a merchant their figure had been updated
/// when it had not needed to be.
class StocktakeController extends GetxController {
  StocktakeController({StocktakeRepository? repository, this.focusProductId})
    : _repository = repository ?? StocktakeRepository();

  final StocktakeRepository _repository;

  /// Set when the screen was opened from one product, so that product's rows are
  /// the ones shown.
  ///
  /// **FILTERED ON THE CLIENT AND NOT BY A QUERY PARAMETER, WHICH IS DELIBERATE
  /// AND IS A NARROWER CONTRACT THAN THE WAREHOUSE SCREEN'S.** That door takes
  /// `?product_id=`; this one does not, because the read door's whole purpose is
  /// a walk of the shelf and adding a parameter the server must also honour is a
  /// contract surface for one screen's convenience. A merchant arriving from one
  /// product sees that product's rows out of the page that holds it.
  final int? focusProductId;

  final Rx<StocktakePage> page = StocktakePage.empty.obs;

  final RxBool isLoading = false.obs;
  final RxBool isLoadingMore = false.obs;

  /// The reason a LOAD was refused, in the server's own words where it gave any.
  final RxString errorMessage = ''.obs;

  /// A write is in flight. SEPARATE FROM [isLoading] because the two mean
  /// different things to the screen: a load replaces the list, a write must
  /// leave it on screen and only disable the control that started it.
  final RxBool isSaving = false.obs;

  /// **THE REASON A WRITE WAS REFUSED, IN THE SERVER'S OWN WORDS.**
  ///
  /// Kept apart from [errorMessage] so a refused SAVE cannot be mistaken for a
  /// failed LOAD — the rows on screen are still good, and blanking them would
  /// tell the merchant the opposite.
  final RxString writeMessage = ''.obs;

  /// What the last write actually did, in the server's words. Empty when nothing
  /// has been written this session.
  final RxString writeSuccess = ''.obs;

  /// The machine-readable outcome of the last write, which the screen reads to
  /// tell a count that MOVED the figure from one that merely agreed with it.
  final RxString writeOutcome = ''.obs;

  /// Whether the server would admit a write from this principal at all. The read
  /// door answers it with the same three gate limbs the write handlers use.
  bool get mayWrite => page.value.mayWrite;

  bool get hasAnything => page.value.products.isNotEmpty;

  /// The rows to paint: the whole page, or one product's when the screen was
  /// opened from it.
  List<StocktakeProduct> get products {
    final int? focus = focusProductId;

    if (focus == null || focus <= 0) return page.value.products;

    return page.value.products
        .where((product) => product.productId == focus)
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    if (!hasAnything) {
      isLoading.value = true;
    }

    errorMessage.value = '';

    await _load(page: 1, append: false);

    isLoading.value = false;
  }

  /// The next page, appended. A no-op while one is in flight or when the server
  /// has said this is the last page — a list that asks for page 4 of 3 gets an
  /// empty answer and looks like a failure.
  Future<void> loadMore() async {
    if (isLoadingMore.value || isLoading.value) return;
    if (!page.value.hasMore) return;

    isLoadingMore.value = true;

    await _load(page: page.value.page + 1, append: true);

    isLoadingMore.value = false;
  }

  Future<void> _load({required int page, required bool append}) async {
    try {
      final response = await _repository.lines(page: page);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            /* THE REASON IS KEPT even when rows are already on screen: a
               merchant who pulls to refresh and is refused must be told why, and
               the rows they can see are the ones from before the refusal rather
               than evidence that nothing went wrong. */
            errorMessage.value = apiMessage(data, fallback: 'stocktake_failed'.tr);
            return;
          }

          final StocktakePage answer = StocktakePage.fromJson(data);

          this.page.value = append
              ? this.page.value.followedBy(answer)
              : answer;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('stocktake fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'stocktake_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('stocktake fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }
  }

  /// RECORD A COUNT: the merchant counted the shelf and there are [counted].
  ///
  /// [shown] must be the `recorded` figure the screen displayed, unchanged. It
  /// is the write's PREDICATE: the server applies the count only while the column
  /// still holds it, so a count against a figure a sale has moved is refused with
  /// `figure_moved` and handed the new one. Passing anything else — a locally
  /// computed figure, or the counted value — would silently overwrite that sale.
  ///
  /// Answers whether the write was ACCEPTED, so a sheet can close on true and
  /// stay open with [writeMessage] showing on false. **A count that AGREED
  /// answers true**: it did the job the merchant came to do, and
  /// [writeOutcome] is what says the column did not move.
  Future<bool> count({
    required int productId,
    required int counted,
    required int shown,
    int variantId = 0,
    String? note,
  }) => _write(
    () => _repository.count(
      productId: productId,
      counted: counted,
      shown: shown,
      variantId: variantId,
      note: note,
    ),
    fallback: 'stocktake_count_failed'.tr,
    confirmation: 'stocktake_count_done'.tr,
  );

  /// ADJUST A FIGURE: units were damaged, lost, found or put back.
  ///
  /// [delta] is SIGNED — three damaged is `-3` — and [reason] must come from
  /// [StocktakePage.adjustmentReasons], which is the set the server will accept.
  ///
  /// **NO `shown` HERE, AND THE ASYMMETRY IS THE POINT.** A count is a statement
  /// about an absolute figure and is therefore only meaningful against the figure
  /// the merchant saw. An adjustment is a statement about a CHANGE — two were
  /// broken, whatever the shelf held — so it stays true if a sale happened
  /// meanwhile and the server applies it as a delta with its own floor at zero.
  Future<bool> adjust({
    required int productId,
    required int delta,
    required String reason,
    int variantId = 0,
    String? note,
  }) => _write(
    () => _repository.adjust(
      productId: productId,
      delta: delta,
      reason: reason,
      variantId: variantId,
      note: note,
    ),
    fallback: 'stocktake_adjust_failed'.tr,
    confirmation: 'stocktake_adjust_done'.tr,
  );

  /// THE ONE WRITE PATH BOTH DOORS TAKE.
  ///
  /// Two methods calling one body rather than two bodies, for the reason the
  /// server's own controller gives for sharing its gate: two places to handle a
  /// refusal is two places for the handling to drift, and the HANDLING is what
  /// the `status: 0`-on-HTTP-200 envelope makes easy to get wrong.
  ///
  /// **THE PAGE IS REPAINTED FROM THE WRITE'S OWN ANSWER AND NOT BY REFETCHING.**
  /// The server sends the post-write figures precisely so the app need not ask
  /// again; asking would spend a request and could answer a page that has since
  /// moved. **A REFUSAL CARRYING A LINE REPAINTS TOO**, which is the half a reader
  /// would not expect: `figure_moved` is refused and its line holds the figure
  /// that is really there, so repainting it is how the merchant's next count is
  /// typed against the truth rather than against the stale number they are
  /// looking at.
  Future<bool> _write(
    Future<Result<Map<String, dynamic>>> Function() call, {
    required String fallback,
    required String confirmation,
  }) async {
    if (isSaving.value) return false;

    isSaving.value = true;
    writeMessage.value = '';
    writeSuccess.value = '';
    writeOutcome.value = '';

    bool accepted = false;

    try {
      final response = await call();

      response.fold(
        onSuccess: (data) {
          final StocktakeWriteResult result = StocktakeWriteResult.fromJson(
            data,
          );

          writeOutcome.value = result.outcome;

          if (result.line.productId > 0) {
            page.value = page.value.withWrite(result);
          }

          if (apiRefused(data)) {
            /* THE SERVER'S SENTENCE, NOT A GENERIC ONE. Each refusal has its own
               — the figure moved, you do not have that many to remove, choose a
               reason — and they send a merchant to different places. */
            writeMessage.value = apiMessage(data, fallback: fallback);

            return;
          }

          /* THE SERVER'S OWN CONFIRMATION WHERE IT GAVE ONE. `ApiResponser` puts
             a sentence on a success too, and printing ours over theirs would
             mean a merchant reading one of two different confirmations depending
             on which half of the stack was updated last. */
          writeSuccess.value = apiMessage(data, fallback: confirmation);
          accepted = true;
        },
        onFailure: (reason, message, errors) {
          AppLog.d('stocktake write failed: $message');
          writeMessage.value = failureMessage(reason, message, fallback);
        },
      );
    } catch (e) {
      AppLog.d('stocktake write threw: $e');
      writeMessage.value = 'connection_failed'.tr;
    }

    isSaving.value = false;

    return accepted;
  }
}

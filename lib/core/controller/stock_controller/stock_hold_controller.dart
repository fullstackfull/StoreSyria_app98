import 'package:get/get.dart';
import 'package:store_go_app/config/repository/stock_hold_repository.dart';
import 'package:store_go_app/core/model/stock_hold_model.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/app_log.dart';

/// The answer to one write, which is NOT the same question as "did the request succeed".
///
/// A release of a reservation that had already ended is `ok: true` with a different sentence, and a
/// refusal is `ok: false` with the server's own sentence. Both arrive as HTTP 200, so a caller that
/// switched on the transport would call the first an error and the second a success.
class StockHoldOutcome {
  const StockHoldOutcome(this.ok, this.message);

  final bool ok;

  /// Always the SERVER's sentence when there is one. The ten refusals and both release outcomes are
  /// composed from one vocabulary with the merchant's locale — `StockHolds::refusalPhrase()` and
  /// `StockHoldPayload::outcome()` — which is the same vocabulary the browser reads, so a merchant
  /// who tries the phone and then the browser is told the same thing. A client-side paraphrase is
  /// how one refusal comes to have two wordings.
  final String message;
}

/// `INV-002` — RESERVED STOCK ON THE PHONE: what is held, release it, reserve more.
///
/// -----------------------------------------------------------------------------------------------
/// A REFUSAL ARRIVES AT `onSuccess`, SO IT IS CHECKED THERE
/// -----------------------------------------------------------------------------------------------
///
/// `ApiResponser::error()` answers HTTP **200** with `{"status": 0}`; 401 has to be passed
/// explicitly and these three doors deliberately never pass it, because this app force-clears its
/// session on a 401 and a driver's token touching a stock door would log a merchant out of
/// everything. So the transport succeeds while the operation does not, and `apiRefused(data)` is the
/// first question every closure below asks.
///
/// THE READ AND THE WRITES ARE GATED ON DIFFERENT PERMISSIONS — `Manage Products` and
/// `Edit Products` — so "I can see this list and I am refused when I act" is an ORDINARY state here
/// rather than a hypothetical, and the screen has to render it as information instead of a fault.
///
/// -----------------------------------------------------------------------------------------------
/// ERROR BEFORE EMPTY
/// -----------------------------------------------------------------------------------------------
///
/// A failed fetch also leaves the list empty. Telling a merchant that nothing is reserved when the
/// request failed is the worst lie this screen could tell: they would go on to sell units that are
/// promised to somebody. So [errorMessage] is kept separately from an empty list, and the screen
/// renders it first.
class StockHoldController extends GetxController {
  StockHoldController({StockHoldRepository? repository, this.productId})
      : _repository = repository ?? StockHoldRepository();

  final StockHoldRepository _repository;

  /// When set, the screen is showing ONE product's lines rather than the store's held lines.
  final int? productId;

  final Rx<StockHoldSnapshot> snapshot = StockHoldSnapshot.empty.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  /// The row a release is in flight for, or 0. Per row rather than one screen-wide flag so a
  /// merchant releasing one reservation can still read the rest of the list.
  final RxInt releasingId = 0.obs;

  final RxBool isPlacing = false.obs;

  bool get hasAnything =>
      snapshot.value.holds.isNotEmpty || snapshot.value.lines.isNotEmpty;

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

    try {
      final response = await _repository.holds(productId: productId);

      response.fold(
        onSuccess: (data) {
          if (apiRefused(data)) {
            // A 200 carrying `status: 0` — most often `Manage Products` withheld, in which case
            // the server's own sentence is the honest thing to print.
            if (!hasAnything) {
              errorMessage.value = apiMessage(
                data,
                fallback: 'stock_holds_failed'.tr,
              );
            }
            return;
          }

          snapshot.value = StockHoldSnapshot.fromJson(data);
        },
        onFailure: (reason, message, errors) {
          AppLog.d('stock holds fetch failed: $message');

          if (!hasAnything) {
            errorMessage.value = failureMessage(
              reason,
              message,
              'stock_holds_failed'.tr,
            );
          }
        },
      );
    } catch (e) {
      AppLog.d('stock holds fetch threw: $e');

      if (!hasAnything) {
        errorMessage.value = 'connection_failed'.tr;
      }
    }

    isLoading.value = false;
  }

  /// END ONE RESERVATION.
  ///
  /// THE LIST IS RE-READ RATHER THAN EDITED IN PLACE. Releasing units changes every figure on the
  /// line — `held`, `available` and `over_committed` all move — and this client computes none of
  /// them, by design: `INV-002` asks for a single source for the three quantities and an
  /// arithmetic shortcut here would be the second copy its census exists to find. So a successful
  /// release costs one extra request and the figures stay the server's.
  Future<StockHoldOutcome> release(int holdId) async {
    if (holdId <= 0) {
      return StockHoldOutcome(false, 'stock_hold_release_failed'.tr);
    }

    releasingId.value = holdId;

    try {
      final response = await _repository.release(holdId);

      final StockHoldOutcome outcome = await _settle(
        response,
        fallback: 'stock_hold_release_failed'.tr,
      );

      return outcome;
    } catch (e) {
      AppLog.d('stock hold release threw: $e');

      return StockHoldOutcome(false, 'connection_failed'.tr);
    } finally {
      releasingId.value = 0;
    }
  }

  /// RESERVE UNITS FOR SOMETHING.
  ///
  /// Every field rule lives in [StockHoldPlacement.body] and in the server's own service; this
  /// method adds none of its own, so a refusal the merchant can act on is the server's sentence and
  /// not a guess made here about which field was wrong.
  Future<StockHoldOutcome> place({
    required int productId,
    required int variantId,
    required int quantity,
    required String holderType,
    required String holderId,
    required String expiresAt,
    String? note,
  }) async {
    isPlacing.value = true;

    try {
      final response = await _repository.place(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
        holderType: holderType,
        holderId: holderId,
        expiresAt: expiresAt,
        note: note,
      );

      return await _settle(response, fallback: 'stock_hold_place_failed'.tr);
    } catch (e) {
      AppLog.d('stock hold place threw: $e');

      return StockHoldOutcome(false, 'connection_failed'.tr);
    } finally {
      isPlacing.value = false;
    }
  }

  /// The shared tail of both writes: read the envelope, re-read the list on success.
  ///
  /// `Result.fold` IS SYNCHRONOUS, so the reload cannot be awaited inside it without the closure
  /// returning a future nobody holds. The flag is set inside and the reload awaited after — which
  /// is also the order a merchant experiences: the sentence is true the moment the server said it,
  /// and the figures catch up.
  Future<StockHoldOutcome> _settle(
    Result<Map<String, dynamic>> response, {
    required String fallback,
  }) async {
    StockHoldOutcome outcome = StockHoldOutcome(false, fallback);
    bool reload = false;

    response.fold(
      onSuccess: (data) {
        if (apiRefused(data)) {
          outcome = StockHoldOutcome(false, apiMessage(data, fallback: fallback));
          return;
        }

        // BOTH RELEASE OUTCOMES ARE A SUCCESS and differ only in words, so the envelope's own
        // sentence is used as it stands: "Stock released." or "That reservation had already
        // ended." A client that treated the second as a failure would teach merchants to distrust
        // a button that worked.
        outcome = StockHoldOutcome(true, apiMessage(data, fallback: fallback));
        reload = true;
      },
      onFailure: (reason, message, errors) {
        AppLog.d('stock hold write failed: $message');
        outcome = StockHoldOutcome(false, failureMessage(reason, message, fallback));
      },
    );

    if (reload) {
      await load();
    }

    return outcome;
  }
}

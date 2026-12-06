import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:store_go_app/config/repository/review_repository.dart';
import 'package:store_go_app/core/model/get_user_review_model.dart';
import 'package:store_go_app/core/model/review_model.dart';
import 'package:store_go_app/utils/constant.dart';
import 'package:store_go_app/utils/prefer.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';
import 'package:store_go_app/network/result.dart';

class AddReviewController extends GetxController {
  ReviewRepository reviewRepository = ReviewRepository();
  TextEditingController nameController = TextEditingController();
  TextEditingController titleController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  RxList<Users> userList = <Users>[].obs;
  RxString userValue = ''.obs;
  RxString userId = ''.obs;
  RxDouble rate = 4.0.obs;
  RxBool isStatus = true.obs;
  RxString status = '1'.obs;
  RxString imageBaseUrl = ''.obs;
  GetReviewUser? getReviewUser;
  ReviewModel? reviewModel;
  RxList<ReviewData> reviewList = <ReviewData>[].obs;
  final RxBool isReviewLoading = false.obs;
  final RxBool isAddReviewLoading = false.obs;

  /// Why an error field is needed here when `reviewList` already exists.
  ///
  /// `/reviewlist` carries `?store_id=` (review_repository.dart:14), so it is
  /// one of the admin-API sites repo A now answers 403 on when the store is
  /// not the caller's. The old `onFailure` cleared `reviewList` and did
  /// nothing else -- no toast, no state -- and `_buildReviewsList`
  /// (product_detail_screen.dart:801) renders `'no_reviews_yet'.tr` for an
  /// empty list. So a 403 arrived as the confident claim "No reviews yet":
  /// a denial rendered as an empty SUCCESS, which is worse than an error,
  /// because the merchant has no reason to doubt it or retry.
  ///
  /// An empty list cannot carry the distinction on its own -- "no rows" and
  /// "not allowed to see the rows" are the same empty list -- so the reason
  /// is held separately and the view branches on it before the empty state.
  final RxString reviewErrorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    userId.value = Prefs.getUserID();

    userValue.value = Prefs.getString("name") ?? '';
  }

  // Future<void> getReviewUserData() async {
  //  // Loader.showLoader();
  //
  //   final response = await reviewRepository.getReviewUserData();
  //
  //   //Loader.hideLoader();
  //
  //   response.fold(
  //     onSuccess: (data) {
  //       if (data['status'] == 1) {
  //         reviewModel = ReviewModel.fromJson(data);
  //
  //         reviewList.assignAll(reviewModel?.data ?? []);
  //
  //         imageBaseUrl.value = Prefs.getString(AppConstant.imageUrl);
  //       } else {
  //         reviewList.clear();
  //         imageBaseUrl.value = Prefs.getString(AppConstant.imageUrl);
  //       }
  //     },
  //     onFailure: (reason, message, validationErrors) {
  //       //commonToast(message);
  //     },
  //   );
  // }

  Future<void> getReviewData(String id) async {
    try {
      isReviewLoading.value = true;

      final response = await reviewRepository.getReviewData(id);

      response.fold(
        onSuccess: (data) {
          if (data['status'] == 1) {
            reviewErrorMessage.value = '';

            reviewModel = ReviewModel.fromJson(data);

            reviewList.assignAll(reviewModel?.data ?? []);

            imageBaseUrl.value = Prefs.getString(AppConstant.imageUrl);
          } else {
            // إذا ما في reviews -- a real, authorized "no rows" answer, so the
            // empty state below is the truthful rendering and the error is
            // cleared rather than left over from an earlier attempt.
            reviewErrorMessage.value = '';
            reviewList.clear();
          }
        },
        onFailure: (reason, message, validationErrors) {
          // 403 (and every other failure) must not masquerade as "no reviews".
          // `message` is already the per-status wording the network layer
          // chose -- action_not_permitted for a 403, session_expired for a
          // 401, too_many_requests for a 429 -- so it is translated and does
          // not need a fallback here.
          reviewErrorMessage.value = message;
          reviewList.clear();
        },
      );
    } catch (e) {
      reviewErrorMessage.value = 'error_occurred'.tr;
      reviewList.clear();
    } finally {
      isReviewLoading.value = false;
    }
  }

  /// WHICH reviews have a moderation write in flight, by id.
  ///
  /// A SET AND NOT A SINGLE BOOL, because the control sits on every row: one flag would disable
  /// the whole list while one review was being toggled, and a merchant working through a page of
  /// reviews would be stopped after each tap. It also guards the double tap -- the endpoint is a
  /// TOGGLE, so two taps that both reach the server leave the review where it started while the
  /// merchant believes they changed it.
  final RxSet<String> moderatingReviewIds = <String>{}.obs;

  bool isModerating(String reviewId) => moderatingReviewIds.contains(reviewId);

  /// Publish or hide one review, then re-read the list.
  ///
  /// THE DRAFT THIS REPLACES WAS COMMENTED OUT AND WOULD HAVE BEEN WRONG. It toasted
  /// `data['data']?['message'] ?? ... ?? "Success"` on every `onSuccess`, and this API refuses at
  /// HTTP 200 with `{status: 0}` -- `ApiResponser::error()` -- so a refused toggle would have shown
  /// a green message and the list would have been re-read unchanged. `apiRefused` is the predicate
  /// `deleteReviewData` already uses for the same reason.
  ///
  /// RE-READ RATHER THAN FLIP LOCALLY. The handler reads the stored row and writes the other
  /// value, so the authority for the new state is the row, not this client's arithmetic -- and a
  /// local flip after a refusal would show the merchant a state the storefront does not have.
  Future<void> toggleReviewVisibility({
    required String reviewId,
    required String productId,
  }) async {
    if (reviewId.trim().isEmpty || isModerating(reviewId)) return;

    moderatingReviewIds.add(reviewId);

    try {
      final response = await reviewRepository.changeReviewStatus(reviewId);

      await response.fold(
        onSuccess: (Map<String, dynamic> data) async {
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'review_visibility_failed'.tr),
            );
            return;
          }

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'review_visibility_updated'.tr),
          );

          await getReviewData(productId);
        },
        onFailure: (
          FailureReason reason,
          String message,
          Map<String, dynamic>? validationErrors,
        ) async {
          /// A REFUSAL IS NOT A FAULT. The write is gated on `Edit Testimonial` while the list
          /// beside it needs only `Manage Testimonial`, so a staff member can legitimately read
          /// the reviews and be refused the toggle -- and the server's own sentence is the only
          /// honest thing to say about that.
          commonToast(
            type: AppSnackBarType.error,
            failureMessage(reason, message, 'review_visibility_failed'.tr),
          );
        },
      );
    } finally {
      moderatingReviewIds.remove(reviewId);
    }
  }

  Future<void> deleteReviewData({
    required String reviewId,
    required String productId,
  }) async {
    final response = await reviewRepository.deleteReviewData(reviewId);
    response.fold(
      onSuccess: (data) async {
        /* WS K. THE BACKEND REFUSES AT HTTP 200, so a refusal lands HERE, not in
         `onFailure`. Without this the merchant got a green "Deleted" for an
         operation the server declined. */
        if (apiRefused(data)) {
          commonToast(
            type: AppSnackBarType.error,
            apiMessage(data, fallback: 'failed_to_delete'.tr),
          );
          return;
        }

        commonToast(
          type: AppSnackBarType.success,
          apiMessage(data, fallback: "Deleted"),
        );

        await getReviewData(productId);
      },
      onFailure: (reason, message, validationErrors) {
        commonToast(type: AppSnackBarType.error, message);
      },
    );
  }

  Future<void> addReview({
    required bool isUpdate,
    required String userId,
    required String id,
    required String reviewId,
    required String title,
    required String description,
    required String categoryId,
    required String productId,
    required String rating,
    required String status,
  }) async {
    try {
      isAddReviewLoading.value = true;

      final response = await reviewRepository.addReviewData(
        isUpdate: isUpdate,
        userId: userId,
        title: title,
        reviewId: reviewId,
        description: description,
        categoryId: categoryId,
        productId: productId,
        rating: rating,
        status: status,
      );

      response.fold(
        onSuccess: (data) async {
          /* WS K. `Get.back()` below closes the sheet. On a refusal the merchant's
             typed review was dismissed along with it, with a green toast. */
          if (apiRefused(data)) {
            commonToast(
              type: AppSnackBarType.error,
              apiMessage(data, fallback: 'error_occurred'.tr),
            );
            return;
          }

          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: "Success"),
          );

          await getReviewData(productId);

          Get.back();
        },
        onFailure: (reason, message, validationErrors) {
          commonToast(type: AppSnackBarType.error, message);
        },
      );
    } catch (e) {
      log('addReview error: $e');
    } finally {
      isAddReviewLoading.value = false;
    }
  }
}

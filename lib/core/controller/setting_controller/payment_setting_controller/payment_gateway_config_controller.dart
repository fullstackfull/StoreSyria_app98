import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:store_go_app/config/repository/payment_setting_repository.dart';
import 'package:store_go_app/core/model/payment_gateway_config.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/pick_file.dart';
import 'package:store_go_app/view/widget/common_snak_bar_widget.dart';

/// Load, edit and save ONE store payment method's configuration.
///
/// One controller per gateway, created with the gateway it is for (`Get.put(..., tag: kind.key)`),
/// because the three forms hold different fields and a shared instance would carry Stripe's
/// credentials into the COD form's save.
class PaymentGatewayConfigController extends GetxController {
  PaymentGatewayConfigController({
    required this.kind,
    PaymentSettingRepository? repository,
  }) : repository = repository ?? PaymentSettingRepository();

  final PaymentGatewayKind kind;
  final PaymentSettingRepository repository;

  final TextEditingController infoController = TextEditingController();
  final TextEditingController publishableKeyController =
      TextEditingController();

  /// Starts and stays EMPTY unless the merchant types a new key. An empty box means "keep the
  /// stored one", which is why [stored] has to hold the real value -- see
  /// `PaymentGatewayConfig.secretKey`.
  final TextEditingController secretKeyController = TextEditingController();

  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxBool enabled = false.obs;

  /// The configuration as the server last reported it. The save sends this, with the form's edits
  /// folded in, so untouched fields are re-sent unchanged rather than blanked.
  final Rx<PaymentGatewayConfig> stored =
      Rx<PaymentGatewayConfig>(PaymentGatewayConfig.empty);

  /// A locally picked badge image, not yet uploaded.
  final RxString pickedImagePath = ''.obs;

  /// A FAULT -- something went wrong and retrying may help. Renders as an error state with a retry.
  final RxString errorMessage = ''.obs;

  /// A REFUSAL -- the server will not let this caller administer store settings (403 from
  /// `refuseUnlessMayAdministerStoreSettings`). A refusal is not a fault and must not read as one:
  /// offering "retry" to a staff member who will never hold `Manage Setting` is the dishonesty
  /// `failureMessage` exists to end. The form goes read-only and says why.
  final RxString refusal = ''.obs;

  /// Something the server said that is neither of the above -- most often its own
  /// `... Setting Data not found!`, which a store that has never saved payment settings gets and
  /// which means "nothing configured yet", not "broken". Shown as a quiet notice above a usable
  /// form rather than swallowed.
  final RxString notice = ''.obs;

  bool get isReadOnly => refusal.value.isNotEmpty;

  /// Whether a Stripe save would be rejected for want of credentials. Client-side, and it mirrors
  /// the server's own rule: required only when the gateway is being turned ON, and an
  /// already-stored secret counts as supplied.
  bool get stripeCredentialsMissing {
    if (!kind.carriesStripeKeys || !enabled.value) return false;

    final bool hasPublishable =
        publishableKeyController.text.trim().isNotEmpty;
    final bool hasSecret = secretKeyController.text.trim().isNotEmpty ||
        stored.value.hasStoredSecret;

    return !hasPublishable || !hasSecret;
  }

  Future<void> load() async {
    isLoading.value = true;
    errorMessage.value = '';
    refusal.value = '';
    notice.value = '';

    final Result<Map<String, dynamic>> response =
        await repository.getGatewayConfig(kind);

    response.fold(
      onSuccess: (Map<String, dynamic> data) {
        if (data['status'] == 1) {
          _adopt(PaymentGatewayConfig.fromJson(
            jsonMap(data['data']),
            kind: kind,
          ));
        } else {
          /// NOT AN ERROR STATE. `GetCodPayment` and its two siblings answer `status: 0` with
          /// `... Setting Data not found!` for a store with no settings rows at all, which is the
          /// ordinary state of a store that has never been configured -- exactly the merchant this
          /// screen is for.
          notice.value = apiMessage(data, fallback: '');
          _adopt(PaymentGatewayConfig.empty);
        }
      },
      onFailure: (
        FailureReason reason,
        String message,
        Map<String, dynamic>? validationErrors,
      ) {
        if (reason == FailureReason.unauthorized) {
          refusal.value = failureMessage(
            reason,
            message,
            'gateway_permission_denied'.tr,
          );
        } else {
          errorMessage.value = message.trim().isEmpty
              ? 'gateway_load_failed'.tr
              : message;
        }
      },
    );

    isLoading.value = false;

    if (refusal.value.isEmpty) {
      await _fillCurrencyIfMissing();
    }
  }

  /// A store whose payment settings have never been saved has no `CURRENCY` pair, and all three
  /// write handlers validate it as required -- so without this a first save would be refused with
  /// a message about a field the form does not show. Fills from the store's own default currency
  /// and never overwrites a stored pair.
  Future<void> _fillCurrencyIfMissing() async {
    if (stored.value.currency.trim().isNotEmpty &&
        stored.value.currencyName.trim().isNotEmpty) {
      return;
    }

    final Result<Map<String, dynamic>> response =
        await repository.getStoreDefaultCurrency();

    response.fold(
      onSuccess: (Map<String, dynamic> data) {
        if (data['status'] != 1) return;

        final StoreDefaultCurrency currency =
            StoreDefaultCurrency.fromResponse(data);

        if (!currency.isUsable) return;

        stored.value = stored.value.withCurrencyFallback(
          currency: currency.symbol,
          currencyName: currency.code,
        );
      },
      onFailure: (
        FailureReason reason,
        String message,
        Map<String, dynamic>? validationErrors,
      ) {
        /// Deliberately quiet. The gateway configuration itself loaded; a missing fallback only
        /// matters at save time, and the save surfaces the server's own refusal then.
      },
    );
  }

  void _adopt(PaymentGatewayConfig config) {
    stored.value = config;
    enabled.value = config.enabled;
    infoController.text = config.info;
    publishableKeyController.text = config.publishableKey;
    secretKeyController.clear();
    pickedImagePath.value = '';
  }

  Future<void> pickBadgeImage() async {
    final String? path = await FileHelper.pickImage();

    if (path == null || path.trim().isEmpty) return;

    pickedImagePath.value = path;
  }

  void clearPickedImage() => pickedImagePath.value = '';

  /// Returns true when the server accepted the change.
  Future<bool> save() async {
    if (isReadOnly) return false;

    if (stripeCredentialsMissing) {
      commonToast(
        type: AppSnackBarType.info,
        'gateway_stripe_keys_required'.tr,
      );
      return false;
    }

    if (stored.value.currencyName.trim().isEmpty ||
        stored.value.currency.trim().isEmpty) {
      commonToast(
        type: AppSnackBarType.info,
        'gateway_currency_missing'.tr,
      );
      return false;
    }

    isSaving.value = true;

    final PaymentGatewayConfig payload = stored.value.copyWith(
      enabled: enabled.value,
      info: infoController.text,
      publishableKey: kind.carriesStripeKeys
          ? publishableKeyController.text.trim()
          : '',
      /// AN EMPTY BOX KEEPS THE STORED KEY. The write handler blanks
      /// `stripe_secret` whenever the request omits it, so sending the stored value back is what
      /// stops a save from wiping a working credential.
      secretKey: kind.carriesStripeKeys
          ? (secretKeyController.text.trim().isEmpty
              ? stored.value.secretKey
              : secretKeyController.text.trim())
          : '',
    );

    final Result<Map<String, dynamic>> response =
        await repository.saveGatewayConfig(
      kind: kind,
      config: payload,
      imagePath: pickedImagePath.value,
    );

    bool saved = false;

    response.fold(
      onSuccess: (Map<String, dynamic> data) {
        if (data['status'] == 1) {
          saved = true;
          commonToast(
            type: AppSnackBarType.success,
            apiMessage(data, fallback: 'gateway_saved'.tr),
          );
        } else {
          commonToast(
            type: AppSnackBarType.error,
            apiMessage(data, fallback: 'gateway_save_failed'.tr),
          );
        }
      },
      onFailure: (
        FailureReason reason,
        String message,
        Map<String, dynamic>? validationErrors,
      ) {
        commonToast(
          type: AppSnackBarType.error,
          failureMessage(reason, message, 'gateway_save_failed'.tr),
        );
      },
    );

    isSaving.value = false;

    if (saved) {
      /// Re-read, so what the screen shows is what the server stored -- including the badge path
      /// it chose and any field it normalised.
      await load();
    }

    return saved;
  }

  @override
  void onClose() {
    infoController.dispose();
    publishableKeyController.dispose();
    secretKeyController.dispose();
    super.onClose();
  }
}

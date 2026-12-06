import 'package:store_go_app/core/model/payment_gateway_config.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

class PaymentSettingRepository {
  getPaymentTypesData() async {
    String endPoint = API.paymentTypesUrl + API.storeIdUrl + Prefs.getStoreID();
    var response = await NetworkHttps.getRequest(endPoint);
    return response;
  }

  /// One gateway's stored configuration.
  ///
  /// The read handlers answer their own `... Setting Data not found!` with `status: 0` for a store
  /// that has no settings rows at all, which is a legitimate "not configured yet" and not a fault.
  /// The caller distinguishes them; this method only carries the envelope.
  Future<Result<Map<String, dynamic>>> getGatewayConfig(
    PaymentGatewayKind kind,
  ) async {
    final String endPoint =
        kind.readUrl + API.storeIdUrl + Prefs.getStoreID();

    return await NetworkHttps.getRequest(endPoint);
  }

  /// Save one gateway's configuration, with an optional badge image.
  ///
  /// MULTIPART FOR EVERY SAVE, image or no image: the handlers read their scalars identically
  /// either way, and one request shape means the image path is not a second code path that only
  /// runs when somebody attaches a file. `multipartRequest` skips a file entry whose path is empty
  /// or does not exist on disk, so `imagePath: null` sends the scalars alone.
  Future<Result<Map<String, dynamic>>> saveGatewayConfig({
    required PaymentGatewayKind kind,
    required PaymentGatewayConfig config,
    String? imagePath,
  }) async {
    final String storeId = Prefs.getStoreID();

    return await NetworkHttps.multipartRequest(
      endPoint: kind.writeUrl,
      fields: config.toFields(kind: kind, storeId: storeId),
      files: imagePath == null || imagePath.trim().isEmpty
          ? null
          : <String, String>{kind.imageField: imagePath},
      multiFiles: const <String>[],
      multiFileKey: '',
    );
  }

  /// The store's own default currency, used only as the fallback for a store whose payment settings
  /// have never been saved -- see `PaymentGatewayConfig`'s docblock for why this app does not let
  /// the merchant type the pair by hand.
  Future<Result<Map<String, dynamic>>> getStoreDefaultCurrency() async {
    final String endPoint =
        API.getStoreCurrencyLangUrl + API.storeIdUrl + Prefs.getStoreID();

    return await NetworkHttps.getRequest(endPoint);
  }
}

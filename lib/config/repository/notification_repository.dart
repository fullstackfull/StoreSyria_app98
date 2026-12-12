import 'package:store_go_app/core/model/notification_read_state.dart';
import 'package:store_go_app/network/network.dart';
import 'package:store_go_app/network/result.dart';
import 'package:store_go_app/utils/base_api.dart';
import 'package:store_go_app/utils/prefer.dart';

/// `P02-K12` — the two writes that put the merchant's notification read state on the server.
///
/// The READ is deliberately left where it is. `NotificationController.getNotifications()` has
/// called `NetworkHttps.getRequest(API.notificationUrl)` directly since before the repository
/// layer existed, with a cache write, an error-message rule and a count rule wrapped around it;
/// moving it here would be a refactor of a working path for symmetry, and this slice adds a
/// capability rather than rearranging one. The two new calls go through a repository because that
/// is where every other write in this app lives.
class NotificationRepository {
  Future<Result<Map<String, dynamic>>> markAsRead(int notificationId) {
    return NetworkHttps.postRequest(
      API.notificationMarkReadUrl,
      NotificationReadState.markOneBody(
        storeId: Prefs.getStoreID(),
        notificationId: notificationId,
      ),
    );
  }

  Future<Result<Map<String, dynamic>>> markAllAsRead() {
    return NetworkHttps.postRequest(
      API.notificationMarkAllReadUrl,
      NotificationReadState.markAllBody(storeId: Prefs.getStoreID()),
    );
  }
}

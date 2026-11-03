import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/app_notification.dart';

class NotificationsProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  List<AppNotification> items = [];
  int unreadCount = 0;
  bool loading = false;
  String? error;

  void clear() {
    items = [];
    unreadCount = 0;
    loading = false;
    error = null;
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final res = await _dio.get('/notifications');
      items = (res.data['notifications'] as List)
          .map((j) => AppNotification.fromJson(j as Map<String, dynamic>))
          .toList();
      unreadCount = res.data['unread_count'] as int;
      error = null;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    n.isRead = true; // update the screen first so it feels instant
    if (unreadCount > 0) unreadCount--;
    notifyListeners();
    try {
      await _dio.patch('/notifications/${n.id}/read');
    } catch (_) {
      // The next refresh puts the real state back
    }
  }

  Future<void> markAllRead() async {
    for (final n in items) {
      n.isRead = true;
    }
    unreadCount = 0;
    notifyListeners();
    try {
      await _dio.post('/notifications/read-all');
    } catch (_) {}
  }
}
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

/// Which notifications the driver wants. Stored on the server, so the server simply
/// does not create or send the ones switched off.
class NotificationPrefsProvider extends ChangeNotifier {
  final _dio = ApiClient.instance.dio;

  static const sessionStarted = 'session_started';
  static const sessionExpiring = 'session_expiring';
  static const sessionExpired = 'session_expired';
  static const summons = 'summons';
  static const weather = 'weather';
  static const warnMinutesKey = 'expiry_warn_minutes';
  static const warnChoices = [5, 10, 15];

  Map<String, bool> flags = {
    sessionStarted: true,
    sessionExpiring: true,
    sessionExpired: true,
    summons: true,
    weather: true,
  };
  int warnMinutes = 10;

  bool loaded = false;
  bool loading = false;
  String? error;

  void clear() {
    flags = {for (final k in flags.keys) k: true};
    warnMinutes = 10;
    loaded = false;
    loading = false;
    error = null;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> s) {
    for (final k in flags.keys) {
      if (s[k] is bool) flags[k] = s[k] as bool;
    }
    if (s[warnMinutesKey] is num) warnMinutes = (s[warnMinutesKey] as num).toInt();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await _dio.get('/users/me/notification-settings');
      _apply(res.data['settings'] as Map<String, dynamic>);
      loaded = true;
    } catch (e) {
      error = apiErrorMessage(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Applies the change on screen straight away and saves it; puts it back if saving fails.
  /// Returns null on success, or an error message.
  Future<String?> _save(Map<String, dynamic> change) async {
    final oldFlags = {...flags};
    final oldWarn = warnMinutes;
    _apply(change);
    notifyListeners();
    try {
      final res = await _dio.put('/users/me/notification-settings', data: change);
      _apply(res.data['settings'] as Map<String, dynamic>);
      notifyListeners();
      return null;
    } catch (e) {
      flags = oldFlags;
      warnMinutes = oldWarn;
      notifyListeners();
      return apiErrorMessage(e);
    }
  }

  Future<String?> setFlag(String key, bool value) => _save({key: value});

  Future<String?> setWarnMinutes(int minutes) => _save({warnMinutesKey: minutes});
}

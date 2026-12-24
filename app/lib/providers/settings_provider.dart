import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings that belong to the phone (not the account). Saved on the device.
class SettingsProvider extends ChangeNotifier {
  static const _swipeKey = 'swipe_between_pages';
  static const _payKey = 'last_payment_method';

  bool swipeBetweenPages = true; // on by default
  String? lastPaymentMethod; // code of the method used last time, preselected next time

  /// Reads saved settings. Never throws: if storage is unavailable the defaults are used.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      swipeBetweenPages = prefs.getBool(_swipeKey) ?? true;
      lastPaymentMethod = prefs.getString(_payKey);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setLastPaymentMethod(String code) async {
    lastPaymentMethod = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_payKey, code);
    } catch (_) {}
  }

  Future<void> setSwipeBetweenPages(bool value) async {
    swipeBetweenPages = value;
    notifyListeners(); // apply immediately, save in the background
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_swipeKey, value);
    } catch (_) {}
  }
}

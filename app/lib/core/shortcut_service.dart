import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

/// Home-screen shortcuts: press and hold the app icon to jump to a page.
///
/// The shortcuts depend on who is logged in. If one is tapped while logged out, it is
/// remembered in [pending] and handled once the user has logged in, so a shortcut never
/// skips the login.
class ShortcutService {
  ShortcutService._();
  static final instance = ShortcutService._();

  // Shortcut identifiers
  static const payParking = 'pay_parking';
  static const parking = 'parking';
  static const summons = 'summons';
  static const notifications = 'notifications';
  static const check = 'check';
  static const payments = 'payments';

  final _quickActions = const QuickActions();

  /// The shortcut the user tapped and the app has not acted on yet
  final ValueNotifier<String?> pending = ValueNotifier<String?>(null);

  /// Call once at startup, before runApp. Also delivers the shortcut that launched the app.
  Future<void> init() async {
    try {
      await _quickActions.initialize((type) => pending.value = type);
    } catch (_) {} // unsupported platform: the app just works without shortcuts
  }

  /// Takes the pending shortcut (and clears it) so it is only handled once
  String? takePending() {
    final t = pending.value;
    pending.value = null;
    return t;
  }

  Future<void> setForDriver() => _set(const [
        ShortcutItem(type: payParking, localizedTitle: 'Pay parking', icon: 'ic_shortcut_pay'),
        ShortcutItem(type: parking, localizedTitle: 'Parking', icon: 'ic_shortcut_car'),
        ShortcutItem(type: summons, localizedTitle: 'Summons', icon: 'ic_shortcut_gavel'),
        ShortcutItem(type: notifications, localizedTitle: 'Notifications', icon: 'ic_shortcut_bell'),
      ]);

  Future<void> setForOfficer() => _set(const [
        ShortcutItem(type: check, localizedTitle: 'Check vehicle', icon: 'ic_shortcut_search'),
        ShortcutItem(type: summons, localizedTitle: 'Summons', icon: 'ic_shortcut_gavel'),
        ShortcutItem(type: payments, localizedTitle: 'Payments', icon: 'ic_shortcut_receipt'),
      ]);

  /// On logout: a logged-out phone should not offer shortcuts into the account
  Future<void> clear() async {
    try {
      await _quickActions.clearShortcutItems();
    } catch (_) {}
  }

  Future<void> _set(List<ShortcutItem> items) async {
    try {
      await _quickActions.setShortcutItems(items);
    } catch (_) {}
  }
}

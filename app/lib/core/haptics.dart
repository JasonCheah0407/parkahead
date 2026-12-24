import 'package:flutter/services.dart';

/// Tiny vibrations that make taps and results feel real. They do nothing on phones
/// that have vibration switched off, and never throw.
class Haptics {
  /// A light click: choosing something (bottom bar, a chip)
  static void tap() => _run(HapticFeedback.selectionClick);

  /// A firmer pulse: something worked (payment done, summons issued)
  static void success() => _run(HapticFeedback.mediumImpact);

  /// A strong buzz: something went wrong
  static void error() => _run(HapticFeedback.heavyImpact);

  static void _run(Future<void> Function() f) {
    try {
      f().catchError((_) {}); // also covers phones and test runs with no vibration support
    } catch (_) {}
  }
}

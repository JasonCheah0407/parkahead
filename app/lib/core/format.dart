import 'package:intl/intl.dart';

const Duration _malaysiaOffset = Duration(hours: 8);

/// Shifts a UTC instant so its fields (hour, day...) read as Malaysia time.
/// For display only, never for comparing instants.
DateTime toMy(DateTime instant) => instant.toUtc().add(_malaysiaOffset);

/// The current moment, expressed in Malaysia time.
DateTime nowMy() => toMy(DateTime.now());

String fmtDateTime(DateTime instant) => DateFormat('EEE, d MMM, h:mm a').format(toMy(instant));
String fmtTime(DateTime instant) => DateFormat('h:mm a').format(toMy(instant));
String fmtDate(DateTime date) => DateFormat('EEE, d MMM yyyy').format(date);
String fmtMoney(double amount) => 'RM ${amount.toStringAsFixed(2)}';

String fmtDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return h == 1 ? '1 hour' : '$h hours';
  return '${h}h ${m}min';
}
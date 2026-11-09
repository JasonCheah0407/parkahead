import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/format.dart';
import '../models/parking_zone.dart';

/// Live clock (Malaysia time) and date. With [showStatus], also a pill saying
/// whether parking is chargeable in [zone] right now.
/// Ticks on its own so the rest of the page is not rebuilt every second.
class ClockHeader extends StatefulWidget {
  final ParkingZone? zone;
  final bool showStatus;
  const ClockHeader({super.key, this.zone, this.showStatus = true});

  @override
  State<ClockHeader> createState() => _ClockHeaderState();
}

class _ClockHeaderState extends State<ClockHeader> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static DateTime _at(DateTime day, String hhmm) {
    final parts = hhmm.split(':');
    return DateTime(day.year, day.month, day.day, int.parse(parts[0]), int.parse(parts[1]));
  }

  // (label, chargeable)
  (String, bool) _status(DateTime now) {
    final z = widget.zone;
    if (z == null) return ('Choose a zone', false);
    final fmt = DateFormat('h:mm a');
    if (now.weekday == DateTime.sunday) return ('Free period · no charge on Sundays', false);
    final open = _at(now, z.startTime);
    final close = _at(now, z.endTime);
    if (now.isBefore(open)) return ('Free period · opens at ${fmt.format(open)}', false);
    if (!now.isBefore(close)) return ('Free period · closed since ${fmt.format(close)}', false);
    return ('Chargeable until ${fmt.format(close)}', true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = nowMy();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DateFormat('h:mm:ss a').format(now),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontFeatures: const [FontFeature.tabularFigures()],
            )),
        Text(fmtDate(now), style: theme.textTheme.bodyMedium),
        if (demoClockOffset != Duration.zero) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.science_outlined, size: 14, color: theme.colorScheme.onTertiaryContainer),
                const SizedBox(width: 4),
                Text('Demo clock',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onTertiaryContainer)),
              ],
            ),
          ),
        ],
        if (widget.showStatus) ...[
          const SizedBox(height: 8),
          Builder(builder: (context) {
            final (label, charging) = _status(now);
            final color = charging ? Colors.green.shade700 : Colors.orange.shade800;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(charging ? Icons.paid : Icons.money_off, size: 16, color: color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

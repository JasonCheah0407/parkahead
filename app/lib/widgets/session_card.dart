import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../core/format.dart';
import '../models/parking_session.dart';
import 'countdown.dart';

class SessionCard extends StatelessWidget {
  final ParkingSession session;
  const SessionCard({super.key, required this.session});

  Color _color(BuildContext context) {
    switch (session.status) {
      case 'ACTIVE':
        return Colors.green.shade700;
      case 'SCHEDULED':
        return Theme.of(context).colorScheme.primary;
      case 'CANCELLED':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade600;
    }
  }

  String get _label => session.status[0] + session.status.substring(1).toLowerCase();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _color(context);

    Widget details;
    if (session.status == 'ACTIVE') {
      details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Time left', style: theme.textTheme.labelMedium),
          Countdown(
            end: session.plannedEnd,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text('Ends at ${fmtTime(session.plannedEnd)}'),
        ],
      );
    } else if (session.status == 'SCHEDULED') {
      details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.schedule, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text('Starts ${fmtDateTime(session.activationAt)}')),
          ]),
          const SizedBox(height: 4),
          Text('Ends at ${fmtTime(session.plannedEnd)}'),
        ],
      );
    } else {
      details = Text('${fmtDateTime(session.startTime ?? session.activationAt)} – ${fmtTime(session.plannedEnd)}');
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session.zoneName,
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      if (session.plateNumber != null) Text(session.plateNumber!),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(_label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            details,
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(fmtDuration(session.durationMinutes)),
                Text(fmtMoney(session.amount), style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import '../core/vehicle_colors.dart';

/// A number plate shown as a small badge in the colour the driver chose for the
/// vehicle. Without a colour it is a plain outlined badge.
class PlateBadge extends StatelessWidget {
  final String plate;
  final String? color; // palette name, e.g. "blue"
  final double fontSize;

  const PlateBadge({super.key, required this.plate, this.color, this.fontSize = 14});

  @override
  Widget build(BuildContext context) {
    final bg = vehicleColor(color);
    final theme = Theme.of(context);
    // Dark text on light colours (yellow), white on the rest
    final fg = bg == null
        ? theme.colorScheme.onSurface
        : (bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * 0.7, vertical: fontSize * 0.25),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: bg ?? theme.colorScheme.outline, width: 1.5),
      ),
      child: Text(
        plate,
        style: TextStyle(
          color: fg,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A weather icon that moves a little: a slowly turning sun, drifting clouds, falling rain,
/// a flickering storm. Still when the phone's "reduce animations" setting is on.
/// [code] is the OpenWeatherMap condition code.
class WeatherGlyph extends StatefulWidget {
  final int code;
  final double size;
  final Color color;

  const WeatherGlyph({super.key, required this.code, this.size = 30, required this.color});

  @override
  State<WeatherGlyph> createState() => _WeatherGlyphState();
}

class _WeatherGlyphState extends State<WeatherGlyph> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _storm => widget.code >= 200 && widget.code < 300;
  bool get _rain => (widget.code >= 300 && widget.code < 400) || (widget.code >= 500 && widget.code < 600);
  bool get _snow => widget.code >= 600 && widget.code < 700;
  bool get _mist => widget.code >= 700 && widget.code < 800;
  bool get _sun => widget.code == 800;

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value; // 0..1 over six seconds

          if (_sun) {
            // slow spin and a gentle breathing
            return Transform.rotate(
              angle: t * 2 * math.pi,
              child: Transform.scale(
                scale: 1 + 0.06 * math.sin(t * 2 * math.pi * 3),
                child: Icon(Icons.wb_sunny, size: s, color: widget.color),
              ),
            );
          }
          if (_rain || _storm) {
            return Stack(
              alignment: Alignment.center,
              children: [
                // the cloud sits in the upper part, the drops (or flash) fall below it
                Positioned(
                  top: -s * 0.12,
                  child: Icon(Icons.cloud, size: s * 0.95, color: widget.color),
                ),
                if (_rain)
                  Positioned.fill(child: CustomPaint(painter: _RainPainter(t, widget.color)))
                else
                  Positioned.fill(child: CustomPaint(painter: _BoltPainter(t))),
              ],
            );
          }
          if (_snow) {
            return Transform.rotate(
              angle: t * 2 * math.pi,
              child: Icon(Icons.ac_unit, size: s, color: widget.color),
            );
          }
          if (_mist) {
            return Opacity(
              opacity: 0.55 + 0.45 * (0.5 + 0.5 * math.sin(t * 2 * math.pi * 2)),
              child: Icon(Icons.foggy, size: s, color: widget.color),
            );
          }
          // clouds: drift side to side
          return Transform.translate(
            offset: Offset(s * 0.07 * math.sin(t * 2 * math.pi), 0),
            child: Icon(Icons.cloud, size: s, color: widget.color),
          );
        },
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  final double t;
  final Color base;
  _RainPainter(this.t, this.base);

  @override
  void paint(Canvas canvas, Size size) {
    final drop = Paint()
      ..color = const Color(0xFF3B82C4)
      ..strokeWidth = size.width * 0.07
      ..strokeCap = StrokeCap.round;
    // three drops, each falling on its own beat
    for (var i = 0; i < 3; i++) {
      final phase = (t * 3 + i / 3) % 1; // 3 falls per cycle, staggered
      final x = size.width * (0.32 + 0.18 * i);
      final y0 = size.height * (0.58 + 0.38 * phase);
      final len = size.height * 0.16;
      drop.color = drop.color.withValues(alpha: (1 - phase).clamp(0.15, 1.0));
      canvas.drawLine(Offset(x, y0), Offset(x - size.width * 0.03, y0 + len), drop);
    }
  }

  @override
  bool shouldRepaint(_RainPainter old) => old.t != t;
}

class _BoltPainter extends CustomPainter {
  final double t;
  _BoltPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // a flash twice per cycle, otherwise a faint bolt
    final flash = math.max(0, math.sin(t * 2 * math.pi * 2 - 0.2)).toDouble();
    final alpha = 0.35 + 0.65 * math.pow(flash, 6).toDouble();
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(w * 0.55, h * 0.50)
      ..lineTo(w * 0.38, h * 0.76)
      ..lineTo(w * 0.50, h * 0.76)
      ..lineTo(w * 0.42, h * 1.00)
      ..lineTo(w * 0.66, h * 0.68)
      ..lineTo(w * 0.53, h * 0.68)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF2B01E).withValues(alpha: alpha));
  }

  @override
  bool shouldRepaint(_BoltPainter old) => old.t != t;
}

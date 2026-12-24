import 'package:flutter/material.dart';

bool _reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Eases its child up into place with a small bounce, a moment after the previous item.
/// Plays once, when the child first appears. [index] sets the order (0 first).
/// Everything is fully visible once it has played, and immediately if animations are off.
class RiseIn extends StatefulWidget {
  final Widget child;
  final int index;

  const RiseIn({super.key, required this.child, this.index = 0});

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  static const _step = 70; // ms between neighbours
  static const _length = 600; // ms for one item's own movement

  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final delay = (widget.index.clamp(0, 8)) * _step;
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: delay + _length));
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(delay / (delay + _length), 1, curve: Curves.easeOutBack),
    );
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final v = _t.value; // overshoots past 1 for the bounce
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - v)),
            child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
          ),
        );
      },
    );
  }
}

/// A bar that fills smoothly to [value] (0 to 1), and glides when the value changes
class AnimatedProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const AnimatedProgressBar({super.key, required this.value, required this.color, this.height = 8});

  @override
  Widget build(BuildContext context) {
    final reduce = _reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: v,
          color: color,
          backgroundColor: color.withValues(alpha: 0.16),
          minHeight: height,
        ),
      ),
    );
  }
}

/// A number that counts up to [value] when it first appears, and again when it changes
class AnimatedNumber extends StatelessWidget {
  final double value;
  final String Function(double) format;
  final TextStyle? style;

  const AnimatedNumber({super.key, required this.value, required this.format, this.style});

  @override
  Widget build(BuildContext context) {
    final reduce = _reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}

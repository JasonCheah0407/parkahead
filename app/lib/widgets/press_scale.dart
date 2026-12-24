import 'package:flutter/material.dart';

/// Gives a tappable thing a small springy squish while it is pressed.
/// It only watches the finger (it does not take over taps), so it can wrap things that
/// already handle their own taps. Does nothing visible when "reduce animations" is on.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap; // optional: handle the tap here
  final double pressedScale;

  const PressScale({super.key, required this.child, this.onTap, this.pressedScale = 0.94});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget content = AnimatedScale(
      scale: _down && !reduce ? widget.pressedScale : 1,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      child: widget.child,
    );
    if (widget.onTap != null) {
      content = GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onTap, child: content);
    }
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: content,
    );
  }
}

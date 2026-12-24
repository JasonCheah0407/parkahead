import 'dart:async';
import 'package:flutter/material.dart';
import '../core/format.dart';

/// hh:mm:ss counting down to [end]. When less than [pulseBelow] is left it gently pulses
/// (unless the phone's "reduce animations" setting is on).
class Countdown extends StatefulWidget {
  final DateTime end;
  final TextStyle? style;
  final Duration? pulseBelow;
  const Countdown({super.key, required this.end, this.style, this.pulseBelow});

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> with SingleTickerProviderStateMixin {
  Timer? _timer;
  late Duration _left;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  Duration _compute() {
    final d = widget.end.difference(appNow());
    return d.isNegative ? Duration.zero : d;
  }

  bool get _shouldPulse =>
      widget.pulseBelow != null && _left > Duration.zero && _left < widget.pulseBelow!;

  void _syncPulse() {
    if (_shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!_shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _left = _compute();
    _syncPulse();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left = _compute());
      _syncPulse();
    });
  }

  @override
  void didUpdateWidget(covariant Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.end != widget.end) {
      _left = _compute();
      _syncPulse();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final h = _left.inHours;
    final m = _left.inMinutes.remainder(60);
    final s = _left.inSeconds.remainder(60);
    final text = Text('${_two(h)}:${_two(m)}:${_two(s)}', style: widget.style);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return text;
    return ScaleTransition(
      scale: Tween<double>(begin: 1, end: 1.05).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      alignment: Alignment.centerLeft,
      child: text,
    );
  }
}

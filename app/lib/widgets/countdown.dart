import 'dart:async';
import 'package:flutter/material.dart';
import '../core/format.dart';

class Countdown extends StatefulWidget {
  final DateTime end;
  final TextStyle? style;
  const Countdown({super.key, required this.end, this.style});

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;
  late Duration _left;

  Duration _compute() {
    final d = widget.end.difference(appNow());
    return d.isNegative ? Duration.zero : d;
  }

  @override
  void initState() {
    super.initState();
    _left = _compute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _left = _compute());
    });
  }

  @override
  void didUpdateWidget(covariant Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.end != widget.end) _left = _compute();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final h = _left.inHours;
    final m = _left.inMinutes.remainder(60);
    final s = _left.inSeconds.remainder(60);
    return Text('${_two(h)}:${_two(m)}:${_two(s)}', style: widget.style);
  }
}
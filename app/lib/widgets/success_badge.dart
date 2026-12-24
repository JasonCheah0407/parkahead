import 'package:flutter/material.dart';
import '../core/haptics.dart';

/// A big tick that pops in with a spring, with a ring that spreads out and fades behind it.
/// Gives a firm vibration as it appears. Use [failure] for the red cross version.
class SuccessBadge extends StatefulWidget {
  final bool failure;
  const SuccessBadge({super.key, this.failure = false});

  @override
  State<SuccessBadge> createState() => _SuccessBadgeState();
}

class _SuccessBadgeState extends State<SuccessBadge> {
  @override
  void initState() {
    super.initState();
    if (widget.failure) {
      Haptics.error();
    } else {
      Haptics.success();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final color = widget.failure ? Theme.of(context).colorScheme.error : const Color(0xFF2E7D4F);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 1100),
      builder: (context, t, _) {
        final pop = Curves.elasticOut.transform((t * 1.25).clamp(0.0, 1.0));
        final ring = Curves.easeOut.transform(((t - 0.15) / 0.85).clamp(0.0, 1.0));
        return SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: (1 - ring) * 0.8,
                child: Container(
                  width: 96 + 44 * ring,
                  height: 96 + 44 * ring,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (widget.failure ? const Color(0xFFF9DAD5) : const Color(0xFFA6C8E2)).withValues(alpha: 0.7),
                  ),
                ),
              ),
              Transform.scale(
                scale: pop,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color),
                  child: Icon(widget.failure ? Icons.close_rounded : Icons.check_rounded, size: 60, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

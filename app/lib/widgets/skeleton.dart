import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Makes the grey shapes inside it shimmer, so a page that is still loading shows where
/// things will appear instead of a spinner. Still (no movement) when "reduce animations" is on.
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) {
          final t = _c.value; // 0..1, the highlight sweeps from left to right
          return LinearGradient(
            begin: Alignment(-1.5 + 3 * t, -0.3),
            end: Alignment(-0.5 + 3 * t, 0.3),
            colors: const [Color(0xFFE6E0CE), Color(0xFFF8F5EC), Color(0xFFE6E0CE)],
            stops: const [0.15, 0.5, 0.85],
          ).createShader(rect);
        },
        child: child,
      ),
    );
  }
}

/// One grey placeholder shape. Put it inside a [Shimmer].
class SkeletonBar extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBar({super.key, this.width, this.height = 14, this.radius = 8});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      );
}

/// A card-sized placeholder: a title bar, a big bar and a short line
class SkeletonCard extends StatelessWidget {
  final double height;
  const SkeletonCard({super.key, this.height = 150});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        height: height,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(kCardRadius),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBar(width: 150, height: 16),
            SizedBox(height: 14),
            SkeletonBar(width: 210, height: 30, radius: 10),
            Spacer(),
            SkeletonBar(height: 10, radius: 6),
          ],
        ),
      ),
    );
  }
}

/// A few list-row placeholders (circle, two lines, an amount)
class SkeletonRows extends StatelessWidget {
  final int count;
  const SkeletonRows({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBar(width: 110, height: 16),
                        SizedBox(height: 8),
                        SkeletonBar(width: 190, height: 12),
                      ],
                    ),
                  ),
                  const SkeletonBar(width: 54, height: 16),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// The round ParkAhead logo (the blue-circle part of the app icon), springing in when it first shows
class AppLogo extends StatelessWidget {
  final double size;
  final bool animate;

  const AppLogo({super.key, this.size = 120, this.animate = true});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // The image is the circle on a square beige background; scale up so only the circle is left
    final logo = SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Transform.scale(
          scale: 1.42,
          child: Image.asset('assets/brand/logo.png', fit: BoxFit.cover, semanticLabel: 'ParkAhead logo'),
        ),
      ),
    );
    if (!animate || reduce) return logo;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.elasticOut,
      builder: (context, t, child) => Transform.scale(scale: t.clamp(0.0, 1.3), child: child),
      child: logo,
    );
  }
}

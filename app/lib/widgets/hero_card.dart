import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// The big soft-blue card for what matters most on a page (the car you are parked in)
/// The soft-blue gradient used by [HeroCard]
const BoxDecoration heroDecoration = BoxDecoration(
  borderRadius: BorderRadius.all(Radius.circular(kCardRadius)),
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.sky, Color(0xFFBCD6EA), Color(0xFFCFE2F0)],
  ),
);

class HeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  const HeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = const EdgeInsets.all(4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: heroDecoration,
      child: child,
    );
  }
}

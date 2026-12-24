import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../core/haptics.dart';
import 'press_scale.dart';

class NavItem {
  final IconData icon;
  final String label;
  final int badge; // shown as a small count when above zero

  const NavItem({required this.icon, required this.label, this.badge = 0});
}

/// A dark floating pill for the bottom of the screen. The chosen item opens into a white
/// chip with its name. The chip follows [controller] while the user swipes between pages,
/// so it glides instead of jumping.
class FloatingNavBar extends StatelessWidget {
  final List<NavItem> items;
  final PageController controller;
  final int currentIndex; // used until the page view has a position
  final ValueChanged<int> onTap;

  const FloatingNavBar({
    super.key,
    required this.items,
    required this.controller,
    required this.currentIndex,
    required this.onTap,
  });

  double _page() {
    if (controller.hasClients && controller.position.haveDimensions) {
      return controller.page ?? currentIndex.toDouble();
    }
    return currentIndex.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final page = _page();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < items.length; i++)
                    _Item(
                      item: items[i],
                      // 1 when this item is the page on screen, 0 when it is two or more pages away
                      weight: (1 - (page - i).abs()).clamp(0.0, 1.0),
                      onTap: () => onTap(i),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final NavItem item;
  final double weight;
  final VoidCallback onTap;

  const _Item({required this.item, required this.weight, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final w = weight;
    final iconColor = Color.lerp(AppColors.cream.withValues(alpha: 0.72), AppColors.ink, w)!;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      selected: w > 0.5,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: item.label,
        child: PressScale(
          onTap: () {
            Haptics.tap();
            onTap();
          },
          pressedScale: reduce ? 1 : 0.9,
          child: Container(
            height: 50,
            padding: EdgeInsets.symmetric(horizontal: 13 + 3 * w),
            decoration: BoxDecoration(
              color: Color.lerp(Colors.transparent, Colors.white, w),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge(
                  isLabelVisible: item.badge > 0,
                  label: Text('${item.badge}'),
                  child: Icon(item.icon, size: 24, color: iconColor),
                ),
                // The label's width grows from 0 to its full size as the item is chosen
                ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: w,
                    child: Opacity(
                      opacity: w,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

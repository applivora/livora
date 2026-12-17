import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:buddy/config/theme.dart';

/// One tab in [IosTabBar].
class IosTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const IosTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Floating, frosted-glass bottom tab bar in an iOS style.
///
/// Optionally shows a round "+" action button in the middle of the pill
/// (used on the Home tab to open the "list something" sheet).
class IosTabBar extends StatelessWidget {
  final List<IosTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onCenterAction;

  const IosTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.onCenterAction,
  });

  static const double _barHeight = 62;

  /// Bottom space a scrolling page should leave so its last item can scroll
  /// clear of the floating tab bar (bar + its bottom margin + breathing room).
  static double scrollBottomInset(BuildContext context) {
    final mq = MediaQuery.of(context);
    // With Scaffold.extendBody, padding.bottom already includes the bar.
    final barArea =
        _barHeight + (mq.viewPadding.bottom > 0 ? mq.viewPadding.bottom : 12);
    final fromScaffold = mq.padding.bottom;
    return (fromScaffold > barArea ? fromScaffold : barArea) + 24;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final half = (items.length / 2).ceil();

    final children = <Widget>[
      for (var i = 0; i < half; i++) _tab(i),
      if (onCenterAction != null) _CenterActionButton(onTap: onCenterAction!),
      for (var i = half; i < items.length; i++) _tab(i),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        bottomInset > 0 ? bottomInset : 12,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: _barHeight,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0xCC1C1C1E), // iOS dark material, 80%
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.8,
                ),
              ),
              child: Row(children: children),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(int index) {
    return Expanded(
      child: _TabButton(
        item: items[index],
        selected: index == currentIndex,
        onTap: () {
          if (index != currentIndex) HapticFeedback.selectionClick();
          onTap(index);
        },
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final IosTabItem item;
  final bool selected;
  final VoidCallback onTap;

  const _TabButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const activeColor = BuddyTheme.primaryColor;
    const inactiveColor = Color(0xFF8E8E93); // iOS system gray

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color:
                  selected
                      ? activeColor.withValues(alpha: 0.16)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 22,
                    color: selected ? activeColor : inactiveColor,
                  ),
                ),
                const SizedBox(height: 3),
                // Scale the label down (never clip it) when the slot is
                // narrow, e.g. on Home where the center "+" button
                // takes up space.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 0.1,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? activeColor : inactiveColor,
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

class _CenterActionButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CenterActionButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        button: true,
        label: 'Add listing',
        child: GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  BuddyTheme.primaryColor,
                  Color.lerp(BuddyTheme.primaryColor, Colors.black, 0.25)!,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: BuddyTheme.primaryColor.withValues(alpha: 0.45),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              CupertinoIcons.add,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}

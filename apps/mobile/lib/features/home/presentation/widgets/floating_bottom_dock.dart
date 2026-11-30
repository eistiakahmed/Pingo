import 'package:flutter/material.dart';
import 'package:pingo_mobile/core/theme/app_colors.dart';

/// Floating rounded-pill bottom navigation dock with centered `+` action button,
/// matching the reference architecture (Overview | Chat | + | Tasks | Calendar).
class FloatingBottomDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onCenterAction;

  const FloatingBottomDock({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
    required this.onCenterAction,
  });

  @override
  Widget build(BuildContext context) {
    final p = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.35 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _DockIcon(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            tooltip: 'Overview',
            isActive: currentIndex == 0,
            activeColor: p.brandViolet,
            inactiveColor: p.textSecondary,
            onTap: () => onSelectTab(0),
          ),
          _DockIcon(
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
            tooltip: 'Assistant Chat',
            isActive: currentIndex == 1,
            activeColor: p.brandViolet,
            inactiveColor: p.textSecondary,
            onTap: () => onSelectTab(1),
          ),
          GestureDetector(
            key: const ValueKey('dock_center_add_button'),
            onTap: onCenterAction,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.primaryFill,
              ),
              child: Icon(
                Icons.add_rounded,
                color: p.onPrimaryFill,
                size: 24,
              ),
            ),
          ),
          _DockIcon(
            icon: Icons.article_outlined,
            activeIcon: Icons.article_rounded,
            tooltip: 'All Tasks',
            isActive: currentIndex == 2,
            activeColor: p.brandViolet,
            inactiveColor: p.textSecondary,
            onTap: () => onSelectTab(2),
          ),
          _DockIcon(
            icon: Icons.calendar_today_outlined,
            activeIcon: Icons.calendar_today_rounded,
            tooltip: 'Calendar',
            isActive: currentIndex == 3,
            activeColor: p.brandViolet,
            inactiveColor: p.textSecondary,
            onTap: () => onSelectTab(3),
          ),
        ],
      ),
    );
  }
}

class _DockIcon extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String tooltip;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _DockIcon({
    required this.icon,
    required this.activeIcon,
    required this.tooltip,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(
        isActive ? activeIcon : icon,
        size: 22,
        color: isActive ? activeColor : inactiveColor,
      ),
    );
  }
}

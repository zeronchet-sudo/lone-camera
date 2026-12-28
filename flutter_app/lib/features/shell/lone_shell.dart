import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/lone_config.dart';
import '../../core/theme.dart';

/// lone 极简底部三栏导航容器（相机 / 作品 / 我的）
/// 设计原则：深黑底色、发丝线上边框、米白选中态、暖灰未选中态，无圆角胶囊与渐变
class LoneShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const LoneShell({
    super.key,
    required this.navigationShell,
  });

  void _onTap(WidgetRef ref, int index) {
    HapticFeedback.selectionClick();
    final wasDifferent = index != navigationShell.currentIndex;
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
    if (index == 0 && wasDifferent) {
      ref.read(loneCameraResumeTickProvider.notifier).state++;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.backgroundColor,
          border: Border(
            top: BorderSide(color: AppTheme.hairlineColor, width: 0.6),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                _NavItem(
                  label: '相机',
                  icon: Icons.camera_outlined,
                  activeIcon: Icons.camera,
                  isActive: currentIndex == 0,
                  onTap: () => _onTap(ref, 0),
                ),
                _NavItem(
                  label: '作品',
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view,
                  isActive: currentIndex == 1,
                  onTap: () => _onTap(ref, 1),
                ),
                _NavItem(
                  label: '我的',
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  isActive: currentIndex == 2,
                  onTap: () => _onTap(ref, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isActive;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppTheme.primaryColor : AppTheme.warmGray;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              color: color,
              size: 19,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

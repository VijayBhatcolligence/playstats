import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

final bottomNavIndexProvider = StateProvider<int>((ref) => 0);

class BottomNav extends ConsumerWidget {
  const BottomNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(bottomNavIndexProvider);
    final sportTheme = ref.watch(sportThemeProvider);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.bgMain,
        border: Border(
          top: BorderSide(color: AppColors.bgBorder, width: 1),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.home_rounded,
                label: 'Home',
                index: 0,
                currentIndex: currentIndex,
                accentColor: sportTheme.primary,
                onTap: () =>
                    ref.read(bottomNavIndexProvider.notifier).state = 0,
              ),
              _NavItem(
                icon: Icons.emoji_events_rounded,
                label: 'Tournaments',
                index: 1,
                currentIndex: currentIndex,
                accentColor: sportTheme.primary,
                onTap: () =>
                    ref.read(bottomNavIndexProvider.notifier).state = 1,
              ),
              _NavItem(
                icon: Icons.person_rounded,
                label: 'Profile',
                index: 2,
                currentIndex: currentIndex,
                accentColor: sportTheme.primary,
                onTap: () =>
                    ref.read(bottomNavIndexProvider.notifier).state = 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final int currentIndex;
  final Color accentColor;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.currentIndex,
    required this.accentColor,
    required this.onTap,
  });

  bool get isActive => index == currentIndex;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 80,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isActive ? accentColor : AppColors.textHint,
              size: 24,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: isActive ? accentColor : AppColors.textHint,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            // Dot indicator
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: isActive ? 5 : 0,
              height: isActive ? 5 : 0,
              decoration: BoxDecoration(
                color: accentColor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

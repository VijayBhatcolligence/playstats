import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

class FabButton extends ConsumerWidget {
  final VoidCallback onTap;

  const FabButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sportTheme = ref.watch(sportThemeProvider);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          gradient: sportTheme.gradient,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: sportTheme.primary.withValues(alpha: 0.4),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(
          Icons.add_rounded,
          color: Color(0xFF111111),
          size: 28,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

class SportSwitcher extends ConsumerWidget {
  const SportSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentSport = ref.watch(sportProvider);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: SportTheme.all.map((theme) {
          final isActive = theme.sport == currentSport;
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GestureDetector(
              onTap: () =>
                  ref.read(sportProvider.notifier).state = theme.sport,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: isActive
                    ? theme.pillActiveDecoration
                    : BoxDecoration(
                        color: AppColors.bgBorder,
                        borderRadius: BorderRadius.circular(20),
                      ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(theme.emoji, style: const TextStyle(fontSize: 16)),
                    const SizedBox(width: 6),
                    Text(
                      theme.label,
                      style: GoogleFonts.inter(
                        color: isActive
                            ? theme.primary
                            : AppColors.textHint,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

class StatsGrid extends ConsumerWidget {
  const StatsGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sportTheme = ref.watch(sportThemeProvider);
    final sport = ref.watch(sportProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);

    // Sport-specific third stat
    String thirdLabel;
    IconData thirdIcon;

    switch (sport) {
      case 'cricket':
        thirdLabel = 'Runs Scored';
        thirdIcon = Icons.sports_cricket_rounded;
        break;
      case 'volleyball':
        thirdLabel = 'Sets Won';
        thirdIcon = Icons.sports_volleyball_rounded;
        break;
      case 'badminton':
        thirdLabel = 'Games Won';
        thirdIcon = Icons.sports_tennis_rounded;
        break;
      default:
        thirdLabel = 'Stats';
        thirdIcon = Icons.bar_chart_rounded;
    }

    return statsAsync.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            _StatCard(
              icon: Icons.emoji_events_rounded,
              value: '-',
              label: 'Tournaments',
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: Icons.sports_rounded,
              value: '-',
              label: 'Matches',
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: thirdIcon,
              value: '-',
              label: thirdLabel,
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
          ],
        ),
      ),
      error: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            _StatCard(
              icon: Icons.emoji_events_rounded,
              value: '0',
              label: 'Tournaments',
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: Icons.sports_rounded,
              value: '0',
              label: 'Matches',
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
            const SizedBox(width: 10),
            _StatCard(
              icon: thirdIcon,
              value: '0',
              label: thirdLabel,
              color: sportTheme.primary,
              bgTint: sportTheme.bgTint,
            ),
          ],
        ),
      ),
      data: (stats) {
        final tournamentsCount = stats['tournaments'] ?? 0;
        final matchesCount = stats['matches'] ?? 0;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _StatCard(
                icon: Icons.emoji_events_rounded,
                value: '$tournamentsCount',
                label: 'Tournaments',
                color: sportTheme.primary,
                bgTint: sportTheme.bgTint,
              ),
              const SizedBox(width: 10),
              _StatCard(
                icon: Icons.sports_rounded,
                value: '$matchesCount',
                label: 'Matches',
                color: sportTheme.primary,
                bgTint: sportTheme.bgTint,
              ),
              const SizedBox(width: 10),
              _StatCard(
                icon: thirdIcon,
                value: '-',
                label: thirdLabel,
                color: sportTheme.primary,
                bgTint: sportTheme.bgTint,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final Color bgTint;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.bgTint,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.bgBorder, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bgTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

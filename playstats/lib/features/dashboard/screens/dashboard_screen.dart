import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/dashboard/providers/dashboard_providers.dart';
import 'package:playstats/features/dashboard/widgets/app_header.dart';
import 'package:playstats/features/dashboard/widgets/match_card.dart';
import 'package:playstats/features/dashboard/widgets/sport_switcher.dart';
import 'package:playstats/features/dashboard/widgets/stats_grid.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveMatchesAsync = ref.watch(liveMatchesProvider);
    final myMatchesAsync = ref.watch(myMatchesProvider);
    final matchSection = ref.watch(matchSectionProvider);
    final sportTheme = ref.watch(sportThemeProvider);

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // App header
            const AppHeader(),

            const SizedBox(height: 8),

            // Sport switcher pills
            const SportSwitcher(),

            const SizedBox(height: 20),

            // Stats grid
            const StatsGrid(),

            const SizedBox(height: 28),

            // Live Now section
            liveMatchesAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (liveMatches) {
                if (liveMatches.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('LIVE NOW', sportTheme.primary),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 180,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: liveMatches.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: 12),
                        itemBuilder: (_, i) =>
                            MatchCard(data: liveMatches[i]),
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                );
              },
            ),

            // My Matches section
            _sectionLabel('MY MATCHES', sportTheme.primary),
            const SizedBox(height: 12),

            // Match subsection tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _MatchTab(
                    label: 'Created by you',
                    isActive: matchSection == MatchSection.createdByYou,
                    sportTheme: sportTheme,
                    onTap: () => ref
                        .read(matchSectionProvider.notifier)
                        .state = MatchSection.createdByYou,
                  ),
                  const SizedBox(width: 8),
                  _MatchTab(
                    label: 'Following',
                    isActive: matchSection == MatchSection.following,
                    sportTheme: sportTheme,
                    onTap: () => ref
                        .read(matchSectionProvider.notifier)
                        .state = MatchSection.following,
                  ),
                  const SizedBox(width: 8),
                  _MatchTab(
                    label: 'Public',
                    isActive: matchSection == MatchSection.publicMatches,
                    sportTheme: sportTheme,
                    onTap: () => ref
                        .read(matchSectionProvider.notifier)
                        .state = MatchSection.publicMatches,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Match cards list
            myMatchesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              error: (_, __) => Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.liveRed,
                        size: 40,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Failed to load matches',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              data: (myMatches) {
                if (myMatches.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.sports_rounded,
                            color: AppColors.textDim,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No matches yet',
                            style: GoogleFonts.inter(
                              color: AppColors.textMuted,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Create your first match to get started',
                            style: GoogleFonts.inter(
                              color: AppColors.textDim,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: myMatches
                      .map(
                        (match) => Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 6),
                          child: MatchCard(data: match),
                        ),
                      )
                      .toList(),
                );
              },
            ),

            const SizedBox(height: 100), // padding for FAB / bottom nav
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchTab extends StatelessWidget {
  final String label;
  final bool isActive;
  final dynamic sportTheme;
  final VoidCallback onTap;

  const _MatchTab({
    required this.label,
    required this.isActive,
    required this.sportTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: isActive
            ? sportTheme.pillActiveDecoration
            : BoxDecoration(
                color: AppColors.bgBorder,
                borderRadius: BorderRadius.circular(20),
              ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: isActive ? sportTheme.primary : AppColors.textHint,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

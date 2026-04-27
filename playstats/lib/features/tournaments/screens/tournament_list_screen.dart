import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/features/tournaments/screens/tournament_detail_screen.dart';
import 'package:playstats/features/tournaments/widgets/tournament_card.dart';
import 'package:playstats/shared/providers/sport_provider.dart';
import 'package:playstats/features/dashboard/widgets/sport_switcher.dart';

class TournamentListScreen extends ConsumerWidget {
  const TournamentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tournamentsAsync = ref.watch(filteredTournamentsProvider);
    final currentFilter = ref.watch(tournamentFilterProvider);
    final sportTheme = ref.watch(sportThemeProvider);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              'Tournaments',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Sport switcher
          const SportSwitcher(),

          const SizedBox(height: 14),

          // Filter pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: TournamentFilter.values.map((filter) {
                final isActive = filter == currentFilter;
                final label = _filterLabel(filter);

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => ref
                        .read(tournamentFilterProvider.notifier)
                        .state = filter,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: isActive
                          ? sportTheme.pillActiveDecoration
                          : BoxDecoration(
                              color: AppColors.bgBorder,
                              borderRadius: BorderRadius.circular(20),
                            ),
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          color: isActive
                              ? sportTheme.primary
                              : AppColors.textHint,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 16),

          // Tournament list — handles async states
          Expanded(
            child: tournamentsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(
                  color: AppColors.textMuted,
                ),
              ),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: AppColors.liveRed,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to load tournaments',
                      style: GoogleFonts.inter(
                        color: AppColors.textMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pull down to refresh',
                      style: GoogleFonts.inter(
                        color: AppColors.textDim,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () => ref.invalidate(tournamentsProvider),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.bgBorder),
                        ),
                        child: Text(
                          'Retry',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              data: (tournaments) {
                if (tournaments.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.emoji_events_outlined,
                          color: AppColors.textDim,
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No tournaments found',
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Create one using the + button',
                          style: GoogleFonts.inter(
                            color: AppColors.textDim,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(tournamentsProvider);
                    // Wait for the provider to refetch
                    await ref.read(tournamentsProvider.future);
                  },
                  color: sportTheme.primary,
                  backgroundColor: AppColors.bgCard,
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 100),
                    itemCount: tournaments.length,
                    itemBuilder: (context, index) {
                      return TournamentCard(
                        data: tournaments[index],
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TournamentDetailScreen(
                                tournament: tournaments[index],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _filterLabel(TournamentFilter filter) {
    switch (filter) {
      case TournamentFilter.mine:
        return 'Mine';
      case TournamentFilter.all:
        return 'All';
      case TournamentFilter.active:
        return 'Active';
      case TournamentFilter.upcoming:
        return 'Upcoming';
      case TournamentFilter.finished:
        return 'Finished';
    }
  }
}

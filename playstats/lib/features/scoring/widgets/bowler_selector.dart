import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/models/match_player.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';

/// Bottom sheet to select a new bowler at the start of each over.
///
/// Shows bowling team players with their figures if they have bowled.
/// Disables the bowler who bowled the previous over.
class BowlerSelector extends StatelessWidget {
  final List<MatchPlayer> bowlingTeamPlayers;
  final Map<String, BowlerStats> bowlerStats;
  final String? previousOverBowlerId;

  const BowlerSelector({
    super.key,
    required this.bowlingTeamPlayers,
    required this.bowlerStats,
    this.previousOverBowlerId,
  });

  /// Shows the bottom sheet and returns the selected bowler's playerId.
  static Future<String?> show(
    BuildContext context, {
    required List<MatchPlayer> bowlingTeamPlayers,
    required Map<String, BowlerStats> bowlerStats,
    String? previousOverBowlerId,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isDismissible: false,
      enableDrag: false,
      builder: (_) => BowlerSelector(
        bowlingTeamPlayers: bowlingTeamPlayers,
        bowlerStats: bowlerStats,
        previousOverBowlerId: previousOverBowlerId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.85,
      minChildSize: 0.4,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textDim,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'SELECT BOWLER',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose who will bowl this over',
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: bowlingTeamPlayers.length,
                  itemBuilder: (context, index) {
                    final player = bowlingTeamPlayers[index];
                    final isDisabled =
                        player.playerId == previousOverBowlerId;
                    final stats = bowlerStats[player.playerId];
                    final hasBowled = stats != null &&
                        (stats.completedOvers > 0 ||
                            stats.ballsInCurrentOver > 0);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: GestureDetector(
                        onTap: isDisabled
                            ? null
                            : () => Navigator.pop(context, player.playerId),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: isDisabled ? 0.35 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.bgMain,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hasBowled
                                    ? accent.withValues(alpha: 0.25)
                                    : AppColors.bgBorder,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        player.playerName ?? 'Player',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (isDisabled)
                                        Text(
                                          'Bowled last over',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textDim,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (hasBowled)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      stats.figures,
                                      style: GoogleFonts.robotoMono(
                                        color: accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (!isDisabled) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.chevron_right,
                                    color: AppColors.textDim,
                                    size: 20,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

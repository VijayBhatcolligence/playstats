import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/models/match_player.dart';

/// Bottom sheet to select a new batsman after a wicket.
///
/// Shows batting team players who haven't batted yet.
/// Also used to select opening batsmen (striker + non-striker).
class BatsmanSelector extends StatelessWidget {
  final List<MatchPlayer> battingTeamPlayers;
  final Set<String> battedPlayerIds;
  final String title;
  final String subtitle;

  const BatsmanSelector({
    super.key,
    required this.battingTeamPlayers,
    required this.battedPlayerIds,
    this.title = 'SELECT BATSMAN',
    this.subtitle = 'Choose the next batsman',
  });

  /// Shows the bottom sheet and returns the selected batsman's playerId.
  static Future<String?> show(
    BuildContext context, {
    required List<MatchPlayer> battingTeamPlayers,
    required Set<String> battedPlayerIds,
    String title = 'SELECT BATSMAN',
    String subtitle = 'Choose the next batsman',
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
      builder: (_) => BatsmanSelector(
        battingTeamPlayers: battingTeamPlayers,
        battedPlayerIds: battedPlayerIds,
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;
    final available = battingTeamPlayers
        .where((p) => !battedPlayerIds.contains(p.playerId))
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      maxChildSize: 0.85,
      minChildSize: 0.35,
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
                title,
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),

              if (available.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Center(
                    child: Text(
                      'No more batsmen available',
                      style: GoogleFonts.inter(
                        color: AppColors.textDim,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: available.length,
                    itemBuilder: (context, index) {
                      final player = available[index];

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: GestureDetector(
                          onTap: () =>
                              Navigator.pop(context, player.playerId),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.bgMain,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.bgBorder,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                if (player.battingOrder != null)
                                  Container(
                                    width: 28,
                                    height: 28,
                                    margin: const EdgeInsets.only(right: 12),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${player.battingOrder}',
                                      style: GoogleFonts.inter(
                                        color: accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    player.playerName ?? 'Player',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (player.isKeeper)
                                  _badge('WK', accent),
                                if (player.isCaptain)
                                  _badge('C', AppColors.textMuted),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right,
                                  color: AppColors.textDim,
                                  size: 20,
                                ),
                              ],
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

  Widget _badge(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

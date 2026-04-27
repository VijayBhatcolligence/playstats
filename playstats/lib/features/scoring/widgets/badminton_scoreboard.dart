import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/scoring/models/set_result.dart';
import 'package:playstats/features/scoring/widgets/service_indicator.dart';

/// Score display widget for badminton.
///
/// Shows:
/// - Big score "15 -- 12"
/// - "Game 2" label
/// - Games won dots (filled/empty)
/// - Game history row (e.g., "21-18, 19-21")
/// - Service indicator
/// - Interval indicator when leading score reaches 11
class BadmintonScoreboard extends StatelessWidget {
  final String teamAName;
  final String teamBName;
  final int teamAScore;
  final int teamBScore;
  final int currentGame;
  final int teamAGamesWon;
  final int teamBGamesWon;
  final int gamesToWin;
  final List<SetResult> completedGames;
  final String servingName;
  final bool isAtInterval;
  final Color accentColor;

  const BadmintonScoreboard({
    super.key,
    required this.teamAName,
    required this.teamBName,
    required this.teamAScore,
    required this.teamBScore,
    required this.currentGame,
    required this.teamAGamesWon,
    required this.teamBGamesWon,
    required this.gamesToWin,
    required this.completedGames,
    required this.servingName,
    required this.isAtInterval,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final totalGames = gamesToWin * 2 - 1; // best of 3 = 3

    return Column(
      children: [
        // ── Games won dots & history ──
        _buildGamesRow(totalGames),

        const SizedBox(height: 8),

        // ── Game history row ──
        if (completedGames.isNotEmpty) ...[
          _buildGameHistory(),
          const SizedBox(height: 12),
        ],

        // ── Service indicator ──
        ServiceIndicator(
          serverName: servingName,
          accentColor: accentColor,
        ),

        const SizedBox(height: 16),

        // ── Big score ──
        _buildBigScore(),

        const SizedBox(height: 6),

        // ── Game label ──
        Text(
          'Game $currentGame',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),

        // ── Interval indicator ──
        if (isAtInterval) ...[
          const SizedBox(height: 10),
          _buildIntervalBadge(),
        ],
      ],
    );
  }

  /// Big "15 -- 12" score display.
  Widget _buildBigScore() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // Team A score
        Text(
          '$teamAScore',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 56,
            fontWeight: FontWeight.w900,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '\u2014', // em dash
            style: GoogleFonts.inter(
              color: AppColors.textDim,
              fontSize: 32,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
        // Team B score
        Text(
          '$teamBScore',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 56,
            fontWeight: FontWeight.w900,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  /// Games won dots: filled for won, empty for remaining.
  Widget _buildGamesRow(int totalGames) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Team A name (truncated)
          Expanded(
            child: Text(
              teamAName,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),

          // Team A dots
          Row(
            children: List.generate(gamesToWin, (i) {
              final won = i < teamAGamesWon;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: won ? accentColor : Colors.transparent,
                    border: Border.all(
                      color: won
                          ? accentColor
                          : AppColors.textDim,
                      width: 1.5,
                    ),
                  ),
                ),
              );
            }),
          ),

          // Separator
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Games',
              style: GoogleFonts.inter(
                color: AppColors.textHint,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),

          // Team B dots
          Row(
            children: List.generate(gamesToWin, (i) {
              final won = i < teamBGamesWon;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: won ? accentColor : Colors.transparent,
                    border: Border.all(
                      color: won
                          ? accentColor
                          : AppColors.textDim,
                      width: 1.5,
                    ),
                  ),
                ),
              );
            }),
          ),

          const SizedBox(width: 12),

          // Team B name (truncated)
          Expanded(
            child: Text(
              teamBName,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.left,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// Game history row showing completed game scores.
  Widget _buildGameHistory() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'History: ',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        ...completedGames.asMap().entries.map((entry) {
          final idx = entry.key;
          final game = entry.value;
          return Row(
            children: [
              if (idx > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    ',',
                    style: GoogleFonts.inter(
                      color: AppColors.textDim,
                      fontSize: 11,
                    ),
                  ),
                ),
              Text(
                '${game.teamAFinalScore}-${game.teamBFinalScore}',
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  /// Amber "Interval" badge shown when leading score reaches 11.
  Widget _buildIntervalBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.amber.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.pause_circle_outline_rounded,
            size: 16,
            color: Colors.amber.shade700,
          ),
          const SizedBox(width: 6),
          Text(
            'Interval at 11',
            style: GoogleFonts.inter(
              color: Colors.amber.shade700,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

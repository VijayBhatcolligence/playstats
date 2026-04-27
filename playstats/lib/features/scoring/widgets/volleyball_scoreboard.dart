import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/scoring/models/set_result.dart';
import 'package:playstats/features/scoring/widgets/set_history_bar.dart';

/// Large centered score display for volleyball.
///
/// Shows:
/// - Sets won indicators (filled/empty dots)
/// - Set history (compact row of completed set scores)
/// - Big "22 - 19" current set score
/// - "Current Set 3" label
class VolleyballScoreboard extends StatelessWidget {
  final int teamAScore;
  final int teamBScore;
  final int teamASetsWon;
  final int teamBSetsWon;
  final int currentSet;
  final int totalSets;
  final List<SetResult> completedSets;
  final String teamAId;
  final String teamAName;
  final String teamBName;
  final Color accent;

  const VolleyballScoreboard({
    super.key,
    required this.teamAScore,
    required this.teamBScore,
    required this.teamASetsWon,
    required this.teamBSetsWon,
    required this.currentSet,
    required this.totalSets,
    required this.completedSets,
    required this.teamAId,
    required this.teamAName,
    required this.teamBName,
    this.accent = const Color(0xFF06B6D4),
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Sets won indicators
        _setsWonRow(),
        const SizedBox(height: 8),

        // Set history
        SetHistoryBar(
          completedSets: completedSets,
          teamAId: teamAId,
          accent: accent,
        ),
        if (completedSets.isNotEmpty) const SizedBox(height: 16),

        // Team names row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  teamAName,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 40),
              Expanded(
                child: Text(
                  teamBName,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // Big score display: "22 — 19"
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$teamAScore',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 36,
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
                  fontSize: 28,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
            Text(
              '$teamBScore',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 36,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),

        // "Current Set 3"
        Text(
          'Current Set $currentSet',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  /// Row of filled/empty circles representing sets won.
  /// Team A dots on the left, Team B dots on the right.
  Widget _setsWonRow() {
    final setsToWin = (totalSets + 1) ~/ 2;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Team A set dots
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(setsToWin, (i) {
            final won = i < teamASetsWon;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: won ? accent : Colors.transparent,
                  border: Border.all(
                    color: won ? accent : AppColors.bgBorder,
                    width: 1.5,
                  ),
                ),
              ),
            );
          }),
        ),

        // Separator
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Sets',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),

        // Team B set dots
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(setsToWin, (i) {
            final won = i < teamBSetsWon;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: won ? accent : Colors.transparent,
                  border: Border.all(
                    color: won ? accent : AppColors.bgBorder,
                    width: 1.5,
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

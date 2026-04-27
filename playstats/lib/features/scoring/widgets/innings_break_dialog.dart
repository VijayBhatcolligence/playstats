import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';

/// Modal bottom sheet shown when the 1st innings completes.
///
/// Displays score summary, top scorer, top bowler, extras, and target.
/// User must tap "Start 2nd Innings" to proceed.
class InningsBreakDialog extends StatelessWidget {
  final LiveScoringState state;
  final VoidCallback onStartSecondInnings;

  const InningsBreakDialog({
    super.key,
    required this.state,
    required this.onStartSecondInnings,
  });

  /// Show the innings break dialog as a non-dismissible bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required LiveScoringState state,
    required VoidCallback onStartSecondInnings,
  }) {
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InningsBreakDialog(
        state: state,
        onStartSecondInnings: onStartSecondInnings,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;
    final innings1 = state.innings1;
    if (innings1 == null) return const SizedBox.shrink();

    final target = innings1.totalRuns + 1;

    // Find batting team name
    final battingTeamName = innings1.battingTeamId == state.teamAId
        ? state.teamAName
        : state.teamBName;

    // Find bowling team name (will bat second)
    final bowlingTeamName = innings1.bowlingTeamId == state.teamAId
        ? state.teamAName
        : state.teamBName;

    // Top scorer
    final topScorer = _findTopScorer();
    // Top bowler
    final topBowler = _findTopBowler();

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.1),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              '1st Innings Complete!',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 20),

            // Score summary
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.bgMain,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.bgBorder),
              ),
              child: Column(
                children: [
                  Text(
                    battingTeamName,
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${innings1.totalRuns}/${innings1.totalWickets} (${innings1.totalOvers} ov)',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Top scorer + Top bowler row
            Row(
              children: [
                if (topScorer != null)
                  Expanded(
                    child: _statCard(
                      icon: Icons.sports_cricket,
                      label: 'TOP SCORER',
                      value: topScorer.name,
                      detail:
                          '${topScorer.runs} (${topScorer.balls})',
                      accent: accent,
                    ),
                  ),
                if (topScorer != null && topBowler != null)
                  const SizedBox(width: 12),
                if (topBowler != null)
                  Expanded(
                    child: _statCard(
                      icon: Icons.sports_baseball,
                      label: 'TOP BOWLER',
                      value: topBowler.name,
                      detail:
                          '${topBowler.wickets}/${topBowler.runsConceded} (${topBowler.completedOvers}.${topBowler.ballsInCurrentOver})',
                      accent: accent,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Extras breakdown
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.bgMain,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Extras: ${innings1.totalExtras} (Wd ${innings1.extrasWides}, Nb ${innings1.extrasNoBalls}, B ${innings1.extrasByes}, Lb ${innings1.extrasLegByes})',
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 24),

            // Target
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.15),
                    accent.withValues(alpha: 0.05),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    '$bowlingTeamName needs',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$target',
                    style: GoogleFonts.inter(
                      color: accent,
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    'runs to win',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Start 2nd Innings button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  onStartSecondInnings();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: AppColors.bgMain,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Start 2nd Innings',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required String detail,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgMain,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.bgBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 12),
              const SizedBox(width: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            detail,
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  BatsmanStats? _findTopScorer() {
    BatsmanStats? top;
    for (final entry in state.batsmanStats.values) {
      if (top == null || entry.runs > top.runs) {
        top = entry;
      }
    }
    return top;
  }

  BowlerStats? _findTopBowler() {
    BowlerStats? top;
    for (final entry in state.bowlerStats.values) {
      if (top == null ||
          entry.wickets > top.wickets ||
          (entry.wickets == top.wickets &&
              entry.runsConceded < top.runsConceded)) {
        top = entry;
      }
    }
    return top;
  }
}

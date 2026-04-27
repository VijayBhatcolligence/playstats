import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/scoring/models/set_result.dart';

/// Compact horizontal display of completed set scores.
///
/// Each set shows "25-19" with the winner's score in accent color
/// and the loser's score in muted text. Scrollable if many sets.
class SetHistoryBar extends StatelessWidget {
  final List<SetResult> completedSets;
  final String teamAId;
  final Color accent;

  const SetHistoryBar({
    super.key,
    required this.completedSets,
    required this.teamAId,
    this.accent = const Color(0xFF06B6D4),
  });

  @override
  Widget build(BuildContext context) {
    if (completedSets.isEmpty) {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < completedSets.length; i++) ...[
            if (i > 0) _separator(),
            _setScore(completedSets[i]),
          ],
        ],
      ),
    );
  }

  Widget _separator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        ',',
        style: GoogleFonts.inter(
          color: AppColors.textDim,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _setScore(SetResult set) {
    final teamAWon = set.winnerTeamId == teamAId;
    final scoreA = set.teamAFinalScore;
    final scoreB = set.teamBFinalScore;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$scoreA',
          style: GoogleFonts.inter(
            color: teamAWon ? accent : AppColors.textMuted,
            fontSize: 13,
            fontWeight: teamAWon ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          '-',
          style: GoogleFonts.inter(
            color: AppColors.textDim,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          '$scoreB',
          style: GoogleFonts.inter(
            color: !teamAWon ? accent : AppColors.textMuted,
            fontSize: 13,
            fontWeight: !teamAWon ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

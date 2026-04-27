import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/providers/scorecard_providers.dart';

/// Table widget showing bowling stats for one innings.
///
/// Columns: Bowler, O, M, R, W, Econ
/// Highlights best bowling figures with accent color.
class BowlingCard extends StatelessWidget {
  final String teamName;
  final List<ScorecardBowler> bowlers;

  const BowlingCard({
    super.key,
    required this.teamName,
    required this.bowlers,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

    // Determine best bowling figures (most wickets, then fewest runs)
    String? bestBowlerId;
    if (bowlers.isNotEmpty) {
      final sorted = List<ScorecardBowler>.from(bowlers)
        ..sort((a, b) {
          if (b.wickets != a.wickets) return b.wickets.compareTo(a.wickets);
          return a.runsConceded.compareTo(b.runsConceded);
        });
      if (sorted.first.wickets > 0) {
        bestBowlerId = sorted.first.playerId;
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.bgBorder.withValues(alpha: 0.5),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Text(
              'BOWLING — $teamName',
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),

          // Column headers
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(
                    'BOWLER',
                    style: _headerStyle,
                  ),
                ),
                _statHeader('O'),
                _statHeader('M'),
                _statHeader('R'),
                _statHeader('W'),
                _statHeader('Econ', flex: 2),
              ],
            ),
          ),

          Divider(height: 1, color: AppColors.bgBorder, indent: 14, endIndent: 14),

          // Bowler rows
          ...bowlers.map((b) => _bowlerRow(b, accent, b.playerId == bestBowlerId)),

          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _bowlerRow(ScorecardBowler b, Color accent, bool isBest) {
    final nameColor = isBest ? accent : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              b.name,
              style: GoogleFonts.inter(
                color: nameColor,
                fontSize: 13,
                fontWeight: isBest ? FontWeight.w700 : FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _statValue(b.oversDisplay),
          _statValue('${b.maidens}'),
          _statValue('${b.runsConceded}'),
          _statValue('${b.wickets}', bold: b.wickets > 0),
          _statValue(b.economy.toStringAsFixed(1), flex: 2),
        ],
      ),
    );
  }

  Widget _statHeader(String label, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        textAlign: TextAlign.right,
        style: _headerStyle,
      ),
    );
  }

  Widget _statValue(String value, {int flex = 1, bool bold = false}) {
    return Expanded(
      flex: flex,
      child: Text(
        value,
        textAlign: TextAlign.right,
        style: GoogleFonts.inter(
          color: AppColors.textSecondary,
          fontSize: 13,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  TextStyle get _headerStyle => GoogleFonts.inter(
        color: AppColors.textHint,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      );
}

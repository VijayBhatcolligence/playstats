import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';

/// Compact display showing current batsmen and bowler stats.
///
/// - Current batsmen: *Name1 45(32) 4x4 2x6 | Name2 12(8)
/// - Current bowler: Name 3-0-28-2 (O-M-R-W)
/// - Star (*) indicates on strike.
class MiniScorecard extends StatelessWidget {
  final String? onStrikeBatsmanId;
  final String? nonStrikerId;
  final String? currentBowlerId;
  final Map<String, BatsmanStats> batsmanStats;
  final Map<String, BowlerStats> bowlerStats;

  const MiniScorecard({
    super.key,
    this.onStrikeBatsmanId,
    this.nonStrikerId,
    this.currentBowlerId,
    required this.batsmanStats,
    required this.bowlerStats,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;
    final striker = onStrikeBatsmanId != null
        ? batsmanStats[onStrikeBatsmanId]
        : null;
    final nonStriker = nonStrikerId != null
        ? batsmanStats[nonStrikerId]
        : null;
    final bowler = currentBowlerId != null
        ? bowlerStats[currentBowlerId]
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        border: Border(
          bottom: BorderSide(color: AppColors.bgBorder, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Batsmen row
          Row(
            children: [
              Icon(Icons.sports_cricket, color: accent, size: 14),
              const SizedBox(width: 6),
              Expanded(
                child: Row(
                  children: [
                    // Striker
                    if (striker != null) ...[
                      _batsmanChip(striker, isOnStrike: true, accent: accent),
                    ] else
                      Text(
                        'No striker',
                        style: GoogleFonts.inter(
                          color: AppColors.textDim,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '|',
                        style: GoogleFonts.inter(
                          color: AppColors.textDim,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    // Non-striker
                    if (nonStriker != null) ...[
                      _batsmanChip(nonStriker,
                          isOnStrike: false, accent: accent),
                    ] else
                      Text(
                        'No non-striker',
                        style: GoogleFonts.inter(
                          color: AppColors.textDim,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Bowler row
          Row(
            children: [
              Icon(Icons.sports_baseball, color: AppColors.textMuted, size: 14),
              const SizedBox(width: 6),
              if (bowler != null) ...[
                Text(
                  bowler.name,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  bowler.figures,
                  style: GoogleFonts.robotoMono(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (bowler.economy > 0) ...[
                  const SizedBox(width: 6),
                  Text(
                    'Econ: ${bowler.economy.toStringAsFixed(1)}',
                    style: GoogleFonts.inter(
                      color: AppColors.textDim,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ] else
                Text(
                  'Select a bowler',
                  style: GoogleFonts.inter(
                    color: AppColors.textDim,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _batsmanChip(BatsmanStats stats,
      {required bool isOnStrike, required Color accent}) {
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isOnStrike)
            Text(
              '*',
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          Flexible(
            child: Text(
              stats.name,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: isOnStrike
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: isOnStrike ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${stats.runs}(${stats.balls})',
            style: GoogleFonts.robotoMono(
              color: isOnStrike
                  ? AppColors.textPrimary
                  : AppColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (isOnStrike && (stats.fours > 0 || stats.sixes > 0)) ...[
            const SizedBox(width: 4),
            if (stats.fours > 0)
              Text(
                '${stats.fours}x4',
                style: GoogleFonts.inter(
                  color: const Color(0xFF60a5fa),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (stats.sixes > 0) ...[
              const SizedBox(width: 2),
              Text(
                '${stats.sixes}x6',
                style: GoogleFonts.inter(
                  color: const Color(0xFF34d399),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/providers/scorecard_providers.dart';

/// Table widget showing batting stats for one innings.
///
/// Columns: Batsman, R, B, 4s, 6s, SR
/// Highlights not-out batsmen with accent color.
/// Shows dismissal text below name in muted color.
/// Totals row at bottom with extras breakdown.
class BattingCard extends StatelessWidget {
  final String teamName;
  final List<ScorecardBatsman> batsmen;
  final int totalRuns;
  final int totalWickets;
  final double totalOvers;
  final double runRate;
  final int extrasTotal;
  final int extrasWides;
  final int extrasNoBalls;
  final int extrasByes;
  final int extrasLegByes;

  const BattingCard({
    super.key,
    required this.teamName,
    required this.batsmen,
    required this.totalRuns,
    required this.totalWickets,
    required this.totalOvers,
    required this.runRate,
    required this.extrasTotal,
    required this.extrasWides,
    required this.extrasNoBalls,
    required this.extrasByes,
    required this.extrasLegByes,
  });

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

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
              'BATTING — $teamName',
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
                    'BATSMAN',
                    style: _headerStyle,
                  ),
                ),
                _statHeader('R', flex: 1),
                _statHeader('B', flex: 1),
                _statHeader('4s', flex: 1),
                _statHeader('6s', flex: 1),
                _statHeader('SR', flex: 2),
              ],
            ),
          ),

          Divider(height: 1, color: AppColors.bgBorder, indent: 14, endIndent: 14),

          // Batsman rows
          ...batsmen.map((b) => _batsmanRow(b, accent)),

          // Extras row
          Divider(height: 1, color: AppColors.bgBorder, indent: 14, endIndent: 14),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Text(
                  'Extras',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _extrasBreakdown(),
                    style: GoogleFonts.inter(
                      color: AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '$extrasTotal',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),

          // Total row
          Divider(height: 1, color: AppColors.bgBorder, indent: 14, endIndent: 14),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Text(
                  'Total',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  '$totalRuns/$totalWickets',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '($totalOvers ov)',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'RR: ${runRate.toStringAsFixed(2)}',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _batsmanRow(ScorecardBatsman b, Color accent) {
    final notOut = !b.isOut;
    final nameColor = notOut ? accent : AppColors.textSecondary;

    // Build name suffix
    String suffix = '';
    if (b.isCaptain) suffix += ' (c)';
    if (b.isKeeper) suffix += ' (wk)';
    if (notOut) suffix += ' *';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b.name}$suffix',
                  style: GoogleFonts.inter(
                    color: nameColor,
                    fontSize: 13,
                    fontWeight: notOut ? FontWeight.w700 : FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (b.isOut && b.dismissalText != null)
                  Text(
                    b.dismissalText!,
                    style: GoogleFonts.inter(
                      color: AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      fontStyle: FontStyle.italic,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          _statValue('${b.runs}', flex: 1, bold: true),
          _statValue('${b.balls}', flex: 1),
          _statValue('${b.fours}', flex: 1),
          _statValue('${b.sixes}', flex: 1),
          _statValue(b.strikeRate.toStringAsFixed(1), flex: 2),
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

  String _extrasBreakdown() {
    final parts = <String>[];
    if (extrasWides > 0) parts.add('Wd $extrasWides');
    if (extrasNoBalls > 0) parts.add('Nb $extrasNoBalls');
    if (extrasByes > 0) parts.add('B $extrasByes');
    if (extrasLegByes > 0) parts.add('Lb $extrasLegByes');
    if (parts.isEmpty) return '(none)';
    return '(${parts.join(', ')})';
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/dashboard/widgets/live_badge.dart';
import 'package:playstats/features/matches/screens/match_detail_screen.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

enum MatchStatus { live, finished, upcoming }

class MatchCardData {
  final String? matchId;
  final String team1;
  final String team2;
  final String score1;
  final String score2;
  final String subtitle;
  final MatchStatus status;
  final String? result;

  const MatchCardData({
    this.matchId,
    required this.team1,
    required this.team2,
    this.score1 = '',
    this.score2 = '',
    this.subtitle = '',
    this.status = MatchStatus.upcoming,
    this.result,
  });
}

class MatchCard extends ConsumerWidget {
  final MatchCardData data;

  const MatchCard({super.key, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sportTheme = ref.watch(sportThemeProvider);

    return GestureDetector(
      onTap: data.matchId != null
          ? () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      MatchDetailScreen(matchId: data.matchId!),
                ),
              );
            }
          : null,
      child: Container(
      width: 280,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Status badge + subtitle row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (data.status == MatchStatus.live) const LiveBadge(),
              if (data.status == MatchStatus.finished) const FinishedBadge(),
              if (data.status == MatchStatus.upcoming)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: sportTheme.bgTint,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: sportTheme.borderTint),
                  ),
                  child: Text(
                    'UPCOMING',
                    style: GoogleFonts.inter(
                      color: sportTheme.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              Text(
                data.subtitle,
                style: GoogleFonts.inter(
                  color: AppColors.textDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Team 1
          _buildTeamRow(data.team1, data.score1, sportTheme.primary),

          const SizedBox(height: 8),

          // Divider
          Container(height: 1, color: AppColors.bgBorder),

          const SizedBox(height: 8),

          // Team 2
          _buildTeamRow(data.team2, data.score2, sportTheme.primary),

          // Result text
          if (data.result != null) ...[
            const SizedBox(height: 10),
            Text(
              data.result!,
              style: GoogleFonts.inter(
                color: AppColors.resultGreen,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
      ),
    );
  }

  Widget _buildTeamRow(String team, String score, Color accentColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            team,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (score.isNotEmpty)
          Text(
            score,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    );
  }
}

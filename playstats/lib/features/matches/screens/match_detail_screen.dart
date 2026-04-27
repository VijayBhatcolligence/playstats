import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/matches/providers/match_providers.dart';
import 'package:playstats/features/scoring/screens/score_entry_screen.dart';
import 'package:playstats/features/scoring/screens/full_scorecard_screen.dart';
import 'package:playstats/features/scoring/providers/live_scoring_read_providers.dart';
import 'package:playstats/features/scoring/models/innings_model.dart';
import 'package:playstats/core/api/vercel_api_service.dart';

/// Full-page match detail screen.
///
/// Shows match metadata, team scores (sport-specific layout),
/// live notes, result, and "Enter Score" / "View Standings" buttons.
class MatchDetailScreen extends ConsumerWidget {
  final String matchId;

  const MatchDetailScreen({super.key, required this.matchId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchDetailProvider(matchId));

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: matchAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.textMuted),
          ),
          error: (e, _) => _buildErrorState(context),
          data: (match) {
            if (match == null) return _buildErrorState(context);
            return _MatchDetailContent(match: match);
          },
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Column(
      children: [
        _SimpleAppBar(title: 'Match Detail'),
        Expanded(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, color: AppColors.liveRed, size: 40),
                const SizedBox(height: 10),
                Text(
                  'Failed to load match',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Text(
                    'Go Back',
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Simple AppBar ──────────────────────────────────────────────────────────

class _SimpleAppBar extends StatelessWidget {
  final String title;

  const _SimpleAppBar({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.bgBorder, width: 1),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            title,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Content ────────────────────────────────────────────────────────────────

class _MatchDetailContent extends ConsumerStatefulWidget {
  final MatchDetailData match;

  const _MatchDetailContent({required this.match});

  @override
  ConsumerState<_MatchDetailContent> createState() =>
      _MatchDetailContentState();
}

class _MatchDetailContentState extends ConsumerState<_MatchDetailContent> {
  MatchDetailData get match => widget.match;

  SportTheme get _sportTheme =>
      SportTheme.fromSport(match.sportName.toLowerCase());

  bool get _isCricket => match.sportName.toLowerCase() == 'cricket';

  @override
  Widget build(BuildContext context) {
    final isAdminAsync = ref.watch(isScoreAdminProvider(match.tournamentId));
    final theme = _sportTheme;

    return Column(
      children: [
        // ── AppBar ──
        _buildAppBar(context, theme),

        // ── Scrollable content ──
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),

                // Tournament name + round
                Text(
                  match.tournamentName,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (match.round != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Round: ${match.round}',
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // ── Team names with initials ──
                _buildTeamsRow(theme),

                const SizedBox(height: 20),

                // ── Score display (sport-specific) ──
                // Try detailed scoring data first, fall back to basic scores
                if (_isCricket)
                  _buildDetailedCricketOrFallback(ref, theme)
                else
                  _buildDetailedSetsOrFallback(ref, theme),

                // ── Live note ──
                ..._buildLiveNote(),

                // ── Result text ──
                ..._buildResult(),

                const SizedBox(height: 28),

                // ── Enter Score button (admin only) ──
                isAdminAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (isAdmin) {
                    if (!isAdmin) return const SizedBox.shrink();
                    return _buildEnterScoreButton(context, theme);
                  },
                ),

                const SizedBox(height: 12),

                // ── View Scorecard button (visible to all) ──
                _buildViewScorecardButton(context, theme),

                // ── Delete Match button (admin only) ──
                isAdminAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (isAdmin) {
                    if (!isAdmin) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _buildDeleteMatchButton(context, ref, theme),
                    );
                  },
                ),

                const SizedBox(height: 12),

                // ── View Standings button ──
                _buildViewStandingsButton(context, theme),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context, SportTheme theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.bgBorder, width: 1),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              match.matchNumber != null
                  ? 'Match #${match.matchNumber}'
                  : 'Match Detail',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          _buildStatusBadge(theme),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(SportTheme theme) {
    Color bgColor;
    Color textColor;
    String text;
    bool pulsing = false;

    switch (match.status.toLowerCase()) {
      case 'live':
      case 'in_progress':
        bgColor = AppColors.liveRed;
        textColor = Colors.white;
        text = 'LIVE';
        pulsing = true;
        break;
      case 'completed':
      case 'finished':
        bgColor = AppColors.finishedBg;
        textColor = AppColors.finishedText;
        text = 'COMPLETED';
        break;
      default:
        bgColor = const Color(0xFF1e293b);
        textColor = AppColors.textMuted;
        text = 'UPCOMING';
    }

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pulsing) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: GoogleFonts.inter(
              color: textColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );

    if (pulsing) return _PulsingWidget(child: badge);
    return badge;
  }

  // ── Teams row ─────────────────────────────────────────────────────────────
  Widget _buildTeamsRow(SportTheme theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Row(
        children: [
          // Team A
          Expanded(
            child: Column(
              children: [
                _buildTeamInitial(match.teamAName, theme),
                const SizedBox(height: 8),
                Text(
                  match.teamAName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          // VS
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: theme.bgTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.borderTint, width: 1),
            ),
            child: Text(
              'VS',
              style: GoogleFonts.inter(
                color: theme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          // Team B
          Expanded(
            child: Column(
              children: [
                _buildTeamInitial(match.teamBName, theme),
                const SizedBox(height: 8),
                Text(
                  match.teamBName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamInitial(String name, SportTheme theme) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: theme.bgTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderTint, width: 1),
      ),
      child: Center(
        child: Text(
          initial,
          style: GoogleFonts.inter(
            color: theme.primary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ── Cricket scoreboard ────────────────────────────────────────────────────
  Widget _buildCricketScoreboard(SportTheme theme) {
    if (match.scores.isEmpty) {
      return _buildNoScoresPlaceholder();
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0d1117),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        children: [
          // Header row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.bgBorder),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Team',
                    style: GoogleFonts.inter(
                      color: AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                ...match.scores.map((s) => SizedBox(
                      width: 80,
                      child: Center(
                        child: Text(
                          'Inn ${s.inningsOrSet}',
                          style: GoogleFonts.inter(
                            color: AppColors.textHint,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    )),
              ],
            ),
          ),
          // Team A row
          _buildCricketTeamRow(match.teamAName, true, theme),
          Container(height: 1, color: AppColors.bgBorder),
          // Team B row
          _buildCricketTeamRow(match.teamBName, false, theme),
        ],
      ),
    );
  }

  Widget _buildCricketTeamRow(
      String teamName, bool isTeamA, SportTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              teamName,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ...match.scores.map((s) {
            final score =
                isTeamA ? (s.teamAScore ?? '-') : (s.teamBScore ?? '-');
            return SizedBox(
              width: 80,
              child: Center(
                child: Text(
                  score,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Sets display (Volleyball / Badminton) ─────────────────────────────────
  Widget _buildSetsScoreDisplay(SportTheme theme) {
    if (match.scores.isEmpty) {
      return _buildNoScoresPlaceholder();
    }

    // Count sets won by each team
    int teamASetsWon = 0;
    int teamBSetsWon = 0;
    for (final s in match.scores) {
      final aScore = int.tryParse(s.teamAScore ?? '0') ?? 0;
      final bScore = int.tryParse(s.teamBScore ?? '0') ?? 0;
      if (aScore > bScore) {
        teamASetsWon++;
      } else if (bScore > aScore) {
        teamBSetsWon++;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF0d1117),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        children: [
          // Big sets score
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  match.teamAName,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '$teamASetsWon',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '-',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$teamBSetsWon',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  match.teamBName,
                  textAlign: TextAlign.left,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Individual set scores
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: match.scores.map((s) {
              final unitLabel =
                  match.sportName.toLowerCase() == 'volleyball' ? 'Set' : 'Game';
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.bgBorder, width: 1),
                ),
                child: Text(
                  '$unitLabel ${s.inningsOrSet}: ${s.teamAScore ?? "0"} - ${s.teamBScore ?? "0"}',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Detailed cricket display (from innings table) or fallback ───────────
  Widget _buildDetailedCricketOrFallback(WidgetRef ref, SportTheme theme) {
    final inningsAsync = ref.watch(matchInningsReadProvider(match.id));
    return inningsAsync.when(
      loading: () => _buildCricketScoreboard(theme),
      error: (_, __) => _buildCricketScoreboard(theme),
      data: (innings) {
        if (innings.isEmpty) return _buildCricketScoreboard(theme);
        return _buildDetailedCricketScoreboard(theme, innings);
      },
    );
  }

  Widget _buildDetailedCricketScoreboard(
      SportTheme theme, List<InningsModel> innings) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0d1117),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        children: [
          // Header row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.bgBorder),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Team',
                    style: GoogleFonts.inter(
                      color: AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                ...innings.map((inn) => SizedBox(
                      width: 100,
                      child: Center(
                        child: Text(
                          'Inn ${inn.inningsNumber}',
                          style: GoogleFonts.inter(
                            color: AppColors.textHint,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    )),
              ],
            ),
          ),
          // Team rows — find which team batted in each innings
          _buildDetailedCricketTeamRow(
              match.teamAName, match.teamAId, innings, theme),
          Container(height: 1, color: AppColors.bgBorder),
          _buildDetailedCricketTeamRow(
              match.teamBName, match.teamBId, innings, theme),
        ],
      ),
    );
  }

  Widget _buildDetailedCricketTeamRow(
      String teamName, String teamId, List<dynamic> innings, SportTheme theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              teamName,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ...innings.map((inn) {
            final isBatting = inn.battingTeamId == teamId;
            final display = isBatting ? inn.scoreDisplay : '-';
            return SizedBox(
              width: 100,
              child: Center(
                child: Text(
                  display,
                  style: GoogleFonts.inter(
                    color: isBatting
                        ? AppColors.textPrimary
                        : AppColors.textDim,
                    fontSize: isBatting ? 14 : 13,
                    fontWeight: isBatting ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Detailed sets/games display or fallback ───────────────────────────────
  Widget _buildDetailedSetsOrFallback(WidgetRef ref, SportTheme theme) {
    final setResultsAsync = ref.watch(matchSetResultsProvider(match.id));
    return setResultsAsync.when(
      loading: () => _buildSetsScoreDisplay(theme),
      error: (_, __) => _buildSetsScoreDisplay(theme),
      data: (setResults) {
        if (setResults.isEmpty) return _buildSetsScoreDisplay(theme);
        return _buildDetailedSetsDisplay(theme, setResults);
      },
    );
  }

  Widget _buildDetailedSetsDisplay(SportTheme theme, List<dynamic> setResults) {
    // Count sets/games won by each team
    int teamASetsWon = 0;
    int teamBSetsWon = 0;
    for (final r in setResults) {
      if (r.winnerTeamId == match.teamAId) {
        teamASetsWon++;
      } else if (r.winnerTeamId == match.teamBId) {
        teamBSetsWon++;
      }
    }

    final unitLabel =
        match.sportName.toLowerCase() == 'volleyball' ? 'Set' : 'Game';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF0d1117),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        children: [
          // Big sets score
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  match.teamAName,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '$teamASetsWon',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '-',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$teamBSetsWon',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  match.teamBName,
                  textAlign: TextAlign.left,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Individual set/game scores
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: setResults.map((r) {
              final isTeamAWinner = r.winnerTeamId == match.teamAId;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.bgBorder, width: 1),
                ),
                child: Text(
                  '$unitLabel ${r.setOrGameNumber}: ${r.teamAFinalScore} - ${r.teamBFinalScore}',
                  style: GoogleFonts.inter(
                    color: isTeamAWinner
                        ? AppColors.textSecondary
                        : AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNoScoresPlaceholder() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF0d1117),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        children: [
          Icon(Icons.scoreboard_outlined,
              color: AppColors.textDim, size: 36),
          const SizedBox(height: 10),
          Text(
            'No scores yet',
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Live note ─────────────────────────────────────────────────────────────
  List<Widget> _buildLiveNote() {
    // Find the current / latest live note
    String? note;
    for (final s in match.scores.reversed) {
      if (s.liveNote != null && s.liveNote!.isNotEmpty) {
        note = s.liveNote;
        break;
      }
    }
    if (note == null) return [];

    return [
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0x14FBBF24), // rgba(251,191,36,0.08)
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: const Color(0x33FBBF24), // rgba(251,191,36,0.2)
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded,
                color: const Color(0xFFFBBF24), size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                note,
                style: GoogleFonts.inter(
                  color: const Color(0xFFFBBF24),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  // ── Result ────────────────────────────────────────────────────────────────
  List<Widget> _buildResult() {
    if (match.status.toLowerCase() != 'completed' &&
        match.status.toLowerCase() != 'finished') {
      return [];
    }

    // Find result text from scores
    String? resultText;
    for (final s in match.scores.reversed) {
      if (s.result != null && s.result!.isNotEmpty) {
        resultText = s.result;
        break;
      }
    }

    // Fallback: determine from winnerTeamId
    if (resultText == null && match.winnerTeamId != null) {
      final isTeamAWinner = match.winnerTeamId == match.teamAId;
      final winnerName = isTeamAWinner ? match.teamAName : match.teamBName;
      resultText = '$winnerName won';
    }

    if (resultText == null) return [];

    return [
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.finishedBg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            const Text('\u{1F3C6}', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                resultText,
                style: GoogleFonts.inter(
                  color: AppColors.resultGreen,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  bool get _isCompleted {
    final s = match.status.toLowerCase();
    return s == 'completed' || s == 'finished';
  }

  // ── Enter Score button ────────────────────────────────────────────────────
  Widget _buildEnterScoreButton(BuildContext context, SportTheme theme) {
    // Don't show Enter Score for completed matches
    if (_isCompleted) return const SizedBox.shrink();

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: theme.gradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ScoreEntryScreen(
                  matchId: match.id,
                  sportName: match.sportName,
                  tournamentId: match.tournamentId,
                  teamAId: match.teamAId,
                  teamAName: match.teamAName,
                  teamBId: match.teamBId,
                  teamBName: match.teamBName,
                  matchNumber: match.matchNumber,
                  tournamentName: match.tournamentName,
                  round: match.round,
                  matchStatus: match.status.toLowerCase(),
                ),
              ),
            ).then((_) {
              // Refresh match detail when returning from score entry
              ref.invalidate(matchDetailProvider(match.id));
              ref.invalidate(matchConfigProvider(match.id));
              ref.invalidate(matchInningsReadProvider(match.id));
              ref.invalidate(matchSetResultsProvider(match.id));
            });
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.edit_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                'Enter Score',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── View Scorecard button ─────────────────────────────────────────────────
  Widget _buildViewScorecardButton(BuildContext context, SportTheme theme) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScorecardScreen(
                matchId: match.id,
                matchName: match.matchNumber != null
                    ? 'Match #${match.matchNumber}'
                    : 'Scorecard',
                teamAId: match.teamAId,
                teamAName: match.teamAName,
                teamBId: match.teamBId,
                teamBName: match.teamBName,
              ),
            ),
          );
        },
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: theme.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.scoreboard_outlined, color: theme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              'View Scorecard',
              style: GoogleFonts.inter(
                color: theme.primary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── View Standings button ─────────────────────────────────────────────────
  Widget _buildViewStandingsButton(BuildContext context, SportTheme theme) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: () {
          // Pop back and let the user navigate to standings from tournament
          Navigator.pop(context);
        },
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: theme.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.leaderboard_outlined, color: theme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              'View Standings',
              style: GoogleFonts.inter(
                color: theme.primary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Delete Match button ──────────────────────────────────────────────────
  Widget _buildDeleteMatchButton(
      BuildContext context, WidgetRef ref, SportTheme theme) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: () => _confirmDeleteMatch(context, ref),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.liveRed, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.delete_outline, color: AppColors.liveRed, size: 20),
            const SizedBox(width: 8),
            Text(
              'Delete Match',
              style: GoogleFonts.inter(
                color: AppColors.liveRed,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteMatch(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Delete Match',
          style: GoogleFonts.inter(
            color: AppColors.liveRed,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'This will permanently delete this match and all its scoring data. This cannot be undone.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(
                color: AppColors.liveRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final api = VercelApiService();
        await api.post('/api/scoring', {
          'action': 'delete-match',
          'matchId': match.id,
        });

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Match deleted',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              backgroundColor: const Color(0xFF065F46),
            ),
          );
          Navigator.pop(context, 'deleted');
        }
      } catch (e) {
        debugPrint('[MATCH] Delete failed: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to delete match',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.liveRed,
            ),
          );
        }
      }
    }
  }
}

// ─── Pulsing widget wrapper ─────────────────────────────────────────────────

class _PulsingWidget extends StatefulWidget {
  final Widget child;

  const _PulsingWidget({required this.child});

  @override
  State<_PulsingWidget> createState() => _PulsingWidgetState();
}

class _PulsingWidgetState extends State<_PulsingWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.5, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: widget.child,
    );
  }
}

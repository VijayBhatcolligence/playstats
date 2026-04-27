import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';

/// Full-screen-like dialog shown when match completes.
///
/// Displays winner, result text, summary, and optional Man of the Match picker.
class MatchResultDialog extends StatefulWidget {
  final LiveScoringState state;
  final VoidCallback onViewScorecard;
  final VoidCallback onDone;

  const MatchResultDialog({
    super.key,
    required this.state,
    required this.onViewScorecard,
    required this.onDone,
  });

  /// Show the match result dialog as a non-dismissible bottom sheet.
  static Future<void> show(
    BuildContext context, {
    required LiveScoringState state,
    required VoidCallback onViewScorecard,
    required VoidCallback onDone,
  }) {
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MatchResultDialog(
        state: state,
        onViewScorecard: onViewScorecard,
        onDone: onDone,
      ),
    );
  }

  @override
  State<MatchResultDialog> createState() => _MatchResultDialogState();
}

class _MatchResultDialogState extends State<MatchResultDialog> {
  String? _selectedMomPlayerId;
  bool _savingMom = false;

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;
    final state = widget.state;
    final innings1 = state.innings1;
    final innings2 = state.innings2;

    // Determine winner and result text
    final resultInfo = _computeResult(state);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.15),
            blurRadius: 30,
            spreadRadius: 4,
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Trophy icon
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.2),
                    accent.withValues(alpha: 0.05),
                  ],
                ),
              ),
              child: Center(
                child: Text(
                  '\u{1F3C6}',
                  style: const TextStyle(fontSize: 28),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Winner name
            Text(
              resultInfo.winnerName,
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),

            // Result text
            Text(
              resultInfo.resultText,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Match summary
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgMain,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.bgBorder),
              ),
              child: Column(
                children: [
                  Text(
                    'MATCH SUMMARY',
                    style: GoogleFonts.inter(
                      color: AppColors.textHint,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (innings1 != null) ...[
                    _teamScoreRow(
                      teamName: innings1.battingTeamId == state.teamAId
                          ? state.teamAName
                          : state.teamBName,
                      score: innings1.totalRuns,
                      wickets: innings1.totalWickets,
                      overs: innings1.totalOvers,
                      accent: accent,
                      isWinner: resultInfo.winnerTeamId ==
                          innings1.battingTeamId,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (innings2 != null) ...[
                    _teamScoreRow(
                      teamName: innings2.battingTeamId == state.teamAId
                          ? state.teamAName
                          : state.teamBName,
                      score: innings2.totalRuns,
                      wickets: innings2.totalWickets,
                      overs: innings2.totalOvers,
                      accent: accent,
                      isWinner: resultInfo.winnerTeamId ==
                          innings2.battingTeamId,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Man of the Match
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgMain,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.bgBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '\u{2B50}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'MAN OF THE MATCH',
                        style: GoogleFonts.inter(
                          color: AppColors.textHint,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const Spacer(),
                      if (_selectedMomPlayerId != null && !_savingMom)
                        GestureDetector(
                          onTap: _saveMom,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Save',
                              style: GoogleFonts.inter(
                                color: AppColors.bgMain,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (_savingMom)
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _momPlayerList(accent),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onViewScorecard();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: BorderSide(color: AppColors.bgBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      'View Scorecard',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onDone();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: AppColors.bgMain,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                    ),
                    child: Text(
                      'Done',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamScoreRow({
    required String teamName,
    required int score,
    required int wickets,
    required double overs,
    required Color accent,
    required bool isWinner,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            teamName,
            style: GoogleFonts.inter(
              color: isWinner ? accent : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          '$score/$wickets',
          style: GoogleFonts.inter(
            color: isWinner ? AppColors.textPrimary : AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '($overs ov)',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _momPlayerList(Color accent) {
    final allPlayers = [
      ...widget.state.teamAPlayers,
      ...widget.state.teamBPlayers,
    ];

    if (allPlayers.isEmpty) {
      return Text(
        'No players available',
        style: GoogleFonts.inter(
          color: AppColors.textDim,
          fontSize: 12,
        ),
      );
    }

    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: allPlayers.length,
        itemBuilder: (context, index) {
          final player = allPlayers[index];
          final isSelected = _selectedMomPlayerId == player.playerId;

          return GestureDetector(
            onTap: () {
              setState(() => _selectedMomPlayerId = player.playerId);
            },
            child: Container(
              width: 80,
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.15)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: isSelected
                        ? accent.withValues(alpha: 0.3)
                        : AppColors.bgBorder,
                    child: Text(
                      _initials(player.playerName ?? 'P'),
                      style: GoogleFonts.inter(
                        color: isSelected ? accent : AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    player.playerName ?? 'Player',
                    style: GoogleFonts.inter(
                      color: isSelected
                          ? accent
                          : AppColors.textSecondary,
                      fontSize: 10,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'P';
  }

  Future<void> _saveMom() async {
    if (_selectedMomPlayerId == null) return;

    setState(() => _savingMom = true);

    try {
      await GraphQLService.query(
        _updateMomMutation,
        variables: {
          'matchId': widget.state.matchId,
          'manOfMatchPlayerId': _selectedMomPlayerId,
        },
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Man of the Match saved!',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: SportTheme.cricket.primary,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: AppColors.liveRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingMom = false);
      }
    }
  }

  _MatchResult _computeResult(LiveScoringState state) {
    final innings1 = state.innings1;
    final innings2 = state.innings2;

    if (innings1 == null || innings2 == null) {
      return _MatchResult(
        winnerName: 'Match Incomplete',
        winnerTeamId: '',
        resultText: 'No result',
      );
    }

    final team1BattingName = innings1.battingTeamId == state.teamAId
        ? state.teamAName
        : state.teamBName;
    final team2BattingName = innings2.battingTeamId == state.teamAId
        ? state.teamAName
        : state.teamBName;

    if (innings2.totalRuns >= innings1.totalRuns + 1) {
      // Team batting second won (by wickets)
      final wicketsRemaining =
          (state.battingTeamPlayers.length - 1) - innings2.totalWickets;
      final wicketsText = wicketsRemaining == 1 ? 'wicket' : 'wickets';
      return _MatchResult(
        winnerName: team2BattingName,
        winnerTeamId: innings2.battingTeamId,
        resultText:
            '$team2BattingName won by $wicketsRemaining $wicketsText',
      );
    } else if (innings1.totalRuns > innings2.totalRuns) {
      // Team batting first won (by runs)
      final runDiff = innings1.totalRuns - innings2.totalRuns;
      final runsText = runDiff == 1 ? 'run' : 'runs';
      return _MatchResult(
        winnerName: team1BattingName,
        winnerTeamId: innings1.battingTeamId,
        resultText:
            '$team1BattingName won by $runDiff $runsText',
      );
    } else {
      // Tie
      return _MatchResult(
        winnerName: 'Match Tied',
        winnerTeamId: '',
        resultText:
            'Both teams scored ${innings1.totalRuns} runs',
      );
    }
  }
}

class _MatchResult {
  final String winnerName;
  final String winnerTeamId;
  final String resultText;

  const _MatchResult({
    required this.winnerName,
    required this.winnerTeamId,
    required this.resultText,
  });
}

const _updateMomMutation = r'''
mutation UpdateManOfMatch($matchId: uuid!, $manOfMatchPlayerId: uuid!) {
  update_match_config(
    where: { match_id: { _eq: $matchId } }
    _set: { man_of_match_player_id: $manOfMatchPlayerId }
  ) {
    affected_rows
  }
}
''';

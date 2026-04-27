import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/shared/widgets/queue_status_badge.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/match_player.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';
import 'package:playstats/features/scoring/widgets/run_buttons.dart';
import 'package:playstats/features/scoring/widgets/extras_panel.dart';
import 'package:playstats/features/scoring/widgets/wicket_panel.dart';
import 'package:playstats/features/scoring/widgets/bowler_selector.dart';
import 'package:playstats/features/scoring/widgets/batsman_selector.dart';
import 'package:playstats/features/scoring/widgets/over_summary.dart';
import 'package:playstats/features/scoring/widgets/mini_scorecard.dart';

/// The main ball-by-ball scoring screen for cricket matches.
///
/// This is the CORE scoring interface. The pre-match setup (Agent 5)
/// navigates here after "Start Match".
class BallByBallScreen extends ConsumerStatefulWidget {
  final String matchId;
  final MatchConfig matchConfig;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;
  final List<MatchPlayer> teamAPlayers;
  final List<MatchPlayer> teamBPlayers;

  const BallByBallScreen({
    super.key,
    required this.matchId,
    required this.matchConfig,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    required this.teamAPlayers,
    required this.teamBPlayers,
  });

  @override
  ConsumerState<BallByBallScreen> createState() => _BallByBallScreenState();
}

class _BallByBallScreenState extends ConsumerState<BallByBallScreen> {
  ExtrasState _extras = const ExtrasState();
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    // Defer initialization to after the first frame so providers are ready
    WidgetsBinding.instance.addPostFrameCallback((_) => _initScoring());
  }

  Future<void> _initScoring() async {
    // Set up the initial state in the params provider
    final initialState = LiveScoringState(
      matchId: widget.matchId,
      config: widget.matchConfig,
      teamAId: widget.teamAId,
      teamAName: widget.teamAName,
      teamBId: widget.teamBId,
      teamBName: widget.teamBName,
      teamAPlayers: widget.teamAPlayers,
      teamBPlayers: widget.teamBPlayers,
      isLoading: true,
    );

    ref.read(liveScoringParamsProvider.notifier).state = initialState;

    // Allow the provider to build, then try to restore from server
    await Future.delayed(const Duration(milliseconds: 50));

    if (mounted) {
      try {
        await ref.read(liveScoringProvider.notifier).restoreFromServer();
      } catch (_) {
        // restoreFromServer handles its own errors internally
      }

      if (mounted) {
        setState(() => _initialized = true);
        // Show opening batsmen selector if needed
        _checkInitialSelections();
      }
    }
  }

  void _checkInitialSelections() {
    final state = ref.read(liveScoringProvider);

    debugPrint('[SCORING] checkInitialSelections: '
        'striker=${state.onStrikeBatsmanId}, nonStriker=${state.nonStrikerBatsmanId}, '
        'bowler=${state.currentBowlerId}, needsBowler=${state.needsBowlerSelection}, '
        'isInningsComplete=${state.isInningsComplete}, isMatchComplete=${state.isMatchComplete}');

    if (state.isInningsComplete || state.isMatchComplete) return;

    // Need opening batsmen
    if (state.onStrikeBatsmanId == null &&
        state.nonStrikerBatsmanId == null) {
      _showOpeningBatsmenSelector();
    } else if (state.currentBowlerId == null || state.needsBowlerSelection) {
      // Batsmen set but need bowler (e.g., resuming after over end)
      _showBowlerSelector();
    } else if (state.needsBatsmanSelection) {
      // Need new batsman after a wicket
      _showNewBatsmanSelector();
    }
  }

  Future<void> _showOpeningBatsmenSelector() async {
    final state = ref.read(liveScoringProvider);

    // Select striker
    final strikerId = await BatsmanSelector.show(
      context,
      battingTeamPlayers: state.battingTeamPlayers,
      battedPlayerIds: state.battedPlayerIds,
      title: 'SELECT STRIKER',
      subtitle: 'Choose who will face the first ball',
    );
    if (strikerId == null || !mounted) return;

    // Select non-striker
    final updatedBatted = Set<String>.from(state.battedPlayerIds)
      ..add(strikerId);
    final nonStrikerId = await BatsmanSelector.show(
      context,
      battingTeamPlayers: state.battingTeamPlayers,
      battedPlayerIds: updatedBatted,
      title: 'SELECT NON-STRIKER',
      subtitle: 'Choose the non-striker',
    );
    if (nonStrikerId == null || !mounted) return;

    ref
        .read(liveScoringProvider.notifier)
        .selectOpeningBatsmen(strikerId, nonStrikerId);

    // Now show bowler selector
    if (mounted) _showBowlerSelector();
  }

  Future<void> _showBowlerSelector() async {
    final state = ref.read(liveScoringProvider);

    final bowlerId = await BowlerSelector.show(
      context,
      bowlingTeamPlayers: state.bowlingTeamPlayers,
      bowlerStats: state.bowlerStats,
      previousOverBowlerId: state.previousOverBowlerId,
    );
    if (bowlerId == null || !mounted) return;

    ref.read(liveScoringProvider.notifier).selectBowler(bowlerId);
  }

  Future<void> _showNewBatsmanSelector() async {
    final state = ref.read(liveScoringProvider);

    final batsmanId = await BatsmanSelector.show(
      context,
      battingTeamPlayers: state.battingTeamPlayers,
      battedPlayerIds: state.battedPlayerIds,
      title: 'NEW BATSMAN',
      subtitle: 'Select the incoming batsman',
    );
    if (batsmanId == null || !mounted) return;

    ref.read(liveScoringProvider.notifier).selectBatsman(batsmanId);
  }

  Future<void> _onRunTapped(int runs, bool isFour, bool isSix) async {
    final state = ref.read(liveScoringProvider);
    if (!state.canRecordBall) {
      debugPrint('[SCORING] Run tap ignored: canRecordBall=false');
      return;
    }

    final notifier = ref.read(liveScoringProvider.notifier);

    if (_extras.isWide) {
      await notifier.recordBall(
        isWide: true,
        extraRuns: runs,
      );
    } else if (_extras.isNoBall) {
      await notifier.recordBall(
        runsScored: runs,
        isFour: isFour,
        isSix: isSix,
        isNoBall: true,
      );
    } else if (_extras.isBye) {
      await notifier.recordBall(
        isBye: true,
        extraRuns: runs,
      );
    } else if (_extras.isLegBye) {
      await notifier.recordBall(
        isLegBye: true,
        extraRuns: runs,
      );
    } else {
      await notifier.recordBall(
        runsScored: runs,
        isFour: isFour,
        isSix: isSix,
      );
    }

    // Reset extras after recording
    setState(() => _extras = const ExtrasState());

    // Check state after ball
    _postBallChecks();
  }

  Future<void> _onWicketTapped() async {
    final state = ref.read(liveScoringProvider);
    if (state.onStrikeBatsmanId == null ||
        state.nonStrikerBatsmanId == null) {
      return;
    }

    final wicket = await WicketPanel.show(
      context,
      onStrikeBatsmanId: state.onStrikeBatsmanId!,
      nonStrikerId: state.nonStrikerBatsmanId!,
      fieldingTeamPlayers: state.bowlingTeamPlayers,
      batsmanStats: state.batsmanStats,
    );
    if (wicket == null || !mounted) return;

    final notifier = ref.read(liveScoringProvider.notifier);

    if (_extras.isWide) {
      // Wicket off a wide (e.g., stumped)
      await notifier.recordBall(
        isWide: true,
        wicket: wicket,
      );
    } else if (_extras.isNoBall) {
      // Wicket off a no-ball (only run out possible)
      await notifier.recordBall(
        isNoBall: true,
        wicket: wicket,
      );
    } else {
      await notifier.recordBall(wicket: wicket);
    }

    setState(() => _extras = const ExtrasState());
    _postBallChecks();
  }

  void _postBallChecks() {
    if (!mounted) return;
    final state = ref.read(liveScoringProvider);

    if (state.isMatchComplete) {
      _showMatchCompleteDialog();
    } else if (state.isInningsComplete) {
      _showInningsCompleteDialog();
    } else if (state.needsBatsmanSelection) {
      _showNewBatsmanSelector();
    } else if (state.needsBowlerSelection) {
      _showBowlerSelector();
    }
  }

  void _showInningsCompleteDialog() {
    final state = ref.read(liveScoringProvider);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Innings Complete',
          style: GoogleFonts.inter(
            color: SportTheme.cricket.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Score: ${state.totalRuns}/${state.totalWickets} (${state.oversDisplay})',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            if (state.currentInningsNumber == 1)
              Text(
                'Target: ${state.totalRuns + 1} runs',
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        actions: [
          if (state.currentInningsNumber == 1)
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ref
                    .read(liveScoringProvider.notifier)
                    .startSecondInnings();
                if (mounted) _showOpeningBatsmenSelector();
              },
              child: Text(
                'Start 2nd Innings',
                style: GoogleFonts.inter(
                  color: SportTheme.cricket.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showMatchCompleteDialog();
              },
              child: Text(
                'End Match',
                style: GoogleFonts.inter(
                  color: SportTheme.cricket.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showMatchCompleteDialog() {
    final state = ref.read(liveScoringProvider);

    // Determine result
    String result;
    if (state.innings2 != null && state.innings1 != null) {
      final inn1Runs = state.innings1!.totalRuns;
      final inn2Runs = state.currentInningsNumber == 2
          ? state.totalRuns
          : (state.innings2?.totalRuns ?? 0);

      if (inn2Runs > inn1Runs) {
        final battingTeamName = state.battingTeamId == state.teamAId
            ? state.teamAName
            : state.teamBName;
        final wicketsLeft = state.battingTeamPlayers.length -
            1 -
            state.totalWickets;
        result = '$battingTeamName won by $wicketsLeft wickets';
      } else if (inn1Runs > inn2Runs) {
        final firstBattingTeamName =
            state.innings1!.battingTeamId == state.teamAId
                ? state.teamAName
                : state.teamBName;
        result =
            '$firstBattingTeamName won by ${inn1Runs - inn2Runs} runs';
      } else {
        result = 'Match tied';
      }
    } else {
      result = 'Match completed';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Match Complete',
          style: GoogleFonts.inter(
            color: AppColors.resultGreen,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          result,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ref
                  .read(liveScoringProvider.notifier)
                  .completeMatch(result);
              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
              if (mounted) {
                Navigator.pop(context);
              }
            },
            child: Text(
              'Done',
              style: GoogleFonts.inter(
                color: SportTheme.cricket.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _undoLastBall() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Undo Last Ball',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to undo the last ball?',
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
              'Undo',
              style: GoogleFonts.inter(
                color: const Color(0xFFef4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(liveScoringProvider.notifier).undoLastBall();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading until initialized
    if (!_initialized) {
      return Scaffold(
        backgroundColor: AppColors.bgMain,
        appBar: AppBar(
          backgroundColor: AppColors.bgMain,
          elevation: 0,
          title: Text(
            '${widget.teamAName} vs ${widget.teamBName}',
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFFF59E0B),
          ),
        ),
      );
    }

    final state = ref.watch(liveScoringProvider);
    final accent = SportTheme.cricket.primary;

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      appBar: AppBar(
        backgroundColor: AppColors.bgMain,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => _showExitConfirmation(),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${widget.teamAName} vs ${widget.teamBName}',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          // LIVE badge
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.liveRed.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: AppColors.liveRed.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.liveRed,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'LIVE',
                  style: GoogleFonts.inter(
                    color: AppColors.liveRed,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Score Banner ─────────────────────────────────────────────
          _buildScoreBanner(state, accent),

          // ── Mini Scorecard (Batsmen + Bowler) ────────────────────────
          MiniScorecard(
            onStrikeBatsmanId: state.onStrikeBatsmanId,
            nonStrikerId: state.nonStrikerBatsmanId,
            currentBowlerId: state.currentBowlerId,
            batsmanStats: state.batsmanStats,
            bowlerStats: state.bowlerStats,
          ),

          // ── Over Summary ─────────────────────────────────────────────
          OverSummary(
            balls: state.currentOverBalls,
            overNumber: state.currentOverNumber,
          ),

          const Spacer(),

          // ── Selection prompt ──────────────────────────────────────────
          if (!state.canRecordBall &&
              !state.isInningsComplete &&
              !state.isMatchComplete)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1e293b),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: accent, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.onStrikeBatsmanId == null
                            ? 'Select opening batsmen to start scoring'
                            : state.currentBowlerId == null ||
                                    state.needsBowlerSelection
                                ? 'Select a bowler to continue'
                                : state.needsBatsmanSelection
                                    ? 'Select the incoming batsman'
                                    : 'Loading...',
                        style: GoogleFonts.inter(
                          color: accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (state.onStrikeBatsmanId == null ||
                        state.currentBowlerId == null ||
                        state.needsBowlerSelection ||
                        state.needsBatsmanSelection)
                      GestureDetector(
                        onTap: () {
                          if (state.onStrikeBatsmanId == null) {
                            _showOpeningBatsmenSelector();
                          } else if (state.currentBowlerId == null ||
                              state.needsBowlerSelection) {
                            _showBowlerSelector();
                          } else if (state.needsBatsmanSelection) {
                            _showNewBatsmanSelector();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Select',
                            style: GoogleFonts.inter(
                              color: accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // ── Scoring Controls ─────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                // Run buttons
                RunButtons(
                  enabled: state.canRecordBall,
                  onRun: _onRunTapped,
                ),
                const SizedBox(height: 14),

                // Extras panel
                ExtrasPanel(
                  state: _extras,
                  enabled: state.canRecordBall,
                  onChanged: (newExtras) =>
                      setState(() => _extras = newExtras),
                ),
                const SizedBox(height: 14),

                // Wicket button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: state.canRecordBall ? _onWicketTapped : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7f1d1d),
                      disabledBackgroundColor:
                          const Color(0xFF7f1d1d).withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'WICKET',
                      style: GoogleFonts.inter(
                        color: state.canRecordBall
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.4),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Undo button + Queue badge
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            state.allBallEvents.isNotEmpty ? _undoLastBall : null,
                        icon: Icon(
                          Icons.undo,
                          size: 16,
                          color: state.allBallEvents.isNotEmpty
                              ? AppColors.textMuted
                              : AppColors.textDim,
                        ),
                        label: Text(
                          'Undo Last Ball',
                          style: GoogleFonts.inter(
                            color: state.allBallEvents.isNotEmpty
                                ? AppColors.textMuted
                                : AppColors.textDim,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: state.allBallEvents.isNotEmpty
                                ? AppColors.bgBorder
                                : AppColors.bgBorder.withValues(alpha: 0.4),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const QueueStatusBadge(),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Safe area bottom padding
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }

  Widget _buildScoreBanner(LiveScoringState state, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        border: Border(
          bottom: BorderSide(color: AppColors.bgBorder, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Innings indicator
          if (state.currentInningsNumber == 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '2nd Innings',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),

          // Main score row
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              // Score
              Text(
                '${state.totalRuns}/${state.totalWickets}',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 10),
              // Overs
              Text(
                '(${state.oversDisplay})',
                style: GoogleFonts.inter(
                  color: AppColors.textMuted,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              // Run rate
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'RR: ${state.runRate.toStringAsFixed(2)}',
                    style: GoogleFonts.robotoMono(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (state.requiredRunRate != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'RRR: ${state.requiredRunRate!.isFinite ? state.requiredRunRate!.toStringAsFixed(2) : "-"}',
                      style: GoogleFonts.robotoMono(
                        color: state.requiredRunRate! > state.runRate
                            ? const Color(0xFFef4444)
                            : const Color(0xFF34d399),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          // Target (2nd innings only)
          if (state.target != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  'Target: ${state.target}',
                  style: GoogleFonts.inter(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Need ${state.target! - state.totalRuns} runs',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],

          // First innings score (shown in 2nd innings)
          if (state.currentInningsNumber == 2 &&
              state.innings1 != null) ...[
            const SizedBox(height: 2),
            Text(
              '1st Inn: ${state.innings1!.totalRuns}/${state.innings1!.totalWickets}',
              style: GoogleFonts.inter(
                color: AppColors.textDim,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showExitConfirmation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Leave Scoring?',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Your progress is saved. You can resume scoring later.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Leave',
              style: GoogleFonts.inter(
                color: SportTheme.cricket.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.pop(context);
    }
  }
}

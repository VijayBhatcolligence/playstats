import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/shared/widgets/queue_status_badge.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/providers/badminton_providers.dart';
import 'package:playstats/features/scoring/widgets/badminton_scoreboard.dart';

/// The main point-by-point scoring screen for badminton.
///
/// Layout:
/// - AppBar with match title and current game
/// - Scoreboard (games won, score, service indicator)
/// - Two large point buttons (one per team)
/// - Undo button and queue badge
class BadmintonScoringScreen extends ConsumerStatefulWidget {
  final String matchId;
  final MatchConfig matchConfig;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;
  final String initialServerId;

  const BadmintonScoringScreen({
    super.key,
    required this.matchId,
    required this.matchConfig,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    required this.initialServerId,
  });

  @override
  ConsumerState<BadmintonScoringScreen> createState() =>
      _BadmintonScoringScreenState();
}

class _BadmintonScoringScreenState
    extends ConsumerState<BadmintonScoringScreen> {
  bool _initialized = false;
  static const _theme = SportTheme.badminton;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initScoring());
  }

  Future<void> _initScoring() async {
    final initialState = BadmintonScoringState(
      matchId: widget.matchId,
      config: widget.matchConfig,
      teamAId: widget.teamAId,
      teamAName: widget.teamAName,
      teamBId: widget.teamBId,
      teamBName: widget.teamBName,
      servingTeamId: widget.initialServerId,
      isLoading: true,
    );

    ref.read(badmintonScoringParamsProvider.notifier).state = initialState;

    // Allow the provider to build, then try to restore from server
    await Future.delayed(const Duration(milliseconds: 50));

    if (mounted) {
      try {
        await ref.read(badmintonScoringProvider.notifier).restoreFromServer();
      } catch (_) {
        // Restore failed — start fresh (already set up)
      }

      // Ensure initial server is set if not restored
      final current = ref.read(badmintonScoringProvider);
      if (current.servingTeamId == null || current.servingTeamId!.isEmpty) {
        ref
            .read(badmintonScoringProvider.notifier)
            .setInitialServer(widget.initialServerId);
      }

      setState(() => _initialized = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(badmintonScoringProvider);
    final accent = _theme.primary;

    if (!_initialized || state.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.bgMain,
        body: Center(
          child: CircularProgressIndicator(color: accent),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // ── AppBar ──
            _buildAppBar(state, accent),

            // ── Scoreboard ──
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  children: [
                    BadmintonScoreboard(
                      teamAName: state.teamAName,
                      teamBName: state.teamBName,
                      teamAScore: state.teamAScore,
                      teamBScore: state.teamBScore,
                      currentGame: state.currentGame,
                      teamAGamesWon: state.teamAGamesWon,
                      teamBGamesWon: state.teamBGamesWon,
                      gamesToWin: state.config.gamesToWin,
                      completedGames: state.completedGames,
                      servingName: state.servingName,
                      isAtInterval: state.isAtInterval,
                      accentColor: accent,
                    ),

                    const SizedBox(height: 24),

                    // ── Point Buttons ──
                    _buildPointButtons(state, accent),

                    const SizedBox(height: 16),

                    // ── Undo Button ──
                    _buildUndoButton(state, accent),

                    const SizedBox(height: 12),

                    // ── Queue Badge ──
                    const QueueStatusBadge(),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── AppBar ──────────────────────────────────────────────────────────────

  Widget _buildAppBar(BadmintonScoringState state, Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: () => _confirmExit(accent),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              '${state.teamAName} vs ${state.teamBName}',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Game badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: accent.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Text(
              'G${state.currentGame}',
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Point Buttons ──────────────────────────────────────────────────────

  Widget _buildPointButtons(BadmintonScoringState state, Color accent) {
    final isDisabled = state.isMatchComplete;

    // If game is complete but match is not, show "Next Game" button instead
    if (state.isGameComplete && !state.isMatchComplete) {
      return _buildNextGamePrompt(state, accent);
    }

    // If match complete, show result
    if (state.isMatchComplete) {
      return _buildMatchCompleteCard(state, accent);
    }

    return Row(
      children: [
        // Team A point button
        Expanded(
          child: _pointButton(
            teamName: state.teamAName,
            teamId: state.teamAId,
            isServing: state.servingTeamId == state.teamAId,
            accent: accent,
            onTap: isDisabled
                ? null
                : () => _onScorePoint(state.teamAId),
          ),
        ),
        const SizedBox(width: 12),
        // Team B point button
        Expanded(
          child: _pointButton(
            teamName: state.teamBName,
            teamId: state.teamBId,
            isServing: state.servingTeamId == state.teamBId,
            accent: accent,
            onTap: isDisabled
                ? null
                : () => _onScorePoint(state.teamBId),
          ),
        ),
      ],
    );
  }

  Widget _pointButton({
    required String teamName,
    required String teamId,
    required bool isServing,
    required Color accent,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          gradient: onTap != null
              ? LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.15),
                    accent.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                )
              : null,
          color: onTap == null ? AppColors.bgCard : null,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: onTap != null
                ? accent.withValues(alpha: 0.35)
                : AppColors.bgBorder,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isServing)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '\u{1F3F8}', // shuttlecock
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            Text(
              teamName,
              style: GoogleFonts.inter(
                color: onTap != null
                    ? AppColors.textPrimary
                    : AppColors.textDim,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
            const SizedBox(height: 4),
            Text(
              'POINT',
              style: GoogleFonts.inter(
                color: onTap != null ? accent : AppColors.textDim,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Next Game Prompt ───────────────────────────────────────────────────

  Widget _buildNextGamePrompt(BadmintonScoringState state, Color accent) {
    final lastGame = state.completedGames.isNotEmpty
        ? state.completedGames.last
        : null;

    final winnerName = lastGame != null
        ? (lastGame.winnerTeamId == state.teamAId
            ? state.teamAName
            : state.teamBName)
        : '';

    return Column(
      children: [
        // Game won banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accent.withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Text(
                '\u{1F3C6}', // trophy
                style: const TextStyle(fontSize: 32),
              ),
              const SizedBox(height: 8),
              Text(
                'Game Won!',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$winnerName wins game ${state.currentGame}'
                '${lastGame != null ? " (${lastGame.teamAFinalScore}-${lastGame.teamBFinalScore})" : ""}',
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Next game button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: () {
              ref.read(badmintonScoringProvider.notifier).startNextGame();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
            child: Text(
              'Start Game ${state.currentGame + 1}',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Match Complete Card ────────────────────────────────────────────────

  Widget _buildMatchCompleteCard(BadmintonScoringState state, Color accent) {
    final winnerName = state.matchWinner == state.teamAId
        ? state.teamAName
        : state.teamBName;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            '\u{1F3C6}', // trophy
            style: const TextStyle(fontSize: 40),
          ),
          const SizedBox(height: 12),
          Text(
            'Match Complete!',
            style: GoogleFonts.inter(
              color: accent,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$winnerName wins the match',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${state.teamAGamesWon} - ${state.teamBGamesWon} games',
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),

          // Game scores summary
          if (state.completedGames.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...state.completedGames.asMap().entries.map((entry) {
              final idx = entry.key;
              final game = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  'Game ${idx + 1}: ${game.teamAFinalScore}-${game.teamBFinalScore}',
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              );
            }),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: Text(
                'Done',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Undo Button ────────────────────────────────────────────────────────

  Widget _buildUndoButton(BadmintonScoringState state, Color accent) {
    final canUndo =
        state.pointHistory.isNotEmpty && !state.isMatchComplete;

    return SizedBox(
      width: double.infinity,
      height: 44,
      child: OutlinedButton.icon(
        onPressed: canUndo
            ? () => ref
                .read(badmintonScoringProvider.notifier)
                .undoLastPoint()
            : null,
        icon: Icon(
          Icons.undo_rounded,
          size: 18,
          color: canUndo ? AppColors.textSecondary : AppColors.textDim,
        ),
        label: Text(
          'Undo Last Point',
          style: GoogleFonts.inter(
            color: canUndo ? AppColors.textSecondary : AppColors.textDim,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: BorderSide(
            color: canUndo ? AppColors.bgBorder : AppColors.bgBorder,
            width: 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────

  void _onScorePoint(String teamId) {
    HapticFeedback.mediumImpact();
    ref.read(badmintonScoringProvider.notifier).scorePoint(teamId);
  }

  void _confirmExit(Color accent) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Leave Match?',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Your scoring progress is saved locally. You can resume this match later.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(
              'Leave',
              style: GoogleFonts.inter(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

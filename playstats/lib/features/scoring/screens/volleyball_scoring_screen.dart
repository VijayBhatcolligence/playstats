import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/set_result.dart';
import 'package:playstats/features/scoring/providers/volleyball_providers.dart';
import 'package:playstats/features/scoring/widgets/volleyball_scoreboard.dart';
import 'package:playstats/shared/widgets/queue_status_badge.dart';

/// Main volleyball scoring screen.
///
/// Two large tap areas for scoring points. Auto-detects set wins and match
/// wins with optimistic local state updates. Uses [VolleyballScoringNotifier]
/// for state management and queues events offline-first.
class VolleyballScoringScreen extends ConsumerStatefulWidget {
  final String matchId;
  final MatchConfig matchConfig;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;

  const VolleyballScoringScreen({
    super.key,
    required this.matchId,
    required this.matchConfig,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
  });

  @override
  ConsumerState<VolleyballScoringScreen> createState() =>
      _VolleyballScoringScreenState();
}

class _VolleyballScoringScreenState
    extends ConsumerState<VolleyballScoringScreen>
    with WidgetsBindingObserver {
  static final _accent = SportTheme.volleyball.primary;

  late final VolleyballScoringNotifier _notifier;
  bool _initialized = false;

  // Notifier reference set during build

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Restore from server when app resumes
    if (state == AppLifecycleState.resumed && _initialized) {
      _notifier.restoreFromServer();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Override the provider with our initial state via ProviderScope
    return ProviderScope(
      overrides: [
        volleyballScoringNotifierProvider.overrideWith((ref) {
          final initial = VolleyballScoringState(
            matchId: widget.matchId,
            config: widget.matchConfig,
            teamAId: widget.teamAId,
            teamAName: widget.teamAName,
            teamBId: widget.teamBId,
            teamBName: widget.teamBName,
          );
          final notifier = VolleyballScoringNotifier(ref, initial);
          _notifier = notifier;
          _initialized = true;
          return notifier;
        }),
      ],
      child: _VolleyballScoringBody(
        teamAId: widget.teamAId,
        teamBId: widget.teamBId,
        teamAName: widget.teamAName,
        teamBName: widget.teamBName,
        accent: _accent,
        onSetWon: _handleSetWon,
        onMatchWon: _handleMatchWon,
      ),
    );
  }

  void _handleSetWon(String winnerName, int scoreA, int scoreB) {
    // Handled by the body widget
  }

  void _handleMatchWon(String winnerName) {
    // Handled by the body widget
  }
}

/// Inner body widget that watches the provider.
class _VolleyballScoringBody extends ConsumerStatefulWidget {
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;
  final Color accent;
  final void Function(String winnerName, int scoreA, int scoreB) onSetWon;
  final void Function(String winnerName) onMatchWon;

  const _VolleyballScoringBody({
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
    required this.accent,
    required this.onSetWon,
    required this.onMatchWon,
  });

  @override
  ConsumerState<_VolleyballScoringBody> createState() =>
      _VolleyballScoringBodyState();
}

class _VolleyballScoringBodyState
    extends ConsumerState<_VolleyballScoringBody> {
  bool _showSetWonOverlay = false;
  String _setWonText = '';
  bool _matchResultShown = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(volleyballScoringNotifierProvider);
    final notifier =
        ref.read(volleyballScoringNotifierProvider.notifier);

    // React to set won
    ref.listen<VolleyballScoringState>(
      volleyballScoringNotifierProvider,
      (prev, next) {
        if (next.isSetComplete &&
            !(prev?.isSetComplete ?? false) &&
            next.setWinner != null) {
          if (next.isMatchComplete) {
            // Show match result dialog
            _showMatchResult(next);
          } else {
            // Show set won overlay
            final winnerName = next.teamNameById(next.setWinner!);
            setState(() {
              _showSetWonOverlay = true;
              _setWonText =
                  'Set Won! $winnerName ${next.teamAScore}-${next.teamBScore}';
            });
            Future.delayed(const Duration(seconds: 2), () {
              if (mounted) {
                setState(() => _showSetWonOverlay = false);
                // Auto-advance to next set
                notifier.startNextSet();
              }
            });
          }
        }
      },
    );

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      appBar: AppBar(
        backgroundColor: AppColors.bgMain,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => _confirmExit(context),
        ),
        title: Text(
          '${widget.teamAName} vs ${widget.teamBName}',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: widget.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: widget.accent.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              'Set ${state.currentSet}',
              style: GoogleFonts.inter(
                color: widget.accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Main content
          Column(
            children: [
              const SizedBox(height: 8),

              // Scoreboard
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: VolleyballScoreboard(
                  teamAScore: state.teamAScore,
                  teamBScore: state.teamBScore,
                  teamASetsWon: state.teamASetsWon,
                  teamBSetsWon: state.teamBSetsWon,
                  currentSet: state.currentSet,
                  totalSets: state.totalSets,
                  completedSets: state.completedSets,
                  teamAId: widget.teamAId,
                  teamAName: widget.teamAName,
                  teamBName: widget.teamBName,
                  accent: widget.accent,
                ),
              ),

              const SizedBox(height: 24),

              // Point buttons
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      // Team A point button
                      Expanded(
                        child: _PointButton(
                          teamName: widget.teamAName,
                          accent: widget.accent,
                          enabled:
                              !state.isSetComplete && !state.isMatchComplete,
                          onTap: () => notifier.scorePoint(widget.teamAId),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Team B point button
                      Expanded(
                        child: _PointButton(
                          teamName: widget.teamBName,
                          accent: widget.accent,
                          enabled:
                              !state.isSetComplete && !state.isMatchComplete,
                          onTap: () => notifier.scorePoint(widget.teamBId),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Undo button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: state.pointNumber > 0 && !state.isLoading
                        ? () => notifier.undoLastPoint()
                        : null,
                    icon: Icon(
                      Icons.undo_rounded,
                      size: 18,
                      color: state.pointNumber > 0
                          ? AppColors.textMuted
                          : AppColors.textDim,
                    ),
                    label: Text(
                      'Undo Last Point',
                      style: GoogleFonts.inter(
                        color: state.pointNumber > 0
                            ? AppColors.textMuted
                            : AppColors.textDim,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: AppColors.bgBorder,
                        width: 1,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Queue status badge
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: QueueStatusBadge(),
              ),

              // Loading indicator
              if (state.isLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: widget.accent,
                    ),
                  ),
                ),

              const SizedBox(height: 20),
            ],
          ),

          // Set won overlay
          if (_showSetWonOverlay) _setWonOverlayWidget(),
        ],
      ),
    );
  }

  Widget _setWonOverlayWidget() {
    return Positioned.fill(
      child: AnimatedOpacity(
        opacity: _showSetWonOverlay ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: Container(
          color: AppColors.bgMain.withValues(alpha: 0.85),
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.symmetric(
                horizontal: 32,
                vertical: 28,
              ),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: widget.accent.withValues(alpha: 0.4),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.accent.withValues(alpha: 0.2),
                    blurRadius: 30,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          widget.accent.withValues(alpha: 0.3),
                          widget.accent.withValues(alpha: 0.1),
                        ],
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        '\u{1F3D0}', // volleyball emoji
                        style: TextStyle(fontSize: 24),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _setWonText,
                    style: GoogleFonts.inter(
                      color: widget.accent,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMatchResult(VolleyballScoringState state) {
    if (_matchResultShown) return;
    _matchResultShown = true;

    final accent = widget.accent;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VolleyballMatchResultSheet(
        state: state,
        accent: accent,
        onDone: () {
          Navigator.of(context).pop(); // close sheet
          Navigator.of(context).pop(); // go back
        },
      ),
    );
  }

  Future<void> _confirmExit(BuildContext context) async {
    final state = ref.read(volleyballScoringNotifierProvider);
    if (state.pointNumber == 0 && state.completedSets.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Leave match?',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Your scoring progress is saved. You can resume this match later.',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Leave',
              style: GoogleFonts.inter(
                color: widget.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (result == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }
}

// ─── Point Button ──────────────────────────────────────────────────────────

class _PointButton extends StatefulWidget {
  final String teamName;
  final Color accent;
  final bool enabled;
  final VoidCallback onTap;

  const _PointButton({
    required this.teamName,
    required this.accent,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_PointButton> createState() => _PointButtonState();
}

class _PointButtonState extends State<_PointButton> {
  bool _pressing = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressing = true) : null,
      onTapUp: widget.enabled
          ? (_) {
              setState(() => _pressing = false);
              HapticFeedback.lightImpact();
              widget.onTap();
            }
          : null,
      onTapCancel:
          widget.enabled ? () => setState(() => _pressing = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        constraints: const BoxConstraints(minHeight: 120),
        decoration: BoxDecoration(
          color: _pressing
              ? widget.accent.withValues(alpha: 0.15)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _pressing
                ? widget.accent.withValues(alpha: 0.5)
                : AppColors.bgBorder,
            width: _pressing ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.teamName,
                style: GoogleFonts.inter(
                  color: widget.enabled
                      ? AppColors.textPrimary
                      : AppColors.textDim,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                'POINT',
                style: GoogleFonts.inter(
                  color: widget.enabled
                      ? widget.accent
                      : AppColors.textDim,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Match Result Bottom Sheet ─────────────────────────────────────────────

class _VolleyballMatchResultSheet extends StatelessWidget {
  final VolleyballScoringState state;
  final Color accent;
  final VoidCallback onDone;

  const _VolleyballMatchResultSheet({
    required this.state,
    required this.accent,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final winnerName = state.matchWinnerName ?? 'Unknown';
    final setsText = '${state.teamASetsWon}-${state.teamBSetsWon}';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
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
              child: const Center(
                child: Text(
                  '\u{1F3C6}', // trophy
                  style: TextStyle(fontSize: 28),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Winner name
            Text(
              winnerName,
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
              '$winnerName wins the match ($setsText)',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Match summary — set-by-set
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
                  const SizedBox(height: 14),

                  // Header row
                  Row(
                    children: [
                      const SizedBox(width: 50),
                      Expanded(
                        child: Text(
                          state.teamAName,
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          state.teamBName,
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(
                    color: AppColors.bgBorder,
                    height: 1,
                  ),
                  const SizedBox(height: 8),

                  // Set rows
                  for (final set in state.completedSets) ...[
                    _setRow(set),
                    const SizedBox(height: 6),
                  ],

                  const SizedBox(height: 8),
                  const Divider(
                    color: AppColors.bgBorder,
                    height: 1,
                  ),
                  const SizedBox(height: 8),

                  // Total sets row
                  Row(
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text(
                          'Sets',
                          style: GoogleFonts.inter(
                            color: AppColors.textHint,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${state.teamASetsWon}',
                          style: GoogleFonts.inter(
                            color: state.matchWinner == state.teamAId
                                ? accent
                                : AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${state.teamBSetsWon}',
                          style: GoogleFonts.inter(
                            color: state.matchWinner == state.teamBId
                                ? accent
                                : AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Done button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: onDone,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: AppColors.bgMain,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Done',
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

  Widget _setRow(SetResult set) {
    final teamAWon = set.winnerTeamId == state.teamAId;

    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            'Set ${set.setOrGameNumber}',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            '${set.teamAFinalScore}',
            style: GoogleFonts.inter(
              color: teamAWon ? accent : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: teamAWon ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          child: Text(
            '${set.teamBFinalScore}',
            style: GoogleFonts.inter(
              color: !teamAWon ? accent : AppColors.textSecondary,
              fontSize: 13,
              fontWeight: !teamAWon ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

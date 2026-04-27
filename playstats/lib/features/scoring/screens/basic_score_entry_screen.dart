import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/features/scoring/providers/scoring_providers.dart';
import 'package:playstats/features/scoring/widgets/cricket_score_input.dart';
import 'package:playstats/features/scoring/widgets/sets_score_input.dart';
import 'package:playstats/features/scoring/widgets/complete_match_dialog.dart';
import 'package:playstats/shared/widgets/queue_status_badge.dart';

/// Legacy basic score entry screen (simple innings/set-based scoring).
///
/// This is the original scoring UI that uses the match_scores table for
/// simple text-based score entry. It is used as a fallback when detailed
/// ball-by-ball / point-by-point scoring is not available.
class BasicScoreEntryScreen extends ConsumerStatefulWidget {
  final String matchId;
  final int? matchNumber;
  final String tournamentName;
  final String? round;
  final String sport; // 'cricket', 'volleyball', 'badminton'
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;
  final String matchStatus; // 'live', 'upcoming', etc.

  const BasicScoreEntryScreen({
    super.key,
    required this.matchId,
    this.matchNumber,
    required this.tournamentName,
    this.round,
    required this.sport,
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
    this.matchStatus = 'live',
  });

  @override
  ConsumerState<BasicScoreEntryScreen> createState() =>
      _BasicScoreEntryScreenState();
}

class _BasicScoreEntryScreenState
    extends ConsumerState<BasicScoreEntryScreen> {
  // Current score values from the active input widget.
  String _teamAScore = '';
  String _teamBScore = '';
  String _liveNote = '';
  bool _saving = false;

  SportTheme get _sportTheme => SportTheme.fromSport(widget.sport);

  bool get _isCricket => widget.sport == 'cricket';
  bool get _isVolleyball => widget.sport == 'volleyball';

  /// Number of tabs. Cricket = 2 innings, Volleyball = 5 sets, Badminton = 3 games.
  int get _tabCount {
    if (_isCricket) return 2;
    if (_isVolleyball) return 5;
    return 3; // badminton
  }

  /// Label for each tab.
  String _tabLabel(int index) {
    if (_isCricket) return 'Innings ${index + 1}';
    if (_isVolleyball) return 'Set ${index + 1}';
    return 'Game ${index + 1}';
  }

  // ── Save score to offline queue ──────────────────────────────────────────
  Future<void> _saveScore() async {
    if (_teamAScore.isEmpty && _teamBScore.isEmpty && _liveNote.isEmpty) {
      _showSnack('Enter at least one score value');
      return;
    }

    setState(() => _saving = true);

    try {
      final currentInnings = ref.read(currentInningsProvider);
      await ref.read(queueNotifierProvider.notifier).saveScore(
            matchId: widget.matchId,
            inningsOrSet: currentInnings,
            teamAScore: _teamAScore.isNotEmpty ? _teamAScore : null,
            teamBScore: _teamBScore.isNotEmpty ? _teamBScore : null,
            liveNote: _liveNote.isNotEmpty ? _liveNote : null,
          );

      if (!mounted) return;
      _showSnack('Score saved', isError: false);

      // Refresh scores from server
      ref.invalidate(matchScoresProvider(widget.matchId));
    } catch (e) {
      if (!mounted) return;
      _showSnack('Failed to save score');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String msg, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        backgroundColor: isError ? AppColors.liveRed : AppColors.finishedBg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openCompleteDialog() {
    CompleteMatchDialog.show(
      context,
      matchId: widget.matchId,
      teamAId: widget.teamAId,
      teamBId: widget.teamBId,
      teamAName: widget.teamAName,
      teamBName: widget.teamBName,
      sportTheme: _sportTheme,
      onCompleted: () {
        _showSnack('Match completed!', isError: false);
        Navigator.pop(context); // pop back from score entry
      },
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final theme = _sportTheme;
    final scoresAsync = ref.watch(matchScoresProvider(widget.matchId));
    final currentInnings = ref.watch(currentInningsProvider);

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // ── AppBar ──
            _buildAppBar(theme),

            // ── Scrollable content ──
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    // ── Tournament + round ──
                    Text(
                      widget.tournamentName,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (widget.round != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Round: ${widget.round}',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // ── Team names row ──
                    _buildTeamsRow(theme),

                    const SizedBox(height: 20),

                    // ── Innings/Set selector ──
                    _buildTabSelector(theme, currentInnings),

                    const SizedBox(height: 20),

                    // ── Sport-specific input ──
                    scoresAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      error: (_, _) => _buildScoreInput([], currentInnings),
                      data: (scores) =>
                          _buildScoreInput(scores, currentInnings),
                    ),

                    const SizedBox(height: 28),

                    // ── Save Score button ──
                    _buildSaveButton(theme),

                    const SizedBox(height: 12),

                    // ── Complete Match button ──
                    _buildCompleteButton(theme),

                    const SizedBox(height: 20),

                    // ── Queue status ──
                    const Center(child: QueueStatusBadge()),

                    const SizedBox(height: 16),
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
  Widget _buildAppBar(SportTheme theme) {
    final isLive = widget.matchStatus == 'live';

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
              widget.matchNumber != null
                  ? 'Match #${widget.matchNumber}'
                  : 'Score Entry',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (isLive) _buildLiveIndicator(),
        ],
      ),
    );
  }

  Widget _buildLiveIndicator() {
    return _PulsingDot(color: AppColors.liveRed);
  }

  // ── Teams row ───────────────────────────────────────────────────────────
  Widget _buildTeamsRow(SportTheme theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.teamAName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: theme.bgTint,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.borderTint, width: 1),
            ),
            child: Text(
              'vs',
              style: GoogleFonts.inter(
                color: theme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              widget.teamBName,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab selector (innings/set/game) ─────────────────────────────────────
  Widget _buildTabSelector(SportTheme theme, int currentInnings) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(_tabCount, (i) {
          final tabNum = i + 1;
          final isActive = tabNum == currentInnings;

          return Padding(
            padding: EdgeInsets.only(right: i < _tabCount - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () =>
                  ref.read(currentInningsProvider.notifier).state = tabNum,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: isActive
                    ? theme.pillActiveDecoration
                    : BoxDecoration(
                        color: AppColors.bgBorder,
                        borderRadius: BorderRadius.circular(20),
                      ),
                child: Text(
                  _tabLabel(i),
                  style: GoogleFonts.inter(
                    color: isActive ? theme.primary : AppColors.textHint,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Sport-specific input ────────────────────────────────────────────────
  Widget _buildScoreInput(
      List<MatchScoreData> allScores, int currentInnings) {
    // Find existing data for the currently selected innings/set.
    final existing = allScores.where((s) => s.inningsOrSet == currentInnings);
    final current = existing.isNotEmpty ? existing.first : null;

    if (_isCricket) {
      return CricketScoreInput(
        key: ValueKey('cricket_$currentInnings'),
        teamAName: widget.teamAName,
        teamBName: widget.teamBName,
        sportTheme: _sportTheme,
        initialTeamAScore: current?.teamAScore,
        initialTeamBScore: current?.teamBScore,
        initialLiveNote: current?.liveNote,
        onChanged: ({
          required String teamAScore,
          required String teamBScore,
          required String liveNote,
        }) {
          _teamAScore = teamAScore;
          _teamBScore = teamBScore;
          _liveNote = liveNote;
        },
      );
    }

    // Volleyball or Badminton — build existing scores map for summary row.
    final Map<int, SetScoreEntry> existingMap = {};
    for (final s in allScores) {
      if (s.inningsOrSet != currentInnings) {
        existingMap[s.inningsOrSet] = SetScoreEntry(
          teamAScore: s.teamAScore ?? '0',
          teamBScore: s.teamBScore ?? '0',
        );
      }
    }

    return SetsScoreInput(
      key: ValueKey('sets_${widget.sport}_$currentInnings'),
      teamAName: widget.teamAName,
      teamBName: widget.teamBName,
      sportTheme: _sportTheme,
      unitLabel: _isVolleyball ? 'Set' : 'Game',
      currentUnit: currentInnings,
      existingScores: existingMap,
      initialTeamAScore: current?.teamAScore,
      initialTeamBScore: current?.teamBScore,
      initialLiveNote: current?.liveNote,
      onChanged: ({
        required String teamAScore,
        required String teamBScore,
        required String liveNote,
      }) {
        _teamAScore = teamAScore;
        _teamBScore = teamBScore;
        _liveNote = liveNote;
      },
    );
  }

  // ── Save button ─────────────────────────────────────────────────────────
  Widget _buildSaveButton(SportTheme theme) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: theme.gradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ElevatedButton(
          onPressed: _saving ? null : _saveScore,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
          child: _saving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('\u{1F4BE}', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(
                      'Save Score',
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

  // ── Complete Match button ───────────────────────────────────────────────
  Widget _buildCompleteButton(SportTheme theme) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: _openCompleteDialog,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: theme.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('\u{1F3C6}', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            Text(
              'Complete Match',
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
}

// ── Pulsing live dot ──────────────────────────────────────────────────────
class _PulsingDot extends StatefulWidget {
  final Color color;

  const _PulsingDot({required this.color});

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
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
    _opacity = Tween<double>(begin: 0.4, end: 1.0).animate(_controller);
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
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.4),
              blurRadius: 8,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

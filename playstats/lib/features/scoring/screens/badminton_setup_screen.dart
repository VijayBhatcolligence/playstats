import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/screens/badminton_scoring_screen.dart';

const _uuid = Uuid();

/// Pre-match setup screen for badminton.
///
/// Configures match type, points per game, shuttlecock type, court type,
/// umpire, and first server. On "Start Match", posts config and navigates
/// to the scoring screen.
class BadmintonSetupScreen extends ConsumerStatefulWidget {
  final String matchId;
  final String tournamentId;
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;

  const BadmintonSetupScreen({
    super.key,
    required this.matchId,
    required this.tournamentId,
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
  });

  @override
  ConsumerState<BadmintonSetupScreen> createState() =>
      _BadmintonSetupScreenState();
}

class _BadmintonSetupScreenState extends ConsumerState<BadmintonSetupScreen> {
  // Config values
  String _matchType = 'singles';
  int _pointsPerGame = 21;
  String _shuttlecockType = 'feather';
  String _courtType = 'indoor';
  String? _firstServerId; // teamId of first server

  // Umpire
  final _umpireNameController = TextEditingController();

  bool _submitting = false;
  String? _error;

  static const _accent = SportTheme.badminton;

  @override
  void initState() {
    super.initState();
    _firstServerId = widget.teamAId; // default: team A serves first
  }

  @override
  void dispose() {
    _umpireNameController.dispose();
    super.dispose();
  }

  Future<void> _startMatch() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final configId = _uuid.v4();

      // POST config via queue
      await ref.read(queueNotifierProvider.notifier).saveEvent(
        matchId: widget.matchId,
        action: 'config',
        payload: {
          'matchId': widget.matchId,
          'sportType': 'badminton',
          'gamesToWin': 2,
          'pointsPerGame': _pointsPerGame,
          'matchType': _matchType,
          'shuttlecockType': _shuttlecockType,
          'courtType': _courtType,
          'umpire1Name': _umpireNameController.text.trim().isNotEmpty
              ? _umpireNameController.text.trim()
              : null,
        },
      );

      if (!mounted) return;

      // Build MatchConfig
      final matchConfig = MatchConfig(
        id: configId,
        matchId: widget.matchId,
        sportType: 'badminton',
        gamesToWin: 2,
        pointsPerGame: _pointsPerGame,
        matchType: _matchType,
        shuttlecockType: _shuttlecockType,
        courtType: _courtType,
        umpire1Name: _umpireNameController.text.trim().isNotEmpty
            ? _umpireNameController.text.trim()
            : null,
      );

      // Navigate to scoring screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => BadmintonScoringScreen(
            matchId: widget.matchId,
            matchConfig: matchConfig,
            teamAId: widget.teamAId,
            teamAName: widget.teamAName,
            teamBId: widget.teamBId,
            teamBName: widget.teamBName,
            initialServerId: _firstServerId ?? widget.teamAId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Failed to start match. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent.primary;

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // ── AppBar ──
            _buildAppBar(accent),

            // ── Content ──
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Match Type ──
                    _sectionLabel('MATCH TYPE'),
                    const SizedBox(height: 8),
                    _buildMatchTypeCards(accent),

                    const SizedBox(height: 24),

                    // ── Points per Game ──
                    _sectionLabel('POINTS PER GAME'),
                    const SizedBox(height: 8),
                    _buildPointsPerGameSelector(accent),

                    const SizedBox(height: 24),

                    // ── Games to Win ──
                    _sectionLabel('FORMAT'),
                    const SizedBox(height: 8),
                    _buildFormatInfo(accent),

                    const SizedBox(height: 24),

                    // ── Shuttlecock Type ──
                    _sectionLabel('SHUTTLECOCK'),
                    const SizedBox(height: 8),
                    _buildShuttlecockCards(accent),

                    const SizedBox(height: 24),

                    // ── Court Type ──
                    _sectionLabel('COURT TYPE'),
                    const SizedBox(height: 8),
                    _buildCourtTypeCards(accent),

                    const SizedBox(height: 24),

                    // ── First Server ──
                    _sectionLabel('FIRST SERVER'),
                    const SizedBox(height: 8),
                    _buildFirstServerCards(accent),

                    const SizedBox(height: 24),

                    // ── Umpire ──
                    _sectionLabel('UMPIRE (OPTIONAL)'),
                    const SizedBox(height: 8),
                    _buildUmpireField(accent),

                    const SizedBox(height: 32),

                    // ── Error ──
                    if (_error != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.liveRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.liveRed.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          _error!,
                          style: GoogleFonts.inter(
                            color: AppColors.liveRed,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── Start Match Button ──
                    _buildStartButton(accent),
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

  Widget _buildAppBar(Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 20, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          Text(
            '\u{1F3F8}', // shuttlecock emoji
            style: const TextStyle(fontSize: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Badminton Setup',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Section Label ──────────────────────────────────────────────────────

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: AppColors.textHint,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
      ),
    );
  }

  // ── Match Type Cards ───────────────────────────────────────────────────

  Widget _buildMatchTypeCards(Color accent) {
    final types = [
      ('singles', 'Singles'),
      ('doubles', 'Doubles'),
      ('mixed_doubles', 'Mixed Doubles'),
    ];

    return Row(
      children: types.map((t) {
        final isSelected = _matchType == t.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _matchType = t.$1),
            child: Container(
              margin: EdgeInsets.only(
                right: t.$1 != 'mixed_doubles' ? 8 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.12)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  t.$2,
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Points per Game Selector ───────────────────────────────────────────

  Widget _buildPointsPerGameSelector(Color accent) {
    final options = [11, 15, 21];

    return Row(
      children: options.map((pts) {
        final isSelected = _pointsPerGame == pts;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _pointsPerGame = pts),
            child: Container(
              margin: EdgeInsets.only(
                right: pts != 21 ? 8 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.12)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  '$pts',
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Format Info ────────────────────────────────────────────────────────

  Widget _buildFormatInfo(Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: 10),
          Text(
            'Best of 3 games (first to win 2)',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Shuttlecock Cards ──────────────────────────────────────────────────

  Widget _buildShuttlecockCards(Color accent) {
    final types = [
      ('feather', 'Feather'),
      ('nylon', 'Nylon'),
    ];

    return Row(
      children: types.map((t) {
        final isSelected = _shuttlecockType == t.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _shuttlecockType = t.$1),
            child: Container(
              margin: EdgeInsets.only(
                right: t.$1 == 'feather' ? 8 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.12)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  t.$2,
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Court Type Cards ───────────────────────────────────────────────────

  Widget _buildCourtTypeCards(Color accent) {
    final types = [
      ('indoor', 'Indoor'),
      ('outdoor', 'Outdoor'),
    ];

    return Row(
      children: types.map((t) {
        final isSelected = _courtType == t.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _courtType = t.$1),
            child: Container(
              margin: EdgeInsets.only(
                right: t.$1 == 'indoor' ? 8 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.12)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  t.$2,
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── First Server Cards ─────────────────────────────────────────────────

  Widget _buildFirstServerCards(Color accent) {
    final teams = [
      (widget.teamAId, widget.teamAName),
      (widget.teamBId, widget.teamBName),
    ];

    return Row(
      children: teams.map((t) {
        final isSelected = _firstServerId == t.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _firstServerId = t.$1),
            child: Container(
              margin: EdgeInsets.only(
                right: t.$1 == widget.teamAId ? 8 : 0,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.12)
                    : AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? accent
                      : AppColors.bgBorder,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  t.$2,
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Umpire Field ───────────────────────────────────────────────────────

  Widget _buildUmpireField(Color accent) {
    return TextField(
      controller: _umpireNameController,
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: 'Umpire name',
        hintStyle: GoogleFonts.inter(
          color: AppColors.textDim,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        filled: true,
        fillColor: AppColors.bgCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }

  // ── Start Match Button ─────────────────────────────────────────────────

  Widget _buildStartButton(Color accent) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _submitting ? null : _startMatch,
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: accent.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        child: _submitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(
                'Start Match',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }
}

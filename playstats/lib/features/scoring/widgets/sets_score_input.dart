import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';

/// Shared score input for Volleyball and Badminton.
///
/// Shows points input for team A and team B for the current set/game,
/// a summary row of sets/games won so far, and a live-note field.
class SetsScoreInput extends StatefulWidget {
  final String teamAName;
  final String teamBName;
  final SportTheme sportTheme;

  /// "Set" for volleyball, "Game" for badminton.
  final String unitLabel;

  /// Current set/game number (1-based).
  final int currentUnit;

  /// Existing scores for all sets/games so far — used for the summary row.
  /// Key = innings_or_set number, value = {teamAScore, teamBScore}.
  final Map<int, SetScoreEntry> existingScores;

  /// Initial values for the current set/game.
  final String? initialTeamAScore;
  final String? initialTeamBScore;
  final String? initialLiveNote;

  final void Function({
    required String teamAScore,
    required String teamBScore,
    required String liveNote,
  }) onChanged;

  const SetsScoreInput({
    super.key,
    required this.teamAName,
    required this.teamBName,
    required this.sportTheme,
    required this.unitLabel,
    required this.currentUnit,
    this.existingScores = const {},
    this.initialTeamAScore,
    this.initialTeamBScore,
    this.initialLiveNote,
    required this.onChanged,
  });

  @override
  State<SetsScoreInput> createState() => _SetsScoreInputState();
}

class _SetsScoreInputState extends State<SetsScoreInput> {
  late final TextEditingController _aPoints;
  late final TextEditingController _bPoints;
  late final TextEditingController _liveNote;

  @override
  void initState() {
    super.initState();
    _aPoints = TextEditingController(text: widget.initialTeamAScore ?? '');
    _bPoints = TextEditingController(text: widget.initialTeamBScore ?? '');
    _liveNote = TextEditingController(text: widget.initialLiveNote ?? '');
  }

  @override
  void didUpdateWidget(covariant SetsScoreInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUnit != widget.currentUnit) {
      _aPoints.text = widget.initialTeamAScore ?? '';
      _bPoints.text = widget.initialTeamBScore ?? '';
      _liveNote.text = widget.initialLiveNote ?? '';
    }
  }

  @override
  void dispose() {
    _aPoints.dispose();
    _bPoints.dispose();
    _liveNote.dispose();
    super.dispose();
  }

  void _emitChange() {
    widget.onChanged(
      teamAScore: _aPoints.text.trim(),
      teamBScore: _bPoints.text.trim(),
      liveNote: _liveNote.text,
    );
  }

  /// Count how many sets/games each team has won from existing scores.
  ({int teamAWon, int teamBWon}) _countWins() {
    int aWon = 0;
    int bWon = 0;
    for (final entry in widget.existingScores.entries) {
      final aVal = int.tryParse(entry.value.teamAScore) ?? 0;
      final bVal = int.tryParse(entry.value.teamBScore) ?? 0;
      if (aVal > bVal) {
        aWon++;
      } else if (bVal > aVal) {
        bWon++;
      }
    }
    return (teamAWon: aWon, teamBWon: bWon);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.sportTheme.primary;
    final wins = _countWins();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Summary row: sets/games won ──
        _buildSummaryRow(wins, accent),

        const SizedBox(height: 20),

        // ── Team A points ──
        _teamLabel(widget.teamAName),
        const SizedBox(height: 8),
        _pointsInput(_aPoints, accent,
            'Points (${widget.unitLabel} ${widget.currentUnit})'),

        const SizedBox(height: 20),

        // ── Team B points ──
        _teamLabel(widget.teamBName),
        const SizedBox(height: 8),
        _pointsInput(_bPoints, accent,
            'Points (${widget.unitLabel} ${widget.currentUnit})'),

        const SizedBox(height: 24),

        // ── Live Note ──
        _fieldLabel('LIVE NOTE'),
        const SizedBox(height: 6),
        _buildLiveNoteField(accent),
      ],
    );
  }

  Widget _buildSummaryRow(({int teamAWon, int teamBWon}) wins, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            widget.teamAName,
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              gradient: widget.sportTheme.gradient,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${wins.teamAWon}  \u2013  ${wins.teamBWon}',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            widget.teamBName,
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

  Widget _teamLabel(String name) {
    return Text(
      name,
      style: GoogleFonts.inter(
        color: AppColors.textSecondary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _fieldLabel(String text) {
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

  Widget _pointsInput(
      TextEditingController controller, Color accent, String hint) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textAlign: TextAlign.center,
      onChanged: (_) => _emitChange(),
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(
          color: AppColors.textDim,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: AppColors.bgCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildLiveNoteField(Color accent) {
    final placeholder = widget.unitLabel == 'Set'
        ? 'e.g. Current Set: 22 \u2013 19'
        : 'e.g. Game 2: 15 \u2013 12';

    return TextField(
      controller: _liveNote,
      onChanged: (_) => _emitChange(),
      maxLines: 2,
      style: GoogleFonts.inter(
        color: AppColors.textSecondary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: placeholder,
        hintStyle: GoogleFonts.inter(
          color: AppColors.textDim,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        filled: true,
        fillColor: AppColors.bgCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
    );
  }
}

/// Simple holder for a set/game score pair.
class SetScoreEntry {
  final String teamAScore;
  final String teamBScore;

  const SetScoreEntry({required this.teamAScore, required this.teamBScore});
}

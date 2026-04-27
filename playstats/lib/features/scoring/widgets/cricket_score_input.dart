import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';

/// Cricket-specific score input.
///
/// Shows runs / wickets (overs) for each team, plus a live-note field.
/// Calls [onChanged] whenever any value changes with formatted score strings.
class CricketScoreInput extends StatefulWidget {
  final String teamAName;
  final String teamBName;
  final SportTheme sportTheme;
  final String? initialTeamAScore; // e.g. "178-5 (20.0)"
  final String? initialTeamBScore;
  final String? initialLiveNote;
  final void Function({
    required String teamAScore,
    required String teamBScore,
    required String liveNote,
  }) onChanged;

  const CricketScoreInput({
    super.key,
    required this.teamAName,
    required this.teamBName,
    required this.sportTheme,
    this.initialTeamAScore,
    this.initialTeamBScore,
    this.initialLiveNote,
    required this.onChanged,
  });

  @override
  State<CricketScoreInput> createState() => _CricketScoreInputState();
}

class _CricketScoreInputState extends State<CricketScoreInput> {
  late final TextEditingController _aRuns;
  late final TextEditingController _aWickets;
  late final TextEditingController _aOvers;
  late final TextEditingController _bRuns;
  late final TextEditingController _bWickets;
  late final TextEditingController _bOvers;
  late final TextEditingController _liveNote;

  @override
  void initState() {
    super.initState();
    final aParsed = _parseCricketScore(widget.initialTeamAScore);
    final bParsed = _parseCricketScore(widget.initialTeamBScore);

    _aRuns = TextEditingController(text: aParsed.runs);
    _aWickets = TextEditingController(text: aParsed.wickets);
    _aOvers = TextEditingController(text: aParsed.overs);
    _bRuns = TextEditingController(text: bParsed.runs);
    _bWickets = TextEditingController(text: bParsed.wickets);
    _bOvers = TextEditingController(text: bParsed.overs);
    _liveNote = TextEditingController(text: widget.initialLiveNote ?? '');
  }

  @override
  void dispose() {
    _aRuns.dispose();
    _aWickets.dispose();
    _aOvers.dispose();
    _bRuns.dispose();
    _bWickets.dispose();
    _bOvers.dispose();
    _liveNote.dispose();
    super.dispose();
  }

  /// Parse "178-5 (20.0)" into components.
  _CricketParts _parseCricketScore(String? score) {
    if (score == null || score.isEmpty) {
      return const _CricketParts(runs: '', wickets: '', overs: '');
    }
    // Format: "runs-wickets (overs)" or "runs-wickets"
    final oversMatch = RegExp(r'\(([^)]+)\)').firstMatch(score);
    final overs = oversMatch?.group(1) ?? '';
    final withoutOvers = score.replaceAll(RegExp(r'\s*\([^)]*\)'), '');
    final parts = withoutOvers.split('-');
    return _CricketParts(
      runs: parts.isNotEmpty ? parts[0].trim() : '',
      wickets: parts.length > 1 ? parts[1].trim() : '',
      overs: overs.trim(),
    );
  }

  String _formatScore(
      TextEditingController runs,
      TextEditingController wickets,
      TextEditingController overs,
      ) {
    final r = runs.text.trim();
    final w = wickets.text.trim();
    final o = overs.text.trim();
    if (r.isEmpty && w.isEmpty && o.isEmpty) return '';
    var result = '${r.isNotEmpty ? r : "0"}-${w.isNotEmpty ? w : "0"}';
    if (o.isNotEmpty) result += ' ($o)';
    return result;
  }

  void _emitChange() {
    widget.onChanged(
      teamAScore: _formatScore(_aRuns, _aWickets, _aOvers),
      teamBScore: _formatScore(_bRuns, _bWickets, _bOvers),
      liveNote: _liveNote.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.sportTheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Team A ──
        _teamLabel(widget.teamAName),
        const SizedBox(height: 8),
        _scoreRow(_aRuns, _aWickets, _aOvers, accent),

        const SizedBox(height: 20),

        // ── Team B ──
        _teamLabel(widget.teamBName),
        const SizedBox(height: 8),
        _scoreRow(_bRuns, _bWickets, _bOvers, accent),

        const SizedBox(height: 24),

        // ── Live Note ──
        _fieldLabel('LIVE NOTE'),
        const SizedBox(height: 6),
        _buildLiveNoteField(accent),
      ],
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

  Widget _scoreRow(
    TextEditingController runs,
    TextEditingController wickets,
    TextEditingController overs,
    Color accent,
  ) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: _scoreBox(
            controller: runs,
            hint: 'Runs',
            accent: accent,
            inputType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '/',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: _scoreBox(
            controller: wickets,
            hint: 'Wkts',
            accent: accent,
            inputType: TextInputType.number,
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '(',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: _scoreBox(
            controller: overs,
            hint: 'Overs',
            accent: accent,
            inputType: const TextInputType.numberWithOptions(decimal: true),
            formatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
            ],
          ),
        ),
        Text(
          ')',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _scoreBox({
    required TextEditingController controller,
    required String hint,
    required Color accent,
    TextInputType? inputType,
    List<TextInputFormatter>? formatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: inputType,
      inputFormatters: formatters,
      textAlign: TextAlign.center,
      onChanged: (_) => _emitChange(),
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 20,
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
            const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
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
        hintText: 'e.g. Need 43 runs in 28 balls',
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

class _CricketParts {
  final String runs;
  final String wickets;
  final String overs;

  const _CricketParts({
    required this.runs,
    required this.wickets,
    required this.overs,
  });
}

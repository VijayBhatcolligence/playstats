import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/screens/volleyball_scoring_screen.dart';

/// Pre-match setup screen for volleyball.
///
/// Configures: sets format (best-of-3/5), points per set, final set points,
/// court type, and optional umpire info. On submit, POSTs config via the
/// event queue and navigates to the scoring screen.
class VolleyballSetupScreen extends ConsumerStatefulWidget {
  final String matchId;
  final String tournamentId;
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;

  const VolleyballSetupScreen({
    super.key,
    required this.matchId,
    required this.tournamentId,
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
  });

  @override
  ConsumerState<VolleyballSetupScreen> createState() =>
      _VolleyballSetupScreenState();
}

class _VolleyballSetupScreenState
    extends ConsumerState<VolleyballSetupScreen> {
  final _accent = SportTheme.volleyball.primary;

  // Match format
  int _setsToWin = 2; // 2 = best-of-3, 3 = best-of-5

  // Points
  final _pointsPerSetController = TextEditingController(text: '25');
  final _finalSetPointsController = TextEditingController(text: '15');

  // Court type
  String _courtType = 'indoor'; // indoor, outdoor, beach

  // Umpire
  final _umpireNameController = TextEditingController();
  final _umpirePhoneController = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _pointsPerSetController.dispose();
    _finalSetPointsController.dispose();
    _umpireNameController.dispose();
    _umpirePhoneController.dispose();
    super.dispose();
  }

  Future<void> _startMatch() async {
    // Validate
    final pointsPerSet = int.tryParse(_pointsPerSetController.text);
    final finalSetPoints = int.tryParse(_finalSetPointsController.text);

    if (pointsPerSet == null || pointsPerSet < 1 || pointsPerSet > 99) {
      _showSnack('Enter valid points per set (1-99)');
      return;
    }
    if (finalSetPoints == null ||
        finalSetPoints < 1 ||
        finalSetPoints > 99) {
      _showSnack('Enter valid final set points (1-99)');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      // POST config via event queue
      await ref.read(queueNotifierProvider.notifier).saveEvent(
        matchId: widget.matchId,
        action: 'config',
        payload: {
          'matchId': widget.matchId,
          'sportType': 'volleyball',
          'setsToWin': _setsToWin,
          'pointsPerSet': pointsPerSet,
          'finalSetPoints': finalSetPoints,
          'courtType': _courtType,
          if (_umpireNameController.text.trim().isNotEmpty)
            'umpire1Name': _umpireNameController.text.trim(),
          if (_umpirePhoneController.text.trim().isNotEmpty)
            'umpire1Phone': _umpirePhoneController.text.trim(),
        },
      );

      if (!mounted) return;

      // Build MatchConfig for the scoring screen
      final config = MatchConfig(
        id: '', // server will assign
        matchId: widget.matchId,
        sportType: 'volleyball',
        setsToWin: _setsToWin,
        pointsPerSet: pointsPerSet,
        finalSetPoints: finalSetPoints,
        courtType: _courtType,
        umpire1Name: _umpireNameController.text.trim().isNotEmpty
            ? _umpireNameController.text.trim()
            : null,
        umpire1Phone: _umpirePhoneController.text.trim().isNotEmpty
            ? _umpirePhoneController.text.trim()
            : null,
      );

      // Navigate to scoring screen, replacing this screen
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VolleyballScoringScreen(
            matchId: widget.matchId,
            matchConfig: config,
            teamAId: widget.teamAId,
            teamAName: widget.teamAName,
            teamBId: widget.teamBId,
            teamBName: widget.teamBName,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        backgroundColor: AppColors.liveRed,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgMain,
      appBar: AppBar(
        backgroundColor: AppColors.bgMain,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Volleyball Setup',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Match header
            _matchHeader(),
            const SizedBox(height: 28),

            // Best of selection
            _sectionLabel('MATCH FORMAT'),
            const SizedBox(height: 10),
            _bestOfSelector(),
            const SizedBox(height: 24),

            // Points per set
            _sectionLabel('POINTS PER SET'),
            const SizedBox(height: 10),
            _numberInput(
              controller: _pointsPerSetController,
              hint: '25',
            ),
            const SizedBox(height: 24),

            // Final set points
            _sectionLabel('FINAL SET POINTS'),
            const SizedBox(height: 10),
            _numberInput(
              controller: _finalSetPointsController,
              hint: '15',
            ),
            const SizedBox(height: 24),

            // Court type
            _sectionLabel('COURT TYPE'),
            const SizedBox(height: 10),
            _courtTypeSelector(),
            const SizedBox(height: 24),

            // Umpire info
            _sectionLabel('UMPIRE (OPTIONAL)'),
            const SizedBox(height: 10),
            _textInput(
              controller: _umpireNameController,
              hint: 'Umpire name',
              icon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 10),
            _textInput(
              controller: _umpirePhoneController,
              hint: 'Umpire phone',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 32),

            // Error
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
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Start Match button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : _startMatch,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: AppColors.bgMain,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                  disabledBackgroundColor: _accent.withValues(alpha: 0.4),
                ),
                child: _submitting
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.bgMain,
                        ),
                      )
                    : Text(
                        'Start Match',
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  // ─── Widgets ──────────────────────────────────────────────────────────────

  Widget _matchHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder),
      ),
      child: Row(
        children: [
          Text(
            SportTheme.volleyball.emoji,
            style: const TextStyle(fontSize: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.teamAName} vs ${widget.teamBName}',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Volleyball',
                  style: GoogleFonts.inter(
                    color: _accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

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

  Widget _bestOfSelector() {
    return Row(
      children: [
        Expanded(child: _formatCard(2, 'Best of 3')),
        const SizedBox(width: 12),
        Expanded(child: _formatCard(3, 'Best of 5')),
      ],
    );
  }

  Widget _formatCard(int setsToWin, String label) {
    final selected = _setsToWin == setsToWin;
    return GestureDetector(
      onTap: () => setState(() => _setsToWin = setsToWin),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected
              ? _accent.withValues(alpha: 0.1)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _accent : AppColors.bgBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '${setsToWin * 2 - 1}',
              style: GoogleFonts.inter(
                color: selected ? _accent : AppColors.textSecondary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                color: selected ? _accent : AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _courtTypeSelector() {
    return Row(
      children: [
        Expanded(child: _courtCard('indoor', 'Indoor')),
        const SizedBox(width: 8),
        Expanded(child: _courtCard('outdoor', 'Outdoor')),
        const SizedBox(width: 8),
        Expanded(child: _courtCard('beach', 'Beach')),
      ],
    );
  }

  Widget _courtCard(String value, String label) {
    final selected = _courtType == value;
    return GestureDetector(
      onTap: () => setState(() => _courtType = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? _accent.withValues(alpha: 0.1)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _accent : AppColors.bgBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: selected ? _accent : AppColors.textMuted,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _numberInput({
    required TextEditingController controller,
    required String hint,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(2),
      ],
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(
          color: AppColors.textHint,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        filled: true,
        fillColor: AppColors.bgCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }

  Widget _textInput({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textHint, size: 20),
        filled: true,
        fillColor: AppColors.bgCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.bgBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

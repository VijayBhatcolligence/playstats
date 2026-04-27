import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

/// Shows the fixture generator panel as a bottom sheet
void showFixtureGeneratorPanel(BuildContext context, String tournamentId) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FixtureGeneratorPanel(tournamentId: tournamentId),
  );
}

class _FixtureGeneratorPanel extends ConsumerStatefulWidget {
  final String tournamentId;

  const _FixtureGeneratorPanel({required this.tournamentId});

  @override
  ConsumerState<_FixtureGeneratorPanel> createState() =>
      _FixtureGeneratorPanelState();
}

class _FixtureGeneratorPanelState
    extends ConsumerState<_FixtureGeneratorPanel> {
  String _mode = ''; // 'auto' or 'manual'
  String _selectedFormat = '';
  bool _isGenerating = false;
  List<Map<String, dynamic>>? _previewMatches;

  // Manual mode
  String? _team1Id;
  String? _team2Id;
  final _roundController = TextEditingController();
  final _matchNumberController = TextEditingController();
  final List<Map<String, dynamic>> _manualMatches = [];

  @override
  void dispose() {
    _roundController.dispose();
    _matchNumberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sportTheme = ref.watch(sportThemeProvider);
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.85,
      decoration: const BoxDecoration(
        color: AppColors.bgMain,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.bgBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _mode.isEmpty
                    ? 'Generate Fixtures'
                    : _mode == 'auto'
                        ? 'Auto Generate'
                        : 'Manual Create',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _mode.isEmpty
                  ? _buildModeSelection(sportTheme)
                  : _mode == 'auto'
                      ? _buildAutoMode(sportTheme)
                      : _buildManualMode(sportTheme),
            ),
          ),

          // Bottom actions
          if (_mode.isNotEmpty) _buildBottomActions(sportTheme),
        ],
      ),
    );
  }

  // ─── Mode Selection ─────────────────────────────────────────────────────
  Widget _buildModeSelection(dynamic sportTheme) {
    return Column(
      children: [
        Text(
          'How would you like to create matches?',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 24),
        _buildModeCard(
          icon: Icons.auto_fix_high_rounded,
          title: 'Auto Generate',
          subtitle: 'Automatically create fixture schedule based on format',
          sportTheme: sportTheme,
          onTap: () => setState(() => _mode = 'auto'),
        ),
        const SizedBox(height: 14),
        _buildModeCard(
          icon: Icons.edit_note_rounded,
          title: 'Manual Create',
          subtitle: 'Add matches one by one with custom pairings',
          sportTheme: sportTheme,
          onTap: () => setState(() => _mode = 'manual'),
        ),
      ],
    );
  }

  Widget _buildModeCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required dynamic sportTheme,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.bgBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: sportTheme.bgTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: sportTheme.primary, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AppColors.textDim, size: 22),
          ],
        ),
      ),
    );
  }

  // ─── Auto Mode ──────────────────────────────────────────────────────────
  Widget _buildAutoMode(dynamic sportTheme) {
    if (_previewMatches != null) {
      return _buildPreview(sportTheme);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose a format for your fixtures',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 20),
        _buildFormatCard(
          emoji: '\u{1F504}', // arrows
          title: 'League',
          subtitle: 'Every team plays every other team',
          value: 'league',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 10),
        _buildFormatCard(
          emoji: '\u{26A1}', // lightning
          title: 'Knockout',
          subtitle: 'Single elimination bracket',
          value: 'knockout',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 10),
        _buildFormatCard(
          emoji: '\u{1F504}\u{26A1}',
          title: 'League + Knockout',
          subtitle: 'Round robin stage then knockout',
          value: 'league_knockout',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 10),
        _buildFormatCard(
          emoji: '\u{1F465}\u{26A1}',
          title: 'Group + Knockout',
          subtitle: 'Group stage then knockout rounds',
          value: 'group_knockout',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildFormatCard({
    required String emoji,
    required String title,
    required String subtitle,
    required String value,
    required dynamic sportTheme,
  }) {
    final isSelected = _selectedFormat == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _selectedFormat = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? sportTheme.bgTint : AppColors.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? sportTheme.borderTint : AppColors.bgBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: isSelected
                          ? sportTheme.primary
                          : AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded,
                  color: sportTheme.primary, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.preview_rounded,
                color: sportTheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Preview (${_previewMatches!.length} matches)',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ..._previewMatches!.asMap().entries.map((entry) {
          final i = entry.key;
          final m = entry.value;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.bgBorder),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: Text(
                    '${i + 1}',
                    style: GoogleFonts.inter(
                      color: AppColors.textDim,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${m['team1_name'] ?? 'TBD'} vs ${m['team2_name'] ?? 'TBD'}',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (m['round'] != null)
                  Text(
                    m['round'] as String,
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 16),
      ],
    );
  }

  // ─── Manual Mode ────────────────────────────────────────────────────────
  Widget _buildManualMode(dynamic sportTheme) {
    final teamsAsync = ref.watch(tournamentTeamsProvider(widget.tournamentId));

    return teamsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(color: AppColors.textMuted),
        ),
      ),
      error: (_, __) => Center(
        child: Text(
          'Failed to load teams',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      data: (teams) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Team A dropdown
            _buildLabel('TEAM A'),
            const SizedBox(height: 8),
            _buildTeamDropdown(
              teams: teams,
              value: _team1Id,
              sportTheme: sportTheme,
              onChanged: (v) => setState(() => _team1Id = v),
              excludeId: _team2Id,
            ),
            const SizedBox(height: 16),

            // Team B dropdown
            _buildLabel('TEAM B'),
            const SizedBox(height: 8),
            _buildTeamDropdown(
              teams: teams,
              value: _team2Id,
              sportTheme: sportTheme,
              onChanged: (v) => setState(() => _team2Id = v),
              excludeId: _team1Id,
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('ROUND LABEL'),
                      const SizedBox(height: 8),
                      _buildInputField(
                        controller: _roundController,
                        hint: 'e.g. Quarter Final',
                        sportTheme: sportTheme,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('MATCH #'),
                      const SizedBox(height: 8),
                      _buildInputField(
                        controller: _matchNumberController,
                        hint: '1',
                        sportTheme: sportTheme,
                        keyboardType: TextInputType.number,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Add Match button
            GestureDetector(
              onTap: _team1Id != null && _team2Id != null
                  ? () {
                      final t1 =
                          teams.firstWhere((t) => t.id == _team1Id);
                      final t2 =
                          teams.firstWhere((t) => t.id == _team2Id);
                      setState(() {
                        _manualMatches.add({
                          'team1_id': _team1Id,
                          'team2_id': _team2Id,
                          'team1_name': t1.name,
                          'team2_name': t2.name,
                          'round': _roundController.text.trim().isNotEmpty
                              ? _roundController.text.trim()
                              : null,
                          'match_number':
                              int.tryParse(_matchNumberController.text) ??
                                  _manualMatches.length + 1,
                        });
                        _team1Id = null;
                        _team2Id = null;
                        _roundController.clear();
                        _matchNumberController.clear();
                      });
                    }
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _team1Id != null && _team2Id != null
                      ? sportTheme.bgTint
                      : AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _team1Id != null && _team2Id != null
                        ? sportTheme.borderTint
                        : AppColors.bgBorder,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_rounded,
                      color: _team1Id != null && _team2Id != null
                          ? sportTheme.primary
                          : AppColors.textDim,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Add Match',
                      style: GoogleFonts.inter(
                        color: _team1Id != null && _team2Id != null
                            ? sportTheme.primary
                            : AppColors.textDim,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Added matches list
            if (_manualMatches.isNotEmpty) ...[
              Text(
                'MATCHES ADDED (${_manualMatches.length})',
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 10),
              ..._manualMatches.asMap().entries.map((entry) {
                final i = entry.key;
                final m = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.bgBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${m['team1_name']} vs ${m['team2_name']}',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() => _manualMatches.removeAt(i));
                        },
                        child: Icon(Icons.close_rounded,
                            color: AppColors.liveRed, size: 18),
                      ),
                    ],
                  ),
                );
              }),
            ],
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _buildTeamDropdown({
    required List<TeamData> teams,
    required String? value,
    required dynamic sportTheme,
    required ValueChanged<String?> onChanged,
    String? excludeId,
  }) {
    final availableTeams =
        teams.where((t) => t.id != excludeId).toList();

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1.5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: Text(
            'Select team',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          dropdownColor: AppColors.bgCard,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              color: AppColors.textHint),
          items: availableTeams
              .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // ─── Bottom Actions ─────────────────────────────────────────────────────
  Widget _buildBottomActions(dynamic sportTheme) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.bgBorder)),
      ),
      child: Row(
        children: [
          // Back button
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (_previewMatches != null) {
                  setState(() => _previewMatches = null);
                } else {
                  setState(() {
                    _mode = '';
                    _selectedFormat = '';
                    _manualMatches.clear();
                  });
                }
              },
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.bgBorder, width: 1.5),
                ),
                child: Center(
                  child: Text(
                    'Back',
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Action button
          Expanded(
            child: GestureDetector(
              onTap: _canProceed ? _handleAction : null,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  gradient: _canProceed ? sportTheme.gradient : null,
                  color: _canProceed ? null : AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: _isGenerating
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF111111),
                          ),
                        )
                      : Text(
                          _actionLabel,
                          style: GoogleFonts.inter(
                            color: _canProceed
                                ? const Color(0xFF111111)
                                : AppColors.textDim,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _canProceed {
    if (_isGenerating) return false;
    if (_mode == 'auto') {
      return _previewMatches != null || _selectedFormat.isNotEmpty;
    }
    return _manualMatches.isNotEmpty;
  }

  String get _actionLabel {
    if (_mode == 'auto') {
      return _previewMatches != null ? 'Confirm' : 'Generate';
    }
    return 'Save All Matches';
  }

  Future<void> _handleAction() async {
    if (_mode == 'auto') {
      if (_previewMatches != null) {
        await _confirmAutoGenerate();
      } else {
        await _generateFixtures();
      }
    } else {
      await _saveManualMatches();
    }
  }

  Future<void> _generateFixtures() async {
    setState(() => _isGenerating = true);
    final api = VercelApiService();

    try {
      // Auto-generate directly (no preview API — just generate)
      final result = await api.post('/api/fixtures/generate', {
        'tournamentId': widget.tournamentId,
        'mode': 'auto',
        'format': _selectedFormat,
      });

      ref.invalidate(tournamentMatchesProvider(widget.tournamentId));
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${result['matchesCreated'] ?? 0} matches generated!'),
            backgroundColor: const Color(0xFF065f46),
          ),
        );
      }
      return;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate fixtures: $e'),
            backgroundColor: AppColors.liveRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _confirmAutoGenerate() async {
    setState(() => _isGenerating = true);
    final api = VercelApiService();

    try {
      await api.post('/api/fixtures/generate', {
        'tournamentId': widget.tournamentId,
        'format': _selectedFormat,
        'preview': false,
      });

      ref.invalidate(tournamentMatchesProvider(widget.tournamentId));
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fixtures generated!'),
            backgroundColor: Color(0xFF065f46),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to confirm fixtures: $e'),
            backgroundColor: AppColors.liveRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  Future<void> _saveManualMatches() async {
    if (_manualMatches.isEmpty) return;
    setState(() => _isGenerating = true);
    final api = VercelApiService();

    try {
      await api.post('/api/fixtures/generate', {
        'tournamentId': widget.tournamentId,
        'mode': 'manual',
        'matches': _manualMatches.map((match) => {
              'teamAId': match['team1_id'],
              'teamBId': match['team2_id'],
              'round': match['round'] ?? 'Round 1',
              'matchNumber': match['match_number'],
            }).toList(),
      });

      ref.invalidate(tournamentMatchesProvider(widget.tournamentId));
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_manualMatches.length} matches created!'),
            backgroundColor: const Color(0xFF065f46),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save matches: $e'),
            backgroundColor: AppColors.liveRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  // ─── Helper Widgets ─────────────────────────────────────────────────────
  Widget _buildLabel(String text) {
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

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required dynamic sportTheme,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(
          color: AppColors.textHint,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        filled: true,
        fillColor: AppColors.bgCard,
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
          borderSide: BorderSide(color: sportTheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

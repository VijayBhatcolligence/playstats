import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/features/scoring/providers/match_setup_providers.dart';
import 'package:playstats/features/scoring/widgets/toss_widget.dart';
import 'package:playstats/features/scoring/widgets/playing_xi_selector.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';

/// Full-page pre-match setup wizard screen.
///
/// Four steps: Match Config -> Toss -> Playing XI -> Umpires & Start.
/// On "Start Match", POSTs config and players via [VercelApiService],
/// then pops back (Agent 6 builds the ball-by-ball screen).
class PreMatchSetupScreen extends ConsumerStatefulWidget {
  final String matchId;
  final String tournamentId;
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;
  final String sportName;

  const PreMatchSetupScreen({
    super.key,
    required this.matchId,
    required this.tournamentId,
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
    required this.sportName,
  });

  @override
  ConsumerState<PreMatchSetupScreen> createState() =>
      _PreMatchSetupScreenState();
}

class _PreMatchSetupScreenState extends ConsumerState<PreMatchSetupScreen> {
  static const _totalSteps = 4;

  // Controllers for text fields
  final _oversController = TextEditingController(text: '20');
  final _groundController = TextEditingController();
  final _umpire1NameController = TextEditingController();
  final _umpire1PhoneController = TextEditingController();
  final _umpire2NameController = TextEditingController();
  final _umpire2PhoneController = TextEditingController();

  bool _submitting = false;
  String? _error;

  // Playing XI tab state
  int _playingXiTab = 0; // 0 = Team A, 1 = Team B

  SportTheme get _sportTheme =>
      SportTheme.fromSport(widget.sportName.toLowerCase());

  @override
  void dispose() {
    _oversController.dispose();
    _groundController.dispose();
    _umpire1NameController.dispose();
    _umpire1PhoneController.dispose();
    _umpire2NameController.dispose();
    _umpire2PhoneController.dispose();
    super.dispose();
  }

  int get _currentStep => ref.read(matchSetupStepProvider);
  MatchSetupState get _setup => ref.read(matchSetupProvider);

  void _goNext() {
    final step = _currentStep;
    if (!_validateStep(step)) return;
    if (step < _totalSteps - 1) {
      ref.read(matchSetupStepProvider.notifier).state = step + 1;
    }
  }

  void _goBack() {
    final step = _currentStep;
    if (step > 0) {
      ref.read(matchSetupStepProvider.notifier).state = step - 1;
    } else {
      Navigator.pop(context);
    }
  }

  bool _validateStep(int step) {
    switch (step) {
      case 0: // Config
        final overs = int.tryParse(_oversController.text);
        if (overs == null || overs < 1 || overs > 50) {
          _showSnack('Enter a valid number of overs (1-50)');
          return false;
        }
        // Update state
        ref.read(matchSetupProvider.notifier).state = _setup.copyWith(
          oversPerInnings: overs,
          groundType: _groundController.text.trim().isNotEmpty
              ? _groundController.text.trim()
              : null,
        );
        return true;

      case 1: // Toss
        if (_setup.tossWinnerTeamId == null) {
          _showSnack('Please select the toss winner');
          return false;
        }
        if (_setup.tossDecision == null) {
          _showSnack('Please select bat or bowl');
          return false;
        }
        return true;

      case 2: // Playing XI
        if (_setup.teamAPlayers.length < 2) {
          _showSnack('Select at least 2 players for ${widget.teamAName}');
          return false;
        }
        if (_setup.teamBPlayers.length < 2) {
          _showSnack('Select at least 2 players for ${widget.teamBName}');
          return false;
        }
        return true;

      case 3: // Umpires - optional, always valid
        ref.read(matchSetupProvider.notifier).state = _setup.copyWith(
          umpire1Name: _umpire1NameController.text.trim().isNotEmpty
              ? _umpire1NameController.text.trim()
              : null,
          umpire1Phone: _umpire1PhoneController.text.trim().isNotEmpty
              ? _umpire1PhoneController.text.trim()
              : null,
          umpire2Name: _umpire2NameController.text.trim().isNotEmpty
              ? _umpire2NameController.text.trim()
              : null,
          umpire2Phone: _umpire2PhoneController.text.trim().isNotEmpty
              ? _umpire2PhoneController.text.trim()
              : null,
        );
        return true;

      default:
        return true;
    }
  }

  Future<void> _startMatch() async {
    if (!_validateStep(3)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final api = VercelApiService();
      final setup = ref.read(matchSetupProvider);

      final configBody = setup.toConfigJson(
        matchId: widget.matchId,
        sportType: widget.sportName.toLowerCase(),
      );
      debugPrint('[SETUP] Config: $configBody');

      // 1. POST config
      final configResult = await api.post('/api/scoring', configBody);
      debugPrint('[SETUP] Config result: $configResult');

      // 2. POST players (only if any selected)
      final playersBody = setup.toPlayersJson(matchId: widget.matchId);
      final playersList = playersBody['players'] as List? ?? [];
      if (playersList.isNotEmpty) {
        debugPrint('[SETUP] Players: ${playersList.length}');
        final playersResult = await api.post('/api/scoring', playersBody);
        debugPrint('[SETUP] Players result: $playersResult');
      } else {
        debugPrint('[SETUP] No players selected, skipping');
      }

      if (!mounted) return;

      _showSnack('Match setup complete!', isError: false);
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('[SETUP] Error: $e');
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Failed to start match: $e';
      });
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

  @override
  Widget build(BuildContext context) {
    final step = ref.watch(matchSetupStepProvider);
    final accent = _sportTheme.primary;

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // ── AppBar ──
            _buildAppBar(accent),

            // ── Step indicator ──
            _buildStepIndicator(step, accent),

            const SizedBox(height: 8),

            // ── Step title ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _stepTitle(step),
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 4),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _stepSubtitle(step),
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── Step content ──
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _buildStepContent(step),
              ),
            ),

            // ── Error message ──
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  _error!,
                  style: GoogleFonts.inter(
                    color: AppColors.liveRed,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            // ── Bottom buttons ──
            _buildBottomButtons(step, accent),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // AppBar
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildAppBar(Color accent) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: _goBack,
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
              'Match Setup',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _sportTheme.label,
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Step Indicator
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildStepIndicator(int currentStep, Color accent) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(_totalSteps, (i) {
          final isDone = i < currentStep;
          final isActive = i == currentStep;

          return Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: isActive ? 24 : 10,
                height: 10,
                decoration: BoxDecoration(
                  color: isDone
                      ? accent
                      : isActive
                          ? accent
                          : AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              if (i < _totalSteps - 1) const SizedBox(width: 6),
            ],
          );
        }),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Step titles
  // ═══════════════════════════════════════════════════════════════════════════

  String _stepTitle(int step) {
    switch (step) {
      case 0:
        return 'Match Configuration';
      case 1:
        return 'Toss';
      case 2:
        return 'Playing XI';
      case 3:
        return 'Umpires & Review';
      default:
        return '';
    }
  }

  String _stepSubtitle(int step) {
    switch (step) {
      case 0:
        return 'Set up overs, ball type, and pitch details';
      case 1:
        return 'Flip the coin or manually select the toss winner';
      case 2:
        return 'Select players for both teams';
      case 3:
        return 'Add umpire details and review the match setup';
      default:
        return '';
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Step content
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildStepContent(int step) {
    switch (step) {
      case 0:
        return _buildConfigStep();
      case 1:
        return _buildTossStep();
      case 2:
        return _buildPlayingXiStep();
      case 3:
        return _buildUmpiresStep();
      default:
        return const SizedBox.shrink();
    }
  }

  // ─── Step 1: Match Config ────────────────────────────────────────────────

  Widget _buildConfigStep() {
    final accent = _sportTheme.primary;
    final setup = ref.watch(matchSetupProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Overs per innings
        _buildLabel('OVERS PER INNINGS'),
        const SizedBox(height: 8),
        TextField(
          controller: _oversController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            hintText: '20',
            suffixText: 'overs',
            suffixStyle: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Balls per over
        _buildLabel('BALLS PER OVER'),
        const SizedBox(height: 8),
        Row(
          children: [4, 5, 6, 8].map((val) {
            final isActive = setup.ballsPerOver == val;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () {
                  ref.read(matchSetupProvider.notifier).state =
                      setup.copyWith(ballsPerOver: val);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 52,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isActive
                        ? accent.withValues(alpha: 0.1)
                        : AppColors.bgCard,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive ? accent : AppColors.bgBorder,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '$val',
                      style: GoogleFonts.inter(
                        color: isActive ? accent : AppColors.textSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // Ball type
        _buildLabel('BALL TYPE'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildSelectionCard(
                label: 'Tennis Ball',
                icon: Icons.sports_tennis_rounded,
                isSelected: setup.ballType == 'tennis',
                accent: accent,
                onTap: () {
                  ref.read(matchSetupProvider.notifier).state =
                      setup.copyWith(ballType: 'tennis');
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildSelectionCard(
                label: 'Leather Ball',
                icon: Icons.sports_cricket_rounded,
                isSelected: setup.ballType == 'leather',
                accent: accent,
                onTap: () {
                  ref.read(matchSetupProvider.notifier).state =
                      setup.copyWith(ballType: 'leather');
                },
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // Pitch type
        _buildLabel('PITCH TYPE'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: ['Turf', 'Cement', 'Rough', 'Matting'].map((type) {
            final isSelected =
                setup.pitchType == type.toLowerCase();
            return GestureDetector(
              onTap: () {
                ref.read(matchSetupProvider.notifier).state =
                    setup.copyWith(pitchType: type.toLowerCase());
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? accent.withValues(alpha: 0.1)
                      : AppColors.bgCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? accent : AppColors.bgBorder,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Text(
                  type,
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // Ground type (optional)
        _buildLabel('GROUND / COURT (OPTIONAL)'),
        const SizedBox(height: 8),
        TextField(
          controller: _groundController,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'e.g. Main Ground, Ground A',
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 16),
      ],
    );
  }

  // ─── Step 2: Toss ────────────────────────────────────────────────────────

  Widget _buildTossStep() {
    final setup = ref.watch(matchSetupProvider);

    return TossWidget(
      teamAId: widget.teamAId,
      teamBId: widget.teamBId,
      teamAName: widget.teamAName,
      teamBName: widget.teamBName,
      sportTheme: _sportTheme,
      selectedWinnerId: setup.tossWinnerTeamId,
      tossDecision: setup.tossDecision,
      onWinnerSelected: (teamId) {
        ref.read(matchSetupProvider.notifier).state =
            setup.copyWith(tossWinnerTeamId: teamId);
      },
      onDecisionSelected: (decision) {
        ref.read(matchSetupProvider.notifier).state =
            setup.copyWith(tossDecision: decision);
      },
    );
  }

  // ─── Step 3: Playing XI ──────────────────────────────────────────────────

  Widget _buildPlayingXiStep() {
    final accent = _sportTheme.primary;
    final teamsAsync =
        ref.watch(tournamentTeamsProvider(widget.tournamentId));
    final setup = ref.watch(matchSetupProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Team tabs
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _playingXiTab = 0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _playingXiTab == 0
                        ? accent.withValues(alpha: 0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _playingXiTab == 0
                          ? accent
                          : AppColors.bgBorder,
                      width: _playingXiTab == 0 ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.teamAName,
                      style: GoogleFonts.inter(
                        color: _playingXiTab == 0
                            ? accent
                            : AppColors.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _playingXiTab = 1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _playingXiTab == 1
                        ? accent.withValues(alpha: 0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _playingXiTab == 1
                          ? accent
                          : AppColors.bgBorder,
                      width: _playingXiTab == 1 ? 2 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.teamBName,
                      style: GoogleFonts.inter(
                        color: _playingXiTab == 1
                            ? accent
                            : AppColors.textMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Player list
        teamsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.textMuted),
            ),
          ),
          error: (_, _) => Center(
            child: Text(
              'Failed to load teams',
              style: GoogleFonts.inter(
                color: AppColors.liveRed,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          data: (teams) {
            // Find team A and team B data
            final teamAData = teams
                .where((t) => t.id == widget.teamAId)
                .toList();
            final teamBData = teams
                .where((t) => t.id == widget.teamBId)
                .toList();

            final teamA =
                teamAData.isNotEmpty ? teamAData.first : null;
            final teamB =
                teamBData.isNotEmpty ? teamBData.first : null;

            if (_playingXiTab == 0) {
              return PlayingXiSelector(
                key: ValueKey('xi_${widget.teamAId}'),
                teamId: widget.teamAId,
                teamName: widget.teamAName,
                availablePlayers: teamA?.players ?? [],
                initialSelection: setup.teamAPlayers,
                sportTheme: _sportTheme,
                onChanged: (selected) {
                  ref.read(matchSetupProvider.notifier).state =
                      setup.copyWith(teamAPlayers: selected);
                },
              );
            } else {
              return PlayingXiSelector(
                key: ValueKey('xi_${widget.teamBId}'),
                teamId: widget.teamBId,
                teamName: widget.teamBName,
                availablePlayers: teamB?.players ?? [],
                initialSelection: setup.teamBPlayers,
                sportTheme: _sportTheme,
                onChanged: (selected) {
                  ref.read(matchSetupProvider.notifier).state =
                      setup.copyWith(teamBPlayers: selected);
                },
              );
            }
          },
        ),
      ],
    );
  }

  // ─── Step 4: Umpires & Start ─────────────────────────────────────────────

  Widget _buildUmpiresStep() {
    final accent = _sportTheme.primary;
    final setup = ref.watch(matchSetupProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Umpire 1
        _buildLabel('UMPIRE 1 (OPTIONAL)'),
        const SizedBox(height: 8),
        TextField(
          controller: _umpire1NameController,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Name',
            prefixIcon: const Icon(Icons.person_outline_rounded,
                color: AppColors.textDim, size: 20),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _umpire1PhoneController,
          keyboardType: TextInputType.phone,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Phone number',
            prefixIcon: const Icon(Icons.phone_outlined,
                color: AppColors.textDim, size: 20),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // Umpire 2
        _buildLabel('UMPIRE 2 (OPTIONAL)'),
        const SizedBox(height: 8),
        TextField(
          controller: _umpire2NameController,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Name',
            prefixIcon: const Icon(Icons.person_outline_rounded,
                color: AppColors.textDim, size: 20),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _umpire2PhoneController,
          keyboardType: TextInputType.phone,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Phone number',
            prefixIcon: const Icon(Icons.phone_outlined,
                color: AppColors.textDim, size: 20),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
          ),
        ),

        const SizedBox(height: 28),

        // ── Summary card ──
        _buildLabel('MATCH SUMMARY'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.bgBorder, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryRow(
                icon: Icons.sports_cricket_rounded,
                label: 'Format',
                value: '${setup.oversPerInnings} overs, ${setup.ballsPerOver} balls/over',
              ),
              const SizedBox(height: 10),
              if (setup.ballType != null)
                _buildSummaryRow(
                  icon: Icons.sports_baseball_rounded,
                  label: 'Ball',
                  value: setup.ballType == 'tennis'
                      ? 'Tennis Ball'
                      : 'Leather Ball',
                ),
              if (setup.ballType != null) const SizedBox(height: 10),
              if (setup.pitchType != null)
                _buildSummaryRow(
                  icon: Icons.grass_rounded,
                  label: 'Pitch',
                  value: setup.pitchType![0].toUpperCase() +
                      setup.pitchType!.substring(1),
                ),
              if (setup.pitchType != null) const SizedBox(height: 10),
              _buildSummaryRow(
                icon: Icons.swap_horiz_rounded,
                label: 'Toss',
                value: setup.tossWinnerTeamId != null
                    ? '${setup.tossWinnerTeamId == widget.teamAId ? widget.teamAName : widget.teamBName} chose to ${setup.tossDecision ?? '...'}'
                    : 'Not decided',
              ),
              const SizedBox(height: 10),
              _buildSummaryRow(
                icon: Icons.group_rounded,
                label: widget.teamAName,
                value: '${setup.teamAPlayers.length} players',
              ),
              const SizedBox(height: 10),
              _buildSummaryRow(
                icon: Icons.group_rounded,
                label: widget.teamBName,
                value: '${setup.teamBPlayers.length} players',
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Bottom buttons
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildBottomButtons(int step, Color accent) {
    final isLastStep = step == _totalSteps - 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.bgBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Back button
          if (step > 0)
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: _goBack,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.bgBorder, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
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

          if (step > 0) const SizedBox(width: 12),

          // Next / Start Match button
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 50,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _sportTheme.gradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ElevatedButton(
                  onPressed: _submitting
                      ? null
                      : isLastStep
                          ? _startMatch
                          : _goNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    disabledBackgroundColor: Colors.transparent,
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
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (isLastStep)
                              const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 22),
                            if (isLastStep) const SizedBox(width: 6),
                            Text(
                              isLastStep ? 'Start Match' : 'Next',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (!isLastStep) const SizedBox(width: 4),
                            if (!isLastStep)
                              const Icon(Icons.arrow_forward_rounded,
                                  color: Colors.white, size: 20),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // Shared helper widgets
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: const Color(0xFF6b7280),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
      ),
    );
  }

  Widget _buildSelectionCard({
    required String label,
    required IconData icon,
    required bool isSelected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.1)
              : const Color(0xFF1a2235),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? accent : const Color(0xFF1f2937),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? accent : AppColors.textMuted,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textDim, size: 18),
        const SizedBox(width: 10),
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              color: AppColors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

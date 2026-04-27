import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/features/matches/screens/match_detail_screen.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

/// Shows the slide-up create panel as a bottom sheet
void showCreatePanel(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CreatePanelSheet(),
  );
}

class _CreatePanelSheet extends ConsumerStatefulWidget {
  const _CreatePanelSheet();

  @override
  ConsumerState<_CreatePanelSheet> createState() => _CreatePanelSheetState();
}

class _CreatePanelSheetState extends ConsumerState<_CreatePanelSheet> {
  int _currentStep = 0; // 0 = type, 1 = details, 2 = sport settings
  String? _selectedType; // 'quick_match' or 'tournament'
  bool _isSubmitting = false;

  // Step 2 Tournament controllers
  final _tournamentNameController = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;
  final _venueNameController = TextEditingController();
  final _locationCityController = TextEditingController();
  // Organizer
  final _organizerNameController = TextEditingController();
  final _organizerPhoneController = TextEditingController();
  // Teams section
  String _category = 'Open';
  final _maxTeamsController = TextEditingController(text: '8');
  final _minPlayersController = TextEditingController(text: '11');
  final _maxPlayersController = TextEditingController(text: '15');

  // Step 2 Quick Match controllers
  final _teamAController = TextEditingController();
  final _teamBController = TextEditingController();
  DateTime? _matchDate;
  TimeOfDay? _matchTime;
  final _matchVenueController = TextEditingController();
  final _matchCityController = TextEditingController();

  // Step 3: Cricket settings
  String _ballType = 'Tennis';
  String _cricketFormat = 'T20';
  String _pitchType = 'Turf';
  int _overs = 20;

  // Step 3: Volleyball settings
  String _vbSetsFormat = 'Best of 3';
  String _vbCourtType = 'Indoor';
  int _pointsPerSet = 25;

  // Step 3: Badminton settings
  String _bdMatchType = 'Singles';
  String _bdCourtType = 'Indoor';
  String _shuttlecockType = 'Feather';
  String _bdGamesFormat = 'Best of 3';
  int _bdPointsPerGame = 21;

  static const _categories = [
    'Open',
    'Corporate',
    'Community',
    'School',
    'College',
    'University',
    'Series',
    'Other',
  ];

  @override
  void dispose() {
    _tournamentNameController.dispose();
    _venueNameController.dispose();
    _locationCityController.dispose();
    _organizerNameController.dispose();
    _organizerPhoneController.dispose();
    _maxTeamsController.dispose();
    _minPlayersController.dispose();
    _maxPlayersController.dispose();
    _teamAController.dispose();
    _teamBController.dispose();
    _matchVenueController.dispose();
    _matchCityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sportTheme = ref.watch(sportThemeProvider);
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.88,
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
          // Drag pill
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.bgBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          // Step dots
          _buildStepDots(sportTheme),
          const SizedBox(height: 20),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _buildStepContent(sportTheme),
            ),
          ),
          // Bottom buttons
          _buildBottomButtons(sportTheme),
        ],
      ),
    );
  }

  // ─── Step Dots ──────────────────────────────────────────────────────────
  Widget _buildStepDots(dynamic sportTheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        final isDone = i < _currentStep;
        final isActive = i == _currentStep;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: isActive ? 22 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive
                ? sportTheme.primary
                : isDone
                    ? sportTheme.primary.withValues(alpha: 0.4)
                    : AppColors.bgBorder,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  Widget _buildStepContent(dynamic sportTheme) {
    switch (_currentStep) {
      case 0:
        return _buildStep1TypeSelection(sportTheme);
      case 1:
        return _selectedType == 'tournament'
            ? _buildStep2Tournament(sportTheme)
            : _buildStep2QuickMatch(sportTheme);
      case 2:
        return _buildStep3SportSettings(sportTheme);
      default:
        return const SizedBox.shrink();
    }
  }

  // ─── STEP 1: Choose Type ────────────────────────────────────────────────
  Widget _buildStep1TypeSelection(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What do you want to create?',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Choose how you want to get started',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: _TypeCard(
                icon: Icons.flash_on_rounded,
                title: 'Quick Match',
                subtitle: 'Start a match right away',
                isSelected: _selectedType == 'quick_match',
                sportTheme: sportTheme,
                onTap: () => setState(() => _selectedType = 'quick_match'),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _TypeCard(
                icon: Icons.emoji_events_rounded,
                title: 'Tournament',
                subtitle: 'Organize a full tournament',
                isSelected: _selectedType == 'tournament',
                sportTheme: sportTheme,
                onTap: () => setState(() => _selectedType = 'tournament'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─── STEP 2 (Tournament): All fields ───────────────────────────────────
  Widget _buildStep2Tournament(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tournament Details',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 24),

        // Tournament Name
        _buildLabel('TOURNAMENT NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _tournamentNameController,
          hint: 'e.g. Weekend Premier League',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),

        // Start Date / End Date
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('START DATE'),
                  const SizedBox(height: 8),
                  _buildDatePicker(
                    value: _startDate,
                    hint: 'Select date',
                    sportTheme: sportTheme,
                    onPick: (d) => setState(() => _startDate = d),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('END DATE'),
                  const SizedBox(height: 8),
                  _buildDatePicker(
                    value: _endDate,
                    hint: 'Select date',
                    sportTheme: sportTheme,
                    onPick: (d) => setState(() => _endDate = d),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Venue Name / Location City
        _buildLabel('VENUE NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _venueNameController,
          hint: 'e.g. City Sports Ground',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 16),
        _buildLabel('LOCATION / CITY'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _locationCityController,
          hint: 'e.g. Kathmandu',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 28),

        // ── Organizer Section ──
        _buildSectionHeader('ORGANIZER'),
        const SizedBox(height: 14),
        _buildLabel('ORGANIZER NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _organizerNameController,
          hint: 'Your name or club name',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 16),
        _buildLabel('PHONE'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _organizerPhoneController,
          hint: 'Contact number',
          sportTheme: sportTheme,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 28),

        // ── Teams Section ──
        _buildSectionHeader('TEAMS'),
        const SizedBox(height: 14),
        _buildLabel('CATEGORY'),
        const SizedBox(height: 8),
        _buildDropdown(
          value: _category,
          items: _categories,
          sportTheme: sportTheme,
          onChanged: (v) => setState(() => _category = v!),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('MAX TEAMS'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _maxTeamsController,
                    hint: '8',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('MIN PLAYERS'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _minPlayersController,
                    hint: '11',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('MAX PLAYERS'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _maxPlayersController,
                    hint: '15',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),

        // ── Rules & Regulations Section ──
        _buildSectionHeader('RULES & REGULATIONS'),
        const SizedBox(height: 14),
        _buildFileUploadPlaceholder(sportTheme),
        const SizedBox(height: 32),
      ],
    );
  }

  // ─── STEP 2 (Quick Match) ──────────────────────────────────────────────
  Widget _buildStep2QuickMatch(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Match Details',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 24),

        _buildLabel('TEAM A NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _teamAController,
          hint: 'e.g. Warriors XI',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),

        _buildLabel('TEAM B NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _teamBController,
          hint: 'e.g. Thunder CC',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('MATCH DATE'),
                  const SizedBox(height: 8),
                  _buildDatePicker(
                    value: _matchDate,
                    hint: 'Select date',
                    sportTheme: sportTheme,
                    onPick: (d) => setState(() => _matchDate = d),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('START TIME'),
                  const SizedBox(height: 8),
                  _buildTimePicker(
                    value: _matchTime,
                    hint: 'Select time',
                    sportTheme: sportTheme,
                    onPick: (t) => setState(() => _matchTime = t),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        _buildLabel('VENUE NAME'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _matchVenueController,
          hint: 'e.g. City Sports Ground',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 16),

        _buildLabel('CITY'),
        const SizedBox(height: 8),
        _buildInput(
          controller: _matchCityController,
          hint: 'e.g. Kathmandu',
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  // ─── STEP 3: Sport-specific Settings ───────────────────────────────────
  Widget _buildStep3SportSettings(dynamic sportTheme) {
    final sport = ref.watch(sportProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Sport Settings',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Configure ${sportTheme.label}-specific options',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 24),
        if (sport == 'cricket') _buildCricketSettings(sportTheme),
        if (sport == 'volleyball') _buildVolleyballSettings(sportTheme),
        if (sport == 'badminton') _buildBadmintonSettings(sportTheme),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildCricketSettings(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('BALL TYPE'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Tennis', 'Leather'],
          selected: _ballType,
          onSelect: (v) => setState(() => _ballType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('MATCH FORMAT'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['T20', 'Limited Overs', 'Box Cricket', 'Test'],
          selected: _cricketFormat,
          onSelect: (v) => setState(() => _cricketFormat = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('PITCH TYPE'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Turf', 'Cement', 'Rough', 'Matting'],
          selected: _pitchType,
          onSelect: (v) => setState(() => _pitchType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('OVERS'),
        const SizedBox(height: 8),
        _buildCounterRow(
          value: _overs,
          min: 1,
          max: 50,
          onChanged: (v) => setState(() => _overs = v),
        ),
      ],
    );
  }

  Widget _buildVolleyballSettings(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('SETS FORMAT'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Best of 3', 'Best of 5'],
          selected: _vbSetsFormat,
          onSelect: (v) => setState(() => _vbSetsFormat = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('COURT TYPE'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Indoor', 'Outdoor', 'Beach'],
          selected: _vbCourtType,
          onSelect: (v) => setState(() => _vbCourtType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('POINTS PER SET'),
        const SizedBox(height: 8),
        _buildCounterRow(
          value: _pointsPerSet,
          min: 15,
          max: 30,
          onChanged: (v) => setState(() => _pointsPerSet = v),
        ),
      ],
    );
  }

  Widget _buildBadmintonSettings(dynamic sportTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('MATCH TYPE'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Singles', 'Doubles', 'Mixed'],
          selected: _bdMatchType,
          onSelect: (v) => setState(() => _bdMatchType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('COURT TYPE'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Indoor', 'Outdoor'],
          selected: _bdCourtType,
          onSelect: (v) => setState(() => _bdCourtType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('SHUTTLECOCK'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Feather', 'Nylon'],
          selected: _shuttlecockType,
          onSelect: (v) => setState(() => _shuttlecockType = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('GAMES FORMAT'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['Best of 3', 'Best of 5', 'Single'],
          selected: _bdGamesFormat,
          onSelect: (v) => setState(() => _bdGamesFormat = v),
          sportTheme: sportTheme,
        ),
        const SizedBox(height: 20),
        _buildLabel('POINTS PER GAME'),
        const SizedBox(height: 8),
        _buildChipRow(
          options: ['21', '15', '11'],
          selected: '$_bdPointsPerGame',
          onSelect: (v) => setState(() => _bdPointsPerGame = int.parse(v)),
          sportTheme: sportTheme,
        ),
      ],
    );
  }

  // ─── Submit ─────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final sport = ref.read(sportProvider);
    final sportId = SportIds.fromSport(sport);
    final api = VercelApiService();

    try {
      final Map<String, dynamic> sportSettings = _buildSportSettings(sport);
      final Map<String, dynamic> body;

      if (_selectedType == 'tournament') {
        body = {
          'name': _tournamentNameController.text.trim(),
          'sportId': sportId,
          'format': 'league', // default format, user picks later in fixture generation
          'isPublic': true,
          'startDate': _startDate?.toIso8601String().split('T').first,
          'endDate': _endDate?.toIso8601String().split('T').first,
          'metadata': {
            'venue': _venueNameController.text.trim(),
            'city': _locationCityController.text.trim(),
            'organizerName': _organizerNameController.text.trim(),
            'organizerPhone': _organizerPhoneController.text.trim(),
            'category': _category,
            'maxTeams': int.tryParse(_maxTeamsController.text) ?? 8,
            'minPlayers': int.tryParse(_minPlayersController.text) ?? 11,
            'maxPlayers': int.tryParse(_maxPlayersController.text) ?? 15,
            'sportSettings': sportSettings,
          },
        };

        await api.post('/api/tournaments/create', body);

        // Refresh tournaments list
        ref.invalidate(tournamentsProvider);

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tournament created!'),
              backgroundColor: Color(0xFF065f46),
            ),
          );
        }
      } else {
        // Quick match: call scoring API to create tournament + 2 teams + 1 match
        body = {
          'action': 'quick-match',
          'sportId': sportId,
          'teamAName': _teamAController.text.trim(),
          'teamBName': _teamBController.text.trim(),
          'metadata': {
            'venue': _matchVenueController.text.trim(),
            'city': _matchCityController.text.trim(),
            'startTime': _matchTime != null
                ? '${_matchTime!.hour.toString().padLeft(2, '0')}:${_matchTime!.minute.toString().padLeft(2, '0')}'
                : null,
            'sportSettings': sportSettings,
          },
        };

        final response = await api.post('/api/scoring', body);
        final matchId = response['matchId'] as String;

        // Refresh tournaments & matches lists
        ref.invalidate(tournamentsProvider);

        if (mounted) {
          Navigator.pop(context); // Close the create panel
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MatchDetailScreen(matchId: matchId),
            ),
          );
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Match created! Tap "Enter Score" to start scoring.'),
              backgroundColor: Color(0xFF065f46),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create: $e'),
            backgroundColor: AppColors.liveRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Map<String, dynamic> _buildSportSettings(String sport) {
    switch (sport) {
      case 'cricket':
        return {
          'ball_type': _ballType,
          'format': _cricketFormat,
          'pitch_type': _pitchType,
          'overs': _overs,
        };
      case 'volleyball':
        return {
          'sets_format': _vbSetsFormat,
          'court_type': _vbCourtType,
          'points_per_set': _pointsPerSet,
        };
      case 'badminton':
        return {
          'match_type': _bdMatchType,
          'court_type': _bdCourtType,
          'shuttlecock': _shuttlecockType,
          'games_format': _bdGamesFormat,
          'points_per_game': _bdPointsPerGame,
        };
      default:
        return {};
    }
  }

  // ─── Bottom Buttons ─────────────────────────────────────────────────────
  Widget _buildBottomButtons(dynamic sportTheme) {
    final isLastStep = _currentStep == 2;
    final canContinue = _currentStep == 0
        ? _selectedType != null
        : _currentStep == 1
            ? _selectedType == 'tournament'
                ? _tournamentNameController.text.trim().isNotEmpty
                : _teamAController.text.trim().isNotEmpty &&
                    _teamBController.text.trim().isNotEmpty
            : true;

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
          if (_currentStep > 0)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _currentStep--),
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.transparent,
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
          if (_currentStep > 0) const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: canContinue && !_isSubmitting
                  ? () {
                      if (isLastStep) {
                        _submit();
                      } else {
                        setState(() => _currentStep++);
                      }
                    }
                  : null,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  gradient: canContinue && !_isSubmitting
                      ? sportTheme.gradient
                      : null,
                  color: canContinue && !_isSubmitting
                      ? null
                      : AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF111111),
                          ),
                        )
                      : Text(
                          isLastStep ? 'Create' : 'Continue',
                          style: GoogleFonts.inter(
                            color: canContinue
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

  // ─── Shared Helper Widgets ──────────────────────────────────────────────

  Widget _buildSectionHeader(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: const Color(0xFF3b82f6),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
      ),
    );
  }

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

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required dynamic sportTheme,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: (_) => setState(() {}),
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

  Widget _buildDatePicker({
    required DateTime? value,
    required String hint,
    required dynamic sportTheme,
    required ValueChanged<DateTime> onPick,
  }) {
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          builder: (context, child) {
            return Theme(
              data: ThemeData.dark().copyWith(
                colorScheme: ColorScheme.dark(primary: sportTheme.primary),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) onPick(picked);
      },
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.bgBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value != null
                    ? DateFormat('MMM dd, yyyy').format(value)
                    : hint,
                style: GoogleFonts.inter(
                  color:
                      value != null ? AppColors.textPrimary : AppColors.textHint,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.calendar_today_outlined,
              color: AppColors.textHint,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimePicker({
    required TimeOfDay? value,
    required String hint,
    required dynamic sportTheme,
    required ValueChanged<TimeOfDay> onPick,
  }) {
    return GestureDetector(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: value ?? TimeOfDay.now(),
          builder: (context, child) {
            return Theme(
              data: ThemeData.dark().copyWith(
                colorScheme: ColorScheme.dark(primary: sportTheme.primary),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) onPick(picked);
      },
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.bgBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value != null ? value.format(context) : hint,
                style: GoogleFonts.inter(
                  color:
                      value != null ? AppColors.textPrimary : AppColors.textHint,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.access_time_outlined,
              color: AppColors.textHint,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required dynamic sportTheme,
    required ValueChanged<String?> onChanged,
  }) {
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
          dropdownColor: AppColors.bgCard,
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textHint,
          ),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildChipRow({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelect,
    required dynamic sportTheme,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isActive = option == selected;
        return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onSelect(option);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: isActive
                ? sportTheme.pillActiveDecoration
                : BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.bgBorder),
                  ),
            child: Text(
              option,
              style: GoogleFonts.inter(
                color: isActive ? sportTheme.primary : AppColors.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCounterRow({
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        _buildCounterButton(
          icon: Icons.remove,
          onTap: () {
            if (value > min) onChanged(value - 1);
          },
        ),
        const SizedBox(width: 16),
        Text(
          '$value',
          style: GoogleFonts.inter(
            color: AppColors.textPrimary,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 16),
        _buildCounterButton(
          icon: Icons.add,
          onTap: () {
            if (value < max) onChanged(value + 1);
          },
        ),
      ],
    );
  }

  Widget _buildCounterButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.bgBorder),
        ),
        child: Icon(icon, color: AppColors.textSecondary, size: 20),
      ),
    );
  }

  Widget _buildFileUploadPlaceholder(dynamic sportTheme) {
    return GestureDetector(
      onTap: () {
        // TODO: Implement file picker
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File upload coming soon')),
        );
      },
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.bgBorder,
            width: 1.5,
            // Dashed border approximation — use double border
          ),
        ),
        child: CustomPaint(
          painter: _DashedBorderPainter(color: AppColors.bgBorder),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  color: AppColors.textHint,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  'Upload rules document',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'PDF, DOC, or image',
                  style: GoogleFonts.inter(
                    color: AppColors.textDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Type Card Widget ───────────────────────────────────────────────────────
class _TypeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isSelected;
  final dynamic sportTheme;
  final VoidCallback onTap;

  const _TypeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.sportTheme,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected ? sportTheme.bgTint : AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? sportTheme.borderTint : AppColors.bgBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isSelected
                    ? sportTheme.primary.withValues(alpha: 0.15)
                    : AppColors.bgBorder,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected ? sportTheme.primary : AppColors.textMuted,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: GoogleFonts.inter(
                color:
                    isSelected ? sportTheme.primary : AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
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
    );
  }
}

// ─── Dashed Border Painter ──────────────────────────────────────────────────
class _DashedBorderPainter extends CustomPainter {
  final Color color;

  _DashedBorderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    const dashWidth = 8.0;
    const dashSpace = 5.0;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      const Radius.circular(12),
    );

    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics();

    for (final metric in metrics) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dashWidth).clamp(0, metric.length).toDouble();
        canvas.drawPath(
          metric.extractPath(distance, end),
          paint,
        );
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

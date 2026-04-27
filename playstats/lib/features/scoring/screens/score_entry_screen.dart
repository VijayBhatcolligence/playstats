import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/match_player.dart';
import 'package:playstats/features/scoring/screens/pre_match_setup_screen.dart';
import 'package:playstats/features/scoring/screens/ball_by_ball_screen.dart';
import 'package:playstats/features/scoring/screens/volleyball_setup_screen.dart';
import 'package:playstats/features/scoring/screens/volleyball_scoring_screen.dart';
import 'package:playstats/features/scoring/screens/badminton_setup_screen.dart';
import 'package:playstats/features/scoring/screens/badminton_scoring_screen.dart';
import 'package:playstats/features/scoring/screens/basic_score_entry_screen.dart';

// ─── GraphQL Queries ───────────────────────────────────────────────────────

const _getMatchConfigQuery = r'''
query GetMatchConfig($matchId: uuid!) {
  match_config(where: { match_id: { _eq: $matchId } }, limit: 1) {
    id
    match_id
    sport_type
    overs_per_innings
    balls_per_over
    ball_type
    pitch_type
    toss_winner_team_id
    toss_decision
    sets_to_win
    points_per_set
    final_set_points
    games_to_win
    points_per_game
    match_type
    shuttlecock_type
    court_type
    umpire_1_name
    umpire_1_phone
    umpire_2_name
    umpire_2_phone
  }
}
''';

const _getMatchPlayersQuery = r'''
query GetMatchPlayers($matchId: uuid!) {
  match_players(
    where: { match_id: { _eq: $matchId } }
    order_by: { batting_order: asc_nulls_last }
  ) {
    id
    match_id
    team_id
    player_id
    batting_order
    is_keeper
    is_captain
    role
    player {
      id
      name
    }
  }
}
''';

const _getTournamentPlayersQuery = r'''
query GetTournamentPlayers($teamAId: uuid!, $teamBId: uuid!) {
  teamA: teams_by_pk(id: $teamAId) {
    id name
    players(order_by: { created_at: asc }) {
      id name jersey_number user_id
    }
  }
  teamB: teams_by_pk(id: $teamBId) {
    id name
    players(order_by: { created_at: asc }) {
      id name jersey_number user_id
    }
  }
}
''';

/// Score Entry Router Screen.
///
/// This is the single entry point for all scoring flows. On load it checks
/// whether a [MatchConfig] already exists for this match:
///
/// - **Config exists** -> navigate directly to the sport-specific scoring screen
///   (BallByBall for cricket, VolleyballScoring, BadmintonScoring).
/// - **No config** -> navigate to the sport-specific setup screen
///   (PreMatchSetup for cricket, VolleyballSetup, BadmintonSetup).
///
/// After setup completes, the router navigates forward to the scoring screen.
class ScoreEntryScreen extends ConsumerStatefulWidget {
  final String matchId;
  final String sportName; // 'Cricket', 'Volleyball', 'Badminton' (or lowercase)
  final String tournamentId;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;
  final int? matchNumber;

  // Legacy params for backward compatibility with old basic scoring
  final String? tournamentName;
  final String? round;
  final String? matchStatus;

  const ScoreEntryScreen({
    super.key,
    required this.matchId,
    required this.sportName,
    required this.tournamentId,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    this.matchNumber,
    this.tournamentName,
    this.round,
    this.matchStatus,
  });

  @override
  ConsumerState<ScoreEntryScreen> createState() => _ScoreEntryScreenState();
}

class _ScoreEntryScreenState extends ConsumerState<ScoreEntryScreen> {
  bool _loading = true;
  String? _error;

  String get _sport => widget.sportName.toLowerCase();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _routeToScreen());
  }

  Future<void> _routeToScreen() async {
    try {
      final data = await GraphQLService.query(
        _getMatchConfigQuery,
        variables: {'matchId': widget.matchId},
      );

      final configs = data['match_config'] as List? ?? [];

      if (!mounted) return;

      if (configs.isNotEmpty) {
        // Config exists — navigate to scoring screen
        final config =
            MatchConfig.fromJson(configs[0] as Map<String, dynamic>);
        await _navigateToScoringScreen(config);
      } else {
        // No config — navigate to setup screen
        await _navigateToSetupScreen();
      }
    } on GraphQLException catch (e) {
      if (!mounted) return;
      // If network error, try to fall back to basic scoring
      if (e.message.contains('Failed') || e.message.contains('SocketException')) {
        setState(() {
          _loading = false;
          _error = 'Setup requires internet connection. Please check your network and try again.';
        });
      } else {
        setState(() {
          _loading = false;
          _error = 'Failed to check match config: ${e.message}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Setup requires internet connection. Please check your network and try again.';
      });
    }
  }

  Future<void> _navigateToScoringScreen(MatchConfig config) async {
    switch (_sport) {
      case 'cricket':
        await _navigateToCricketScoring(config);
        break;
      case 'volleyball':
        _replaceSelf(
          VolleyballScoringScreen(
            matchId: widget.matchId,
            matchConfig: config,
            teamAId: widget.teamAId,
            teamAName: widget.teamAName,
            teamBId: widget.teamBId,
            teamBName: widget.teamBName,
          ),
        );
        break;
      case 'badminton':
        // For badminton, we need to determine the initial server
        // Default to team A if we can't determine from config
        _replaceSelf(
          BadmintonScoringScreen(
            matchId: widget.matchId,
            matchConfig: config,
            teamAId: widget.teamAId,
            teamAName: widget.teamAName,
            teamBId: widget.teamBId,
            teamBName: widget.teamBName,
            initialServerId: widget.teamAId,
          ),
        );
        break;
      default:
        // Unsupported sport — fall back to basic scoring
        _navigateToBasicScoring();
    }
  }

  Future<void> _navigateToCricketScoring(MatchConfig config) async {
    // Cricket scoring needs players — fetch match_players first, fall back to tournament roster
    try {
      // 1. Try match_players (set during pre-match setup)
      final data = await GraphQLService.query(
        _getMatchPlayersQuery,
        variables: {'matchId': widget.matchId},
      );

      if (!mounted) return;

      final playersRaw = data['match_players'] as List? ?? [];
      List<MatchPlayer> teamAPlayers;
      List<MatchPlayer> teamBPlayers;

      if (playersRaw.isNotEmpty) {
        final players = playersRaw.map((p) {
          final raw = p as Map<String, dynamic>;
          final playerData = raw['player'] as Map<String, dynamic>?;
          return MatchPlayer(
            id: raw['id'] as String,
            matchId: raw['match_id'] as String,
            teamId: raw['team_id'] as String,
            playerId: raw['player_id'] as String,
            battingOrder: raw['batting_order'] as int?,
            isKeeper: (raw['is_keeper'] as bool?) ?? false,
            isCaptain: (raw['is_captain'] as bool?) ?? false,
            role: raw['role'] as String?,
            playerName: playerData?['name'] as String?,
          );
        }).toList();

        teamAPlayers = players.where((p) => p.teamId == widget.teamAId).toList();
        teamBPlayers = players.where((p) => p.teamId == widget.teamBId).toList();
      } else {
        // 2. Fall back to tournament roster (players table)
        debugPrint('[SCORE-ENTRY] No match_players, falling back to tournament roster');
        final rosterData = await GraphQLService.query(
          _getTournamentPlayersQuery,
          variables: {'teamAId': widget.teamAId, 'teamBId': widget.teamBId},
        );

        if (!mounted) return;

        final teamARaw = rosterData['teamA'] as Map<String, dynamic>?;
        final teamBRaw = rosterData['teamB'] as Map<String, dynamic>?;
        final teamAPlayersList = (teamARaw?['players'] as List?) ?? [];
        final teamBPlayersList = (teamBRaw?['players'] as List?) ?? [];

        teamAPlayers = teamAPlayersList.map((p) {
          final raw = p as Map<String, dynamic>;
          return MatchPlayer(
            id: raw['id'] as String,
            matchId: widget.matchId,
            teamId: widget.teamAId,
            playerId: raw['id'] as String,
            playerName: raw['name'] as String?,
            battingOrder: raw['jersey_number'] as int?,
          );
        }).toList();

        teamBPlayers = teamBPlayersList.map((p) {
          final raw = p as Map<String, dynamic>;
          return MatchPlayer(
            id: raw['id'] as String,
            matchId: widget.matchId,
            teamId: widget.teamBId,
            playerId: raw['id'] as String,
            playerName: raw['name'] as String?,
            battingOrder: raw['jersey_number'] as int?,
          );
        }).toList();
      }

      if (teamAPlayers.isEmpty && teamBPlayers.isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'No players found. Please add players to both teams first.';
        });
        return;
      }

      _replaceSelf(
        BallByBallScreen(
          matchId: widget.matchId,
          matchConfig: config,
          teamAId: widget.teamAId,
          teamAName: widget.teamAName,
          teamBId: widget.teamBId,
          teamBName: widget.teamBName,
          teamAPlayers: teamAPlayers,
          teamBPlayers: teamBPlayers,
        ),
      );
    } catch (e) {
      debugPrint('[SCORE-ENTRY] Error loading players: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load players. Please try again.';
      });
    }
  }

  Future<void> _navigateToSetupScreen() async {
    Widget setupScreen;

    switch (_sport) {
      case 'cricket':
        setupScreen = PreMatchSetupScreen(
          matchId: widget.matchId,
          tournamentId: widget.tournamentId,
          teamAId: widget.teamAId,
          teamBId: widget.teamBId,
          teamAName: widget.teamAName,
          teamBName: widget.teamBName,
          sportName: widget.sportName,
        );
        break;
      case 'volleyball':
        setupScreen = VolleyballSetupScreen(
          matchId: widget.matchId,
          tournamentId: widget.tournamentId,
          teamAId: widget.teamAId,
          teamBId: widget.teamBId,
          teamAName: widget.teamAName,
          teamBName: widget.teamBName,
        );
        break;
      case 'badminton':
        setupScreen = BadmintonSetupScreen(
          matchId: widget.matchId,
          tournamentId: widget.tournamentId,
          teamAId: widget.teamAId,
          teamBId: widget.teamBId,
          teamAName: widget.teamAName,
          teamBName: widget.teamBName,
        );
        break;
      default:
        // Unsupported sport — fall back to basic scoring
        _navigateToBasicScoring();
        return;
    }

    // Push setup and await result
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => setupScreen),
    );

    if (!mounted) return;

    if (result == true) {
      // Setup completed — re-check config and navigate to scoring
      setState(() {
        _loading = true;
        _error = null;
      });
      await _routeToScreen();
    } else {
      // User backed out of setup — pop back
      Navigator.pop(context);
    }
  }

  void _replaceSelf(Widget screen) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  void _navigateToBasicScoring() {
    _replaceSelf(
      BasicScoreEntryScreen(
        matchId: widget.matchId,
        matchNumber: widget.matchNumber,
        tournamentName: widget.tournamentName ?? '',
        round: widget.round,
        sport: _sport,
        teamAId: widget.teamAId,
        teamBId: widget.teamBId,
        teamAName: widget.teamAName,
        teamBName: widget.teamBName,
        matchStatus: widget.matchStatus ?? 'live',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = SportTheme.fromSport(_sport);

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // AppBar
            _buildAppBar(theme),

            // Content
            Expanded(
              child: Center(
                child: _loading ? _buildLoading(theme) : _buildError(theme),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(SportTheme theme) {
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
        ],
      ),
    );
  }

  Widget _buildLoading(SportTheme theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 40,
          height: 40,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: theme.primary,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Preparing scoring...',
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildError(SportTheme theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_off_rounded,
            color: AppColors.textDim,
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            _error ?? 'Something went wrong',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 180,
            height: 44,
            child: ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _routeToScreen();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Retry',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Text(
              'Go Back',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

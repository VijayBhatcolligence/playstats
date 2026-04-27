import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/models/ball_event.dart';
import 'package:playstats/features/scoring/models/innings_model.dart';
import 'package:playstats/features/scoring/models/match_player.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';
import 'package:playstats/features/scoring/providers/scorecard_providers.dart';
import 'package:playstats/features/scoring/widgets/batting_card.dart';
import 'package:playstats/features/scoring/widgets/bowling_card.dart';

/// Full-page scorecard view for a cricket match.
///
/// Shows detailed batting + bowling cards for each innings. Can be accessed
/// during or after a match. Supports two modes:
/// 1. LIVE mode — receives data from [LiveScoringState] (in-memory)
/// 2. FETCH mode — fetches from GraphQL when opened outside scoring flow
class FullScorecardScreen extends ConsumerStatefulWidget {
  final String matchId;
  final String matchName;

  // Optional: pass live scoring state to avoid re-fetch
  final LiveScoringState? liveScoringState;

  // Team names (required for non-live mode)
  final String? teamAId;
  final String? teamAName;
  final String? teamBId;
  final String? teamBName;

  const FullScorecardScreen({
    super.key,
    required this.matchId,
    this.matchName = 'Scorecard',
    this.liveScoringState,
    this.teamAId,
    this.teamAName,
    this.teamBId,
    this.teamBName,
  });

  @override
  ConsumerState<FullScorecardScreen> createState() =>
      _FullScorecardScreenState();
}

class _FullScorecardScreenState extends ConsumerState<FullScorecardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Data holders for fetched mode
  List<InningsModel>? _innings;
  List<MatchPlayer>? _players;
  Map<String, List<BallEvent>>? _ballEventsMap; // inningsId -> events
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();

    // Determine tab count based on what data we have
    final tabCount = _initialTabCount();
    _tabController = TabController(length: tabCount, vsync: this);

    if (widget.liveScoringState == null) {
      // FETCH mode: load from GraphQL
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _fetchScorecardData());
    } else {
      _loading = false;
    }
  }

  int _initialTabCount() {
    if (widget.liveScoringState != null) {
      final st = widget.liveScoringState!;
      return st.innings2 != null ? 2 : 1;
    }
    return 1; // Start with 1, adjust after fetch
  }

  Future<void> _fetchScorecardData() async {
    try {
      final inningsAsync =
          await ref.read(matchInningsProvider(widget.matchId).future);
      final playersAsync =
          await ref.read(matchPlayersProvider(widget.matchId).future);

      final eventsMap = <String, List<BallEvent>>{};
      for (final inn in inningsAsync) {
        final events =
            await ref.read(inningsBallEventsProvider(inn.id).future);
        eventsMap[inn.id] = events;
      }

      if (mounted) {
        setState(() {
          _innings = inningsAsync;
          _players = playersAsync;
          _ballEventsMap = eventsMap;
          _loading = false;

          if (inningsAsync.isEmpty) {
            _error = 'No scorecard data yet. Scoring has not started.';
            return;
          }

          // Update tab controller if innings count differs
          final newCount = inningsAsync.length.clamp(1, 2);
          if (_tabController.length != newCount) {
            _tabController.dispose();
            _tabController = TabController(length: newCount, vsync: this);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      appBar: AppBar(
        backgroundColor: AppColors.bgMain,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Scorecard',
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (widget.matchName.isNotEmpty)
              Text(
                widget.matchName,
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        bottom: (!_loading && _error == null && _tabController.length > 0)
            ? PreferredSize(
                preferredSize: const Size.fromHeight(42),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.bgBorder, width: 0.5),
                    ),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: accent,
                    unselectedLabelColor: AppColors.textHint,
                    indicatorColor: accent,
                    indicatorWeight: 2.5,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    unselectedLabelStyle: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    tabs: List.generate(
                      _tabController.length,
                      (i) => Tab(text: '${i == 0 ? "1st" : "2nd"} Innings'),
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: accent),
            )
          : _error != null
              ? _buildError()
              : _buildTabContent(),
    );
  }

  Widget _buildTabContent() {
    try {
      return TabBarView(
        controller: _tabController,
        children: [
          _buildInningsTab(1),
          if (_tabController.length > 1) _buildInningsTab(2),
        ],
      );
    } catch (_) {
      return Center(
        child: Text(
          'No scorecard data available',
          style: GoogleFonts.inter(color: AppColors.textHint, fontSize: 14),
        ),
      );
    }
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: AppColors.liveRed, size: 40),
            const SizedBox(height: 12),
            Text(
              'Failed to load scorecard',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _error ?? 'Unknown error',
              style: GoogleFonts.inter(
                color: AppColors.textHint,
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _fetchScorecardData();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.bgCard,
                foregroundColor: AppColors.textPrimary,
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInningsTab(int inningsNumber) {
    final data = _getScorecardData(inningsNumber);

    if (data == null) {
      return Center(
        child: Text(
          'Innings not started yet',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 8, bottom: 32),
      child: Column(
        children: [
          // Batting card
          BattingCard(
            teamName: data.battingTeamName,
            batsmen: data.batsmen,
            totalRuns: data.innings.totalRuns,
            totalWickets: data.innings.totalWickets,
            totalOvers: data.innings.totalOvers,
            runRate: data.innings.totalOvers > 0
                ? data.innings.totalRuns / data.innings.totalOvers
                : 0,
            extrasTotal: data.extrasTotal,
            extrasWides: data.extrasWides,
            extrasNoBalls: data.extrasNoBalls,
            extrasByes: data.extrasByes,
            extrasLegByes: data.extrasLegByes,
          ),

          // Bowling card
          BowlingCard(
            teamName: data.bowlingTeamName,
            bowlers: data.bowlers,
          ),

          // Fall of wickets
          if (data.fallOfWickets.isNotEmpty) _buildFallOfWickets(data),
        ],
      ),
    );
  }

  Widget _buildFallOfWickets(InningsScorecardData data) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FALL OF WICKETS',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: data.fallOfWickets.map((fow) {
              return Text(
                '${fow.score}/${fow.wicketNumber} (${fow.oversDisplay})${fow != data.fallOfWickets.last ? ', ' : ''}',
                style: GoogleFonts.inter(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// Get scorecard data from either live state or fetched data.
  InningsScorecardData? _getScorecardData(int inningsNumber) {
    if (widget.liveScoringState != null) {
      return _buildFromLiveState(inningsNumber);
    }
    return _buildFromFetchedData(inningsNumber);
  }

  InningsScorecardData? _buildFromLiveState(int inningsNumber) {
    final st = widget.liveScoringState!;
    final innings = inningsNumber == 1 ? st.innings1 : st.innings2;
    if (innings == null) return null;

    final allPlayers = [...st.teamAPlayers, ...st.teamBPlayers];

    // For current innings, use local ball events
    // For completed innings (1st when viewing from 2nd), we need server data
    // However if we're in the live scoring context, the ball events for the
    // current innings are in state.allBallEvents. For the completed innings
    // we'll compute from whatever we have.

    if (inningsNumber == st.currentInningsNumber) {
      // Current innings — use live data
      return buildInningsScorecard(
        innings: innings,
        ballEvents: st.allBallEvents,
        allPlayers: allPlayers,
        battingTeamName: _teamName(innings.battingTeamId, st),
        bowlingTeamName: _teamName(innings.bowlingTeamId, st),
        ballsPerOver: st.config.ballsPerOver,
      );
    } else {
      // Previous innings — we may not have ball events in memory.
      // Build from the batsman/bowler stats if available, or show what we can.
      // Try to fetch async — for now build a minimal scorecard from innings model.
      return _buildMinimalFromInnings(innings, allPlayers, st);
    }
  }

  InningsScorecardData _buildMinimalFromInnings(
    InningsModel innings,
    List<MatchPlayer> allPlayers,
    LiveScoringState st,
  ) {
    // We don't have ball events for previous innings in live mode.
    // Show what we have from the InningsModel itself.
    return InningsScorecardData(
      innings: innings,
      battingTeamName: _teamName(innings.battingTeamId, st),
      bowlingTeamName: _teamName(innings.bowlingTeamId, st),
      batsmen: const [],
      bowlers: const [],
      fallOfWickets: const [],
      extrasTotal: innings.totalExtras,
      extrasWides: innings.extrasWides,
      extrasNoBalls: innings.extrasNoBalls,
      extrasByes: innings.extrasByes,
      extrasLegByes: innings.extrasLegByes,
    );
  }

  InningsScorecardData? _buildFromFetchedData(int inningsNumber) {
    if (_innings == null || _players == null || _ballEventsMap == null) {
      return null;
    }

    final innings = _innings!.where((i) => i.inningsNumber == inningsNumber);
    if (innings.isEmpty) return null;

    final inn = innings.first;
    final events = _ballEventsMap![inn.id] ?? [];

    return buildInningsScorecard(
      innings: inn,
      ballEvents: events,
      allPlayers: _players!,
      battingTeamName: _resolveTeamName(inn.battingTeamId),
      bowlingTeamName: _resolveTeamName(inn.bowlingTeamId),
      ballsPerOver: 6, // Default; could pass from match config
    );
  }

  String _teamName(String teamId, LiveScoringState st) {
    if (teamId == st.teamAId) return st.teamAName;
    if (teamId == st.teamBId) return st.teamBName;
    return 'Team';
  }

  String _resolveTeamName(String teamId) {
    if (widget.teamAId == teamId) return widget.teamAName ?? 'Team A';
    if (widget.teamBId == teamId) return widget.teamBName ?? 'Team B';
    return 'Team';
  }
}

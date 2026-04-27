import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/ball_event.dart';
import 'package:playstats/features/scoring/models/innings_model.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/match_player.dart';

const _uuid = Uuid();

// ─── Batsman Stats ──────────────────────────────────────────────────────────

class BatsmanStats {
  final String playerId;
  final String name;
  int runs;
  int balls;
  int fours;
  int sixes;
  bool isOut;
  String? dismissalText;

  BatsmanStats({
    required this.playerId,
    required this.name,
    this.runs = 0,
    this.balls = 0,
    this.fours = 0,
    this.sixes = 0,
    this.isOut = false,
    this.dismissalText,
  });

  double get strikeRate => balls > 0 ? (runs / balls) * 100 : 0;

  BatsmanStats copy() => BatsmanStats(
        playerId: playerId,
        name: name,
        runs: runs,
        balls: balls,
        fours: fours,
        sixes: sixes,
        isOut: isOut,
        dismissalText: dismissalText,
      );
}

// ─── Bowler Stats ───────────────────────────────────────────────────────────

class BowlerStats {
  final String playerId;
  final String name;
  int completedOvers;
  int ballsInCurrentOver;
  int maidens;
  int runsConceded;
  int wickets;

  // Track runs in current over for maiden detection
  int _runsInThisOver;

  BowlerStats({
    required this.playerId,
    required this.name,
    this.completedOvers = 0,
    this.ballsInCurrentOver = 0,
    this.maidens = 0,
    this.runsConceded = 0,
    this.wickets = 0,
    int runsInThisOver = 0,
  }) : _runsInThisOver = runsInThisOver;

  double get totalOversDecimal =>
      completedOvers + (ballsInCurrentOver / 6);

  double get economy =>
      totalOversDecimal > 0 ? runsConceded / totalOversDecimal : 0;

  String get figures =>
      '$completedOvers.$ballsInCurrentOver-$maidens-$runsConceded-$wickets';

  BowlerStats copy() => BowlerStats(
        playerId: playerId,
        name: name,
        completedOvers: completedOvers,
        ballsInCurrentOver: ballsInCurrentOver,
        maidens: maidens,
        runsConceded: runsConceded,
        wickets: wickets,
        runsInThisOver: _runsInThisOver,
      );
}

// ─── Wicket Data ────────────────────────────────────────────────────────────

class WicketData {
  final String wicketType;
  final String dismissedPlayerId;
  final String? fielderId;

  const WicketData({
    required this.wicketType,
    required this.dismissedPlayerId,
    this.fielderId,
  });
}

// ─── Live Scoring State ─────────────────────────────────────────────────────

class LiveScoringState {
  final String matchId;
  final MatchConfig config;
  final int currentInningsNumber; // 1 or 2

  final String? currentInningsId;

  // Team info
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;
  final List<MatchPlayer> teamAPlayers;
  final List<MatchPlayer> teamBPlayers;

  // Innings data
  final InningsModel? innings1;
  final InningsModel? innings2;

  // Current ball state
  final String? onStrikeBatsmanId;
  final String? nonStrikerBatsmanId;
  final String? currentBowlerId;
  final List<BallEvent> currentOverBalls;
  final int currentOverNumber;
  final int ballNumberInOver; // legal balls bowled in this over

  // All ball events for current innings
  final List<BallEvent> allBallEvents;

  // Player stats
  final Map<String, BatsmanStats> batsmanStats;
  final Map<String, BowlerStats> bowlerStats;

  // Batsmen who have batted (player IDs)
  final Set<String> battedPlayerIds;

  // Match flow
  final bool isOverComplete;
  final bool isInningsComplete;
  final bool isMatchComplete;
  final bool needsBowlerSelection;
  final bool needsBatsmanSelection;
  final bool isLoading;
  final String? error;

  // Previous over bowler (can't bowl consecutive overs)
  final String? previousOverBowlerId;

  const LiveScoringState({
    required this.matchId,
    required this.config,
    this.currentInningsNumber = 1,
    this.currentInningsId,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    this.teamAPlayers = const [],
    this.teamBPlayers = const [],
    this.innings1,
    this.innings2,
    this.onStrikeBatsmanId,
    this.nonStrikerBatsmanId,
    this.currentBowlerId,
    this.currentOverBalls = const [],
    this.currentOverNumber = 0,
    this.ballNumberInOver = 0,
    this.allBallEvents = const [],
    this.batsmanStats = const {},
    this.bowlerStats = const {},
    this.battedPlayerIds = const {},
    this.isOverComplete = false,
    this.isInningsComplete = false,
    this.isMatchComplete = false,
    this.needsBowlerSelection = true,
    this.needsBatsmanSelection = false,
    this.isLoading = false,
    this.error,
    this.previousOverBowlerId,
  });

  // Computed getters
  InningsModel? get currentInnings =>
      currentInningsNumber == 1 ? innings1 : innings2;

  int get totalRuns => currentInnings?.totalRuns ?? 0;
  int get totalWickets => currentInnings?.totalWickets ?? 0;

  String get oversDisplay {
    final completedBalls = ballNumberInOver;
    return '$currentOverNumber.$completedBalls';
  }

  double get runRate {
    final totalBalls =
        currentOverNumber * (config.ballsPerOver) + ballNumberInOver;
    if (totalBalls == 0) return 0;
    return (totalRuns / totalBalls) * config.ballsPerOver;
  }

  int? get target => currentInningsNumber == 2 ? innings1?.totalRuns != null ? (innings1!.totalRuns + 1) : null : null;

  double? get requiredRunRate {
    if (currentInningsNumber != 2 || target == null) return null;
    final runsNeeded = target! - totalRuns;
    if (runsNeeded <= 0) return 0;
    final maxBalls = (config.oversPerInnings ?? 20) * config.ballsPerOver;
    final ballsBowled =
        currentOverNumber * config.ballsPerOver + ballNumberInOver;
    final ballsRemaining = maxBalls - ballsBowled;
    if (ballsRemaining <= 0) return double.infinity;
    return (runsNeeded / ballsRemaining) * config.ballsPerOver;
  }

  /// The batting team's players for the current innings.
  List<MatchPlayer> get battingTeamPlayers {
    if (currentInningsNumber == 1) {
      // Batting first team: determined by toss
      final battingTeamId = innings1?.battingTeamId ?? teamAId;
      return battingTeamId == teamAId ? teamAPlayers : teamBPlayers;
    } else {
      final battingTeamId = innings2?.battingTeamId ??
          (innings1?.bowlingTeamId ?? teamBId);
      return battingTeamId == teamAId ? teamAPlayers : teamBPlayers;
    }
  }

  /// The bowling team's players for the current innings.
  List<MatchPlayer> get bowlingTeamPlayers {
    if (currentInningsNumber == 1) {
      final bowlingTeamId = innings1?.bowlingTeamId ?? teamBId;
      return bowlingTeamId == teamAId ? teamAPlayers : teamBPlayers;
    } else {
      final bowlingTeamId = innings2?.bowlingTeamId ??
          (innings1?.battingTeamId ?? teamAId);
      return bowlingTeamId == teamAId ? teamAPlayers : teamBPlayers;
    }
  }

  String get battingTeamId {
    if (currentInningsNumber == 1) {
      return innings1?.battingTeamId ?? teamAId;
    } else {
      return innings2?.battingTeamId ?? (innings1?.bowlingTeamId ?? teamBId);
    }
  }

  String get bowlingTeamId {
    if (currentInningsNumber == 1) {
      return innings1?.bowlingTeamId ?? teamBId;
    } else {
      return innings2?.bowlingTeamId ?? (innings1?.battingTeamId ?? teamAId);
    }
  }

  /// Can the scorer record balls? (has batsmen + bowler selected)
  bool get canRecordBall =>
      onStrikeBatsmanId != null &&
      nonStrikerBatsmanId != null &&
      currentBowlerId != null &&
      !isInningsComplete &&
      !isMatchComplete &&
      !needsBowlerSelection &&
      !needsBatsmanSelection;

  LiveScoringState copyWith({
    String? matchId,
    MatchConfig? config,
    int? currentInningsNumber,
    String? currentInningsId,
    String? teamAId,
    String? teamAName,
    String? teamBId,
    String? teamBName,
    List<MatchPlayer>? teamAPlayers,
    List<MatchPlayer>? teamBPlayers,
    InningsModel? innings1,
    InningsModel? innings2,
    String? onStrikeBatsmanId,
    String? nonStrikerBatsmanId,
    String? currentBowlerId,
    List<BallEvent>? currentOverBalls,
    int? currentOverNumber,
    int? ballNumberInOver,
    List<BallEvent>? allBallEvents,
    Map<String, BatsmanStats>? batsmanStats,
    Map<String, BowlerStats>? bowlerStats,
    Set<String>? battedPlayerIds,
    bool? isOverComplete,
    bool? isInningsComplete,
    bool? isMatchComplete,
    bool? needsBowlerSelection,
    bool? needsBatsmanSelection,
    bool? isLoading,
    String? error,
    String? previousOverBowlerId,
    // Nullable overrides
    bool clearOnStrike = false,
    bool clearNonStriker = false,
    bool clearCurrentBowler = false,
    bool clearInningsId = false,
    bool clearError = false,
  }) {
    return LiveScoringState(
      matchId: matchId ?? this.matchId,
      config: config ?? this.config,
      currentInningsNumber: currentInningsNumber ?? this.currentInningsNumber,
      currentInningsId: clearInningsId
          ? currentInningsId
          : (currentInningsId ?? this.currentInningsId),
      teamAId: teamAId ?? this.teamAId,
      teamAName: teamAName ?? this.teamAName,
      teamBId: teamBId ?? this.teamBId,
      teamBName: teamBName ?? this.teamBName,
      teamAPlayers: teamAPlayers ?? this.teamAPlayers,
      teamBPlayers: teamBPlayers ?? this.teamBPlayers,
      innings1: innings1 ?? this.innings1,
      innings2: innings2 ?? this.innings2,
      onStrikeBatsmanId: clearOnStrike
          ? onStrikeBatsmanId
          : (onStrikeBatsmanId ?? this.onStrikeBatsmanId),
      nonStrikerBatsmanId: clearNonStriker
          ? nonStrikerBatsmanId
          : (nonStrikerBatsmanId ?? this.nonStrikerBatsmanId),
      currentBowlerId: clearCurrentBowler
          ? currentBowlerId
          : (currentBowlerId ?? this.currentBowlerId),
      currentOverBalls: currentOverBalls ?? this.currentOverBalls,
      currentOverNumber: currentOverNumber ?? this.currentOverNumber,
      ballNumberInOver: ballNumberInOver ?? this.ballNumberInOver,
      allBallEvents: allBallEvents ?? this.allBallEvents,
      batsmanStats: batsmanStats ?? this.batsmanStats,
      bowlerStats: bowlerStats ?? this.bowlerStats,
      battedPlayerIds: battedPlayerIds ?? this.battedPlayerIds,
      isOverComplete: isOverComplete ?? this.isOverComplete,
      isInningsComplete: isInningsComplete ?? this.isInningsComplete,
      isMatchComplete: isMatchComplete ?? this.isMatchComplete,
      needsBowlerSelection:
          needsBowlerSelection ?? this.needsBowlerSelection,
      needsBatsmanSelection:
          needsBatsmanSelection ?? this.needsBatsmanSelection,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? error : (error ?? this.error),
      previousOverBowlerId:
          previousOverBowlerId ?? this.previousOverBowlerId,
    );
  }
}

// ─── LiveScoringNotifier ────────────────────────────────────────────────────

class LiveScoringNotifier extends StateNotifier<LiveScoringState> {
  final QueueNotifier _queueNotifier;

  LiveScoringNotifier({
    required LiveScoringState initialState,
    required QueueNotifier queueNotifier,
  })  : _queueNotifier = queueNotifier,
        super(initialState);

  // ── Initialization ──────────────────────────────────────────────────

  /// Create the first innings via the API queue and set up initial state.
  Future<void> createFirstInnings() async {
    // Determine batting/bowling from toss
    String actualBattingId = state.teamAId;
    String actualBowlingId = state.teamBId;

    if (state.config.tossWinnerTeamId != null) {
      final tossWinner = state.config.tossWinnerTeamId!;
      final tossDecision = state.config.tossDecision ?? 'bat';
      if (tossDecision == 'bat') {
        actualBattingId = tossWinner;
        actualBowlingId =
            tossWinner == state.teamAId ? state.teamBId : state.teamAId;
      } else {
        actualBowlingId = tossWinner;
        actualBattingId =
            tossWinner == state.teamAId ? state.teamBId : state.teamAId;
      }
    }

    debugPrint('[SCORING] Creating 1st innings: batting=$actualBattingId, bowling=$actualBowlingId');

    try {
      // Call API directly to get the real innings ID from server
      final api = VercelApiService();
      final result = await api.post('/api/scoring', {
        'action': 'innings',
        'matchId': state.matchId,
        'subAction': 'create',
        'inningsNumber': 1,
        'battingTeamId': actualBattingId,
        'bowlingTeamId': actualBowlingId,
      });

      final inningsId = result['inningsId'] as String?;
      debugPrint('[SCORING] Created innings with server ID: $inningsId');

      if (inningsId == null) {
        debugPrint('[SCORING] WARNING: No inningsId returned, using local UUID');
      }

      final realId = inningsId ?? _uuid.v4();

      final innings = InningsModel(
        id: realId,
        matchId: state.matchId,
        inningsNumber: 1,
        battingTeamId: actualBattingId,
        bowlingTeamId: actualBowlingId,
      );

      state = state.copyWith(
        currentInningsId: realId,
        innings1: innings,
        currentInningsNumber: 1,
        currentOverNumber: 0,
        ballNumberInOver: 0,
        needsBowlerSelection: false,
        isLoading: false,
      );
    } catch (e) {
      debugPrint('[SCORING] Failed to create innings: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  /// Try to restore state from existing ball events (for resuming a match).
  Future<void> restoreFromServer() async {
    state = state.copyWith(isLoading: true);

    try {
      final data = await GraphQLService.query(
        _fetchInningsAndBallsQuery,
        variables: {'matchId': state.matchId},
      );

      final inningsList = data['innings'] as List? ?? [];
      InningsModel? inn1;
      InningsModel? inn2;

      for (final raw in inningsList) {
        final inn = InningsModel.fromJson(raw as Map<String, dynamic>);
        if (inn.inningsNumber == 1) inn1 = inn;
        if (inn.inningsNumber == 2) inn2 = inn;
      }

      if (inn1 == null) {
        // No innings yet, create first innings
        await createFirstInnings();
        return;
      }

      // Determine current innings
      final currentInn = (inn2 != null && !inn2.isCompleted)
          ? inn2
          : (inn1.isCompleted && inn2 == null)
              ? null // needs second innings creation
              : inn1;

      final currentInningsNum =
          currentInn?.inningsNumber ?? (inn1.isCompleted ? 2 : 1);

      // Fetch ball events for current innings
      final ballsData = data['ball_events'] as List? ?? [];
      final allBalls = ballsData
          .map((b) => BallEvent.fromJson(b as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.sequenceNumber.compareTo(b.sequenceNumber));

      // Filter balls for current innings
      final currentInningsBalls = currentInn != null
          ? allBalls.where((b) => b.inningsId == currentInn.id).toList()
          : <BallEvent>[];

      // Rebuild stats from ball events
      final batsmanStats = <String, BatsmanStats>{};
      final bowlerStats = <String, BowlerStats>{};
      final battedIds = <String>{};
      final currentOverBalls = <BallEvent>[];
      int currentOver = 0;
      int ballsInOver = 0;
      String? lastBowlerId;
      String? previousOverBowler;
      String? onStrike;
      String? nonStriker;

      for (final ball in currentInningsBalls) {
        // Track batsmen
        battedIds.add(ball.batsmanId);
        battedIds.add(ball.nonStrikerId);

        _rebuildBatsmanStats(batsmanStats, ball);
        _rebuildBowlerStats(bowlerStats, ball);

        onStrike = ball.batsmanId;
        nonStriker = ball.nonStrikerId;
        lastBowlerId = ball.bowlerId;

        if (ball.overNumber == currentOver) {
          if (ball.isLegalBall) {
            ballsInOver++;
          }
          currentOverBalls.add(ball);
        } else if (ball.overNumber > currentOver) {
          previousOverBowler = currentOverBalls.isNotEmpty
              ? currentOverBalls.first.bowlerId
              : null;
          currentOver = ball.overNumber;
          ballsInOver = ball.isLegalBall ? 1 : 0;
          currentOverBalls.clear();
          currentOverBalls.add(ball);
        }

        // Handle strike rotation for replay
        if (ball.isLegalBall) {
          final runs = ball.isBye || ball.isLegBye
              ? ball.extraRuns
              : ball.runsScored;
          if (runs % 2 == 1) {
            final temp = onStrike;
            onStrike = nonStriker;
            nonStriker = temp;
          }
        } else if (ball.isWide) {
          // no swap on wide
        } else if (ball.isNoBall) {
          final runs = ball.runsScored;
          if (runs % 2 == 1) {
            final temp = onStrike;
            onStrike = nonStriker;
            nonStriker = temp;
          }
        }
      }

      // Check if over is complete
      final ballsPerOver = state.config.ballsPerOver;
      final overComplete = ballsInOver >= ballsPerOver;

      if (overComplete) {
        // Swap strike at end of over
        final temp = onStrike;
        onStrike = nonStriker;
        nonStriker = temp;
        previousOverBowler = lastBowlerId;
        currentOver++;
        ballsInOver = 0;
        currentOverBalls.clear();
      }

      final isMatchDone =
          inn1.isCompleted && (inn2?.isCompleted ?? false);
      final isInningsDone = currentInn?.isCompleted ?? false;
      final needsSecondInnings = inn1.isCompleted && inn2 == null;

      state = state.copyWith(
        innings1: inn1,
        innings2: inn2,
        currentInningsNumber: currentInningsNum,
        currentInningsId: currentInn?.id,
        allBallEvents: currentInningsBalls,
        currentOverBalls: currentOverBalls,
        currentOverNumber: currentOver,
        ballNumberInOver: ballsInOver,
        batsmanStats: batsmanStats,
        bowlerStats: bowlerStats,
        battedPlayerIds: battedIds,
        onStrikeBatsmanId: onStrike,
        nonStrikerBatsmanId: nonStriker,
        currentBowlerId: overComplete ? null : lastBowlerId,
        previousOverBowlerId: previousOverBowler,
        isOverComplete: overComplete,
        isInningsComplete: isInningsDone,
        isMatchComplete: isMatchDone,
        needsBowlerSelection:
            overComplete || lastBowlerId == null || needsSecondInnings,
        needsBatsmanSelection: false,
        isLoading: false,
        clearError: true,
      );

      // If first innings done and no second innings, signal that
      if (needsSecondInnings) {
        // The screen will handle showing the innings break dialog
      }
    } catch (e) {
      debugPrint('[SCORING] Error restoring state: $e');
      // Fallback: create first innings
      await createFirstInnings();
    }
  }

  void _rebuildBatsmanStats(
      Map<String, BatsmanStats> stats, BallEvent ball) {
    final striker = stats.putIfAbsent(
      ball.batsmanId,
      () => BatsmanStats(
        playerId: ball.batsmanId,
        name: ball.batsmanId, // Will be resolved by UI
      ),
    );

    // Only count legal balls and no-balls as balls faced
    if (!ball.isWide) {
      striker.balls++;
    }

    // Runs go to batsman only if not bye/leg-bye
    if (!ball.isBye && !ball.isLegBye) {
      striker.runs += ball.runsScored;
    }

    if (ball.isBoundaryFour) striker.fours++;
    if (ball.isBoundarySix) striker.sixes++;

    if (ball.isWicket) {
      final dismissed = stats.putIfAbsent(
        ball.dismissedPlayerId ?? ball.batsmanId,
        () => BatsmanStats(
          playerId: ball.dismissedPlayerId ?? ball.batsmanId,
          name: ball.dismissedPlayerId ?? ball.batsmanId,
        ),
      );
      dismissed.isOut = true;
      dismissed.dismissalText = ball.wicketType;
    }
  }

  void _rebuildBowlerStats(
      Map<String, BowlerStats> stats, BallEvent ball) {
    final bowler = stats.putIfAbsent(
      ball.bowlerId,
      () => BowlerStats(
        playerId: ball.bowlerId,
        name: ball.bowlerId,
      ),
    );

    final runsAgainstBowler = ball.totalRunsThisBall;

    if (ball.isLegalBall) {
      bowler.ballsInCurrentOver++;
      bowler._runsInThisOver += runsAgainstBowler;

      if (bowler.ballsInCurrentOver >= state.config.ballsPerOver) {
        bowler.completedOvers++;
        if (bowler._runsInThisOver == 0) {
          bowler.maidens++;
        }
        bowler._runsInThisOver = 0;
        bowler.ballsInCurrentOver = 0;
      }
    }

    bowler.runsConceded += runsAgainstBowler;

    if (ball.isWicket &&
        ball.wicketType != 'run_out' &&
        ball.wicketType != 'retired') {
      bowler.wickets++;
    }
  }

  // ── Record a Ball ─────────────────────────────────────────────────

  Future<void> recordBall({
    int runsScored = 0,
    bool isFour = false,
    bool isSix = false,
    bool isWide = false,
    bool isNoBall = false,
    bool isBye = false,
    bool isLegBye = false,
    int extraRuns = 0,
    WicketData? wicket,
  }) async {
    if (!state.canRecordBall) {
      debugPrint('[SCORING] recordBall blocked: canRecordBall=false '
          '(striker=${state.onStrikeBatsmanId}, nonStriker=${state.nonStrikerBatsmanId}, '
          'bowler=${state.currentBowlerId})');
      return;
    }

    // Null guard: even though canRecordBall checks these, be defensive
    final batsmanId = state.onStrikeBatsmanId;
    final nonStrikerId = state.nonStrikerBatsmanId;
    final bowlerId = state.currentBowlerId;
    if (batsmanId == null || nonStrikerId == null || bowlerId == null) {
      debugPrint('[SCORING] recordBall aborted: null player IDs');
      return;
    }

    final isLegal = !isWide && !isNoBall;
    final newBallNumber = isLegal ? state.ballNumberInOver + 1 : state.ballNumberInOver;

    // Calculate total runs for this ball
    int totalRunsThisBall;
    if (isWide) {
      totalRunsThisBall = 1 + extraRuns;
    } else if (isNoBall) {
      totalRunsThisBall = 1 + runsScored + extraRuns;
    } else if (isBye || isLegBye) {
      totalRunsThisBall = extraRuns;
    } else {
      totalRunsThisBall = runsScored;
    }

    final newTotalRuns = state.totalRuns + totalRunsThisBall;
    final newTotalWickets =
        state.totalWickets + (wicket != null ? 1 : 0);

    debugPrint('[SCORING] Recording ball: runs=$runsScored wide=$isWide noBall=$isNoBall '
        'wicket=${wicket != null} over=${state.currentOverNumber}.$newBallNumber');

    final ballEvent = BallEvent(
      id: _uuid.v4(),
      matchId: state.matchId,
      inningsId: state.currentInningsId ?? '',
      overNumber: state.currentOverNumber,
      ballNumber: newBallNumber,
      sequenceNumber: state.allBallEvents.length + 1,
      batsmanId: batsmanId,
      nonStrikerId: nonStrikerId,
      bowlerId: bowlerId,
      runsScored: runsScored,
      isBoundaryFour: isFour,
      isBoundarySix: isSix,
      isWide: isWide,
      isNoBall: isNoBall,
      isBye: isBye,
      isLegBye: isLegBye,
      extraRuns: extraRuns,
      isWicket: wicket != null,
      wicketType: wicket?.wicketType,
      dismissedPlayerId: wicket?.dismissedPlayerId,
      fielderId: wicket?.fielderId,
      totalScore: newTotalRuns,
      totalWickets: newTotalWickets,
      isLegalBall: isLegal,
    );

    // Queue the event for persistence (offline-safe)
    await _queueNotifier.saveEvent(
      matchId: state.matchId,
      action: 'ball',
      payload: {
        'matchId': state.matchId,
        'inningsId': state.currentInningsId,
        'batsmanId': batsmanId,
        'nonStrikerId': nonStrikerId,
        'bowlerId': bowlerId,
        'runsScored': runsScored,
        'isBoundaryFour': isFour,
        'isBoundarySix': isSix,
        'isWide': isWide,
        'isNoBall': isNoBall,
        'isBye': isBye,
        'isLegBye': isLegBye,
        'extraRuns': extraRuns,
        'isWicket': wicket != null,
        'wicketType': wicket?.wicketType,
        'dismissedPlayerId': wicket?.dismissedPlayerId,
        'fielderId': wicket?.fielderId,
      },
    );

    // Optimistic local update
    _updateBatsmanStats(ballEvent);
    _updateBowlerStats(ballEvent);

    final newOverBalls = [...state.currentOverBalls, ballEvent];
    final newAllBalls = [...state.allBallEvents, ballEvent];

    // Update innings model optimistically
    InningsModel? updatedInnings;
    if (state.currentInnings != null) {
      final ci = state.currentInnings!;
      updatedInnings = InningsModel(
        id: ci.id,
        matchId: ci.matchId,
        inningsNumber: ci.inningsNumber,
        battingTeamId: ci.battingTeamId,
        bowlingTeamId: ci.bowlingTeamId,
        totalRuns: newTotalRuns,
        totalWickets: newTotalWickets,
        totalOvers: ci.totalOvers,
        totalExtras: ci.totalExtras + (isWide || isNoBall ? 1 + extraRuns : (isBye || isLegBye ? extraRuns : 0)),
        extrasWides: ci.extrasWides + (isWide ? 1 + extraRuns : 0),
        extrasNoBalls: ci.extrasNoBalls + (isNoBall ? 1 : 0),
        extrasByes: ci.extrasByes + (isBye ? extraRuns : 0),
        extrasLegByes: ci.extrasLegByes + (isLegBye ? extraRuns : 0),
        target: ci.target,
        isCompleted: ci.isCompleted,
        completedReason: ci.completedReason,
      );
    }

    // Strike rotation
    String? newOnStrike = state.onStrikeBatsmanId;
    String? newNonStriker = state.nonStrikerBatsmanId;

    if (isWide) {
      // Wide: no swap (batsman stays on strike)
    } else {
      final runsForSwap =
          (isBye || isLegBye) ? extraRuns : runsScored;
      if (runsForSwap % 2 == 1) {
        final temp = newOnStrike;
        newOnStrike = newNonStriker;
        newNonStriker = temp;
      }
    }

    // Check: is over complete?
    final ballsPerOver = state.config.ballsPerOver;
    final overComplete = isLegal && newBallNumber >= ballsPerOver;

    String? prevOverBowler = state.previousOverBowlerId;
    int nextOverNumber = state.currentOverNumber;
    int nextBallNumber = isLegal ? newBallNumber : state.ballNumberInOver;

    if (overComplete) {
      // End of over: swap strike
      final temp = newOnStrike;
      newOnStrike = newNonStriker;
      newNonStriker = temp;

      prevOverBowler = state.currentBowlerId;
      nextOverNumber = state.currentOverNumber + 1;
      nextBallNumber = 0;
    }

    // Check: is innings complete?
    final maxOvers = state.config.oversPerInnings ?? 20;
    final allOut = newTotalWickets >=
        (state.battingTeamPlayers.length - 1);
    final oversUp = overComplete && nextOverNumber >= maxOvers;
    final targetReached = state.currentInningsNumber == 2 &&
        state.target != null &&
        newTotalRuns >= state.target!;
    final inningsComplete = allOut || oversUp || targetReached;

    // Check: is match complete?
    final matchComplete = state.currentInningsNumber == 2 && inningsComplete;

    if (inningsComplete) {
      debugPrint('[SCORING] Innings complete: allOut=$allOut oversUp=$oversUp targetReached=$targetReached');
    }
    if (matchComplete) {
      debugPrint('[SCORING] Match complete! innings=${state.currentInningsNumber}');
    }

    // Handle batted players
    final newBatted = Set<String>.from(state.battedPlayerIds);
    if (state.onStrikeBatsmanId != null) {
      newBatted.add(state.onStrikeBatsmanId!);
    }
    if (state.nonStrikerBatsmanId != null) {
      newBatted.add(state.nonStrikerBatsmanId!);
    }

    // After wicket, need new batsman
    bool needsNewBatsman = wicket != null && !inningsComplete;

    // If batsman is dismissed, clear the dismissed batsman slot
    if (wicket != null) {
      final dismissedId = wicket.dismissedPlayerId;
      if (dismissedId == newOnStrike) {
        newOnStrike = null;
      } else if (dismissedId == newNonStriker) {
        newNonStriker = null;
      }
    }

    state = state.copyWith(
      innings1: state.currentInningsNumber == 1
          ? updatedInnings
          : state.innings1,
      innings2: state.currentInningsNumber == 2
          ? updatedInnings
          : state.innings2,
      currentOverBalls: overComplete ? [] : newOverBalls,
      currentOverNumber: nextOverNumber,
      ballNumberInOver: nextBallNumber,
      allBallEvents: newAllBalls,
      batsmanStats: Map<String, BatsmanStats>.from(state.batsmanStats),
      bowlerStats: Map<String, BowlerStats>.from(state.bowlerStats),
      battedPlayerIds: newBatted,
      onStrikeBatsmanId: newOnStrike,
      nonStrikerBatsmanId: newNonStriker,
      clearOnStrike: newOnStrike == null,
      clearNonStriker: newNonStriker == null,
      currentBowlerId: overComplete ? null : state.currentBowlerId,
      clearCurrentBowler: overComplete,
      previousOverBowlerId: prevOverBowler,
      isOverComplete: overComplete,
      isInningsComplete: inningsComplete,
      isMatchComplete: matchComplete,
      needsBowlerSelection: overComplete && !inningsComplete,
      needsBatsmanSelection: needsNewBatsman,
    );
  }

  void _updateBatsmanStats(BallEvent ball) {
    final stats = state.batsmanStats;
    final playerName = _getPlayerName(ball.batsmanId);

    final striker = stats.putIfAbsent(
      ball.batsmanId,
      () => BatsmanStats(playerId: ball.batsmanId, name: playerName),
    );

    // Count balls faced (not on wides)
    if (!ball.isWide) {
      striker.balls++;
    }

    // Runs to batsman (not on bye/leg-bye)
    if (!ball.isBye && !ball.isLegBye) {
      striker.runs += ball.runsScored;
    }

    if (ball.isBoundaryFour) striker.fours++;
    if (ball.isBoundarySix) striker.sixes++;

    if (ball.isWicket) {
      final dismissedId = ball.dismissedPlayerId ?? ball.batsmanId;
      final dismissedName = _getPlayerName(dismissedId);
      final dismissed = stats.putIfAbsent(
        dismissedId,
        () => BatsmanStats(playerId: dismissedId, name: dismissedName),
      );
      dismissed.isOut = true;
      dismissed.dismissalText = ball.wicketType;
    }
  }

  void _updateBowlerStats(BallEvent ball) {
    final stats = state.bowlerStats;
    final playerName = _getPlayerName(ball.bowlerId);

    final bowler = stats.putIfAbsent(
      ball.bowlerId,
      () => BowlerStats(playerId: ball.bowlerId, name: playerName),
    );

    final runsAgainst = ball.totalRunsThisBall;

    if (ball.isLegalBall) {
      bowler.ballsInCurrentOver++;
      bowler._runsInThisOver += runsAgainst;

      if (bowler.ballsInCurrentOver >= state.config.ballsPerOver) {
        bowler.completedOvers++;
        if (bowler._runsInThisOver == 0) bowler.maidens++;
        bowler._runsInThisOver = 0;
        bowler.ballsInCurrentOver = 0;
      }
    }

    bowler.runsConceded += runsAgainst;

    if (ball.isWicket &&
        ball.wicketType != 'run_out' &&
        ball.wicketType != 'retired') {
      bowler.wickets++;
    }
  }

  String _getPlayerName(String playerId) {
    for (final p in [...state.teamAPlayers, ...state.teamBPlayers]) {
      if (p.playerId == playerId) return p.playerName ?? 'Player';
    }
    return 'Player';
  }

  // ── Undo Last Ball ────────────────────────────────────────────────

  Future<void> undoLastBall() async {
    if (state.allBallEvents.isEmpty) return;

    await _queueNotifier.saveEvent(
      matchId: state.matchId,
      action: 'undo-ball',
      payload: {
        'matchId': state.matchId,
        'inningsId': state.currentInningsId,
      },
    );

    // Remove last ball event and rebuild entire state from remaining events
    final remaining =
        List<BallEvent>.from(state.allBallEvents)..removeLast();

    // Reset stats and rebuild
    final batsmanStats = <String, BatsmanStats>{};
    final bowlerStats = <String, BowlerStats>{};
    final battedIds = <String>{};
    final currentOverBalls = <BallEvent>[];
    int currentOver = 0;
    int ballsInOver = 0;
    String? lastBowlerId;
    String? previousOverBowler;
    String? onStrike;
    String? nonStriker;

    for (final ball in remaining) {
      battedIds.add(ball.batsmanId);
      battedIds.add(ball.nonStrikerId);
      _rebuildBatsmanStats(batsmanStats, ball);
      _rebuildBowlerStats(bowlerStats, ball);

      onStrike = ball.batsmanId;
      nonStriker = ball.nonStrikerId;
      lastBowlerId = ball.bowlerId;

      if (ball.overNumber == currentOver) {
        if (ball.isLegalBall) ballsInOver++;
        currentOverBalls.add(ball);
      } else if (ball.overNumber > currentOver) {
        previousOverBowler = currentOverBalls.isNotEmpty
            ? currentOverBalls.first.bowlerId
            : null;
        currentOver = ball.overNumber;
        ballsInOver = ball.isLegalBall ? 1 : 0;
        currentOverBalls.clear();
        currentOverBalls.add(ball);
      }
    }

    // If we went back to an empty over, keep current bowler
    if (remaining.isEmpty) {
      onStrike = null;
      nonStriker = null;
      lastBowlerId = null;
    }

    final newTotalRuns = remaining.isNotEmpty
        ? remaining.last.totalScore
        : 0;
    final newTotalWickets = remaining.isNotEmpty
        ? remaining.last.totalWickets
        : 0;

    // Update innings model
    InningsModel? updatedInnings;
    if (state.currentInnings != null) {
      final ci = state.currentInnings!;
      updatedInnings = InningsModel(
        id: ci.id,
        matchId: ci.matchId,
        inningsNumber: ci.inningsNumber,
        battingTeamId: ci.battingTeamId,
        bowlingTeamId: ci.bowlingTeamId,
        totalRuns: newTotalRuns,
        totalWickets: newTotalWickets,
        totalOvers: ci.totalOvers,
        target: ci.target,
        isCompleted: false,
        completedReason: null,
      );
    }

    state = state.copyWith(
      innings1: state.currentInningsNumber == 1
          ? updatedInnings
          : state.innings1,
      innings2: state.currentInningsNumber == 2
          ? updatedInnings
          : state.innings2,
      allBallEvents: remaining,
      currentOverBalls: currentOverBalls,
      currentOverNumber: currentOver,
      ballNumberInOver: ballsInOver,
      batsmanStats: batsmanStats,
      bowlerStats: bowlerStats,
      battedPlayerIds: battedIds,
      onStrikeBatsmanId: onStrike,
      nonStrikerBatsmanId: nonStriker,
      clearOnStrike: onStrike == null,
      clearNonStriker: nonStriker == null,
      currentBowlerId: lastBowlerId,
      clearCurrentBowler: lastBowlerId == null,
      previousOverBowlerId: previousOverBowler,
      isOverComplete: false,
      isInningsComplete: false,
      isMatchComplete: false,
      needsBowlerSelection: lastBowlerId == null,
      needsBatsmanSelection: false,
    );
  }

  // ── Select Bowler ─────────────────────────────────────────────────

  void selectBowler(String bowlerId) {
    debugPrint('[SCORING] Bowler selected: $bowlerId');
    final playerName = _getPlayerName(bowlerId);

    // Ensure bowler exists in stats
    state.bowlerStats.putIfAbsent(
      bowlerId,
      () => BowlerStats(playerId: bowlerId, name: playerName),
    );

    state = state.copyWith(
      currentBowlerId: bowlerId,
      needsBowlerSelection: false,
      isOverComplete: false,
    );
  }

  // ── Select Batsman (after wicket) ─────────────────────────────────

  void selectBatsman(String batsmanId) {
    final playerName = _getPlayerName(batsmanId);

    // Add to batted players
    final newBatted = Set<String>.from(state.battedPlayerIds)..add(batsmanId);

    // Create stats entry
    state.batsmanStats.putIfAbsent(
      batsmanId,
      () => BatsmanStats(playerId: batsmanId, name: playerName),
    );

    // Place new batsman: fill whichever slot is empty
    String? newOnStrike = state.onStrikeBatsmanId;
    String? newNonStriker = state.nonStrikerBatsmanId;

    if (newOnStrike == null) {
      newOnStrike = batsmanId;
    } else {
      newNonStriker ??= batsmanId;
    }

    state = state.copyWith(
      onStrikeBatsmanId: newOnStrike,
      nonStrikerBatsmanId: newNonStriker,
      battedPlayerIds: newBatted,
      needsBatsmanSelection: false,
    );
  }

  // ── Select Opening Batsmen ────────────────────────────────────────

  void selectOpeningBatsmen(String strikerId, String nonStrikerId) {
    debugPrint('[SCORING] Opening batsmen: striker=$strikerId nonStriker=$nonStrikerId');
    final strikerName = _getPlayerName(strikerId);
    final nonStrikerName = _getPlayerName(nonStrikerId);

    final newBatted = Set<String>.from(state.battedPlayerIds)
      ..add(strikerId)
      ..add(nonStrikerId);

    state.batsmanStats.putIfAbsent(
      strikerId,
      () => BatsmanStats(playerId: strikerId, name: strikerName),
    );
    state.batsmanStats.putIfAbsent(
      nonStrikerId,
      () => BatsmanStats(playerId: nonStrikerId, name: nonStrikerName),
    );

    state = state.copyWith(
      onStrikeBatsmanId: strikerId,
      nonStrikerBatsmanId: nonStrikerId,
      battedPlayerIds: newBatted,
    );
  }

  // ── Start Second Innings ──────────────────────────────────────────

  Future<void> startSecondInnings() async {
    final firstInnings = state.innings1;
    if (firstInnings == null) return;

    final target = firstInnings.totalRuns + 1;

    // Complete first innings
    await _queueNotifier.saveEvent(
      matchId: state.matchId,
      action: 'innings',
      payload: {
        'matchId': state.matchId,
        'subAction': 'complete',
        'inningsId': firstInnings.id,
        'completedReason': 'completed',
      },
    );

    // Create second innings (batting/bowling teams swap)
    final newInningsId = _uuid.v4();

    await _queueNotifier.saveEvent(
      matchId: state.matchId,
      action: 'innings',
      payload: {
        'matchId': state.matchId,
        'subAction': 'create',
        'inningsNumber': 2,
        'battingTeamId': firstInnings.bowlingTeamId,
        'bowlingTeamId': firstInnings.battingTeamId,
        'target': target,
      },
    );

    final completedInnings1 = InningsModel(
      id: firstInnings.id,
      matchId: firstInnings.matchId,
      inningsNumber: 1,
      battingTeamId: firstInnings.battingTeamId,
      bowlingTeamId: firstInnings.bowlingTeamId,
      totalRuns: firstInnings.totalRuns,
      totalWickets: firstInnings.totalWickets,
      totalOvers: firstInnings.totalOvers,
      totalExtras: firstInnings.totalExtras,
      extrasWides: firstInnings.extrasWides,
      extrasNoBalls: firstInnings.extrasNoBalls,
      extrasByes: firstInnings.extrasByes,
      extrasLegByes: firstInnings.extrasLegByes,
      isCompleted: true,
      completedReason: 'completed',
    );

    final innings2 = InningsModel(
      id: newInningsId,
      matchId: state.matchId,
      inningsNumber: 2,
      battingTeamId: firstInnings.bowlingTeamId,
      bowlingTeamId: firstInnings.battingTeamId,
      target: target,
    );

    state = state.copyWith(
      currentInningsNumber: 2,
      currentInningsId: newInningsId,
      innings1: completedInnings1,
      innings2: innings2,
      currentOverNumber: 0,
      ballNumberInOver: 0,
      currentOverBalls: [],
      allBallEvents: [],
      batsmanStats: {},
      bowlerStats: {},
      battedPlayerIds: {},
      clearOnStrike: true,
      clearNonStriker: true,
      clearCurrentBowler: true,
      previousOverBowlerId: null,
      isOverComplete: false,
      isInningsComplete: false,
      isMatchComplete: false,
      needsBowlerSelection: true,
      needsBatsmanSelection: false,
    );
  }

  /// Complete the match.
  Future<void> completeMatch(String resultText) async {
    final currentInnings = state.currentInnings;
    if (currentInnings != null) {
      String reason = 'completed';
      if (state.totalWickets >=
          state.battingTeamPlayers.length - 1) {
        reason = 'all_out';
      } else if (state.currentInningsNumber == 2 &&
          state.target != null &&
          state.totalRuns >= state.target!) {
        reason = 'target_reached';
      }

      await _queueNotifier.saveEvent(
        matchId: state.matchId,
        action: 'innings',
        payload: {
          'matchId': state.matchId,
          'subAction': 'complete',
          'inningsId': currentInnings.id,
          'completedReason': reason,
        },
      );
    }

    state = state.copyWith(
      isMatchComplete: true,
      isInningsComplete: true,
    );
  }
}

// ─── GraphQL Query for restoring state ──────────────────────────────────────

const _fetchInningsAndBallsQuery = r'''
query FetchInningsAndBalls($matchId: uuid!) {
  innings(
    where: { match_id: { _eq: $matchId } }
    order_by: { innings_number: asc }
  ) {
    id
    match_id
    innings_number
    batting_team_id
    bowling_team_id
    total_runs
    total_wickets
    total_overs
    total_extras
    extras_wides
    extras_no_balls
    extras_byes
    extras_leg_byes
    target
    is_completed
    completed_reason
  }
  ball_events(
    where: { match_id: { _eq: $matchId } }
    order_by: { sequence_number: asc }
  ) {
    id
    match_id
    innings_id
    over_number
    ball_number
    sequence_number
    batsman_id
    non_striker_id
    bowler_id
    runs_scored
    is_boundary_four
    is_boundary_six
    is_wide
    is_no_ball
    is_bye
    is_leg_bye
    extra_runs
    is_wicket
    wicket_type
    dismissed_player_id
    fielder_id
    total_score
    total_wickets
    total_overs_display
    is_legal_ball
  }
}
''';

// ─── Riverpod Provider ──────────────────────────────────────────────────────

/// Provider family keyed by matchId. Requires initial params to be set
/// via [liveScoringParamsProvider] before use.
final liveScoringParamsProvider =
    StateProvider<LiveScoringState?>((ref) => null);

final liveScoringProvider =
    StateNotifierProvider<LiveScoringNotifier, LiveScoringState>((ref) {
  final params = ref.watch(liveScoringParamsProvider);
  if (params == null) {
    throw StateError(
        'liveScoringParamsProvider must be set before accessing liveScoringProvider');
  }

  final queueNotifier = ref.read(queueNotifierProvider.notifier);

  return LiveScoringNotifier(
    initialState: params,
    queueNotifier: queueNotifier,
  );
});

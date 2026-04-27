import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/point_event.dart';
import 'package:playstats/features/scoring/models/set_result.dart';

const _uuid = Uuid();

// ─── Volleyball Scoring State ──────────────────────────────────────────────

class VolleyballScoringState {
  final String matchId;
  final MatchConfig config;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;

  final int currentSet; // 1-based
  final int teamAScore; // current set score
  final int teamBScore;
  final int teamASetsWon;
  final int teamBSetsWon;
  final List<SetResult> completedSets;

  final bool isSetComplete;
  final bool isMatchComplete;
  final String? matchWinner; // teamId of winner
  final String? setWinner; // teamId of set winner (brief display)
  final int pointNumber; // total points in current set

  final bool isLoading;
  final String? error;

  const VolleyballScoringState({
    required this.matchId,
    required this.config,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    this.currentSet = 1,
    this.teamAScore = 0,
    this.teamBScore = 0,
    this.teamASetsWon = 0,
    this.teamBSetsWon = 0,
    this.completedSets = const [],
    this.isSetComplete = false,
    this.isMatchComplete = false,
    this.matchWinner,
    this.setWinner,
    this.pointNumber = 0,
    this.isLoading = false,
    this.error,
  });

  /// Total sets in this match format (e.g. best-of-5 = 5).
  int get totalSets => (config.setsToWin ?? 2) * 2 - 1;

  /// Whether the current set is the final (deciding) set.
  bool get isFinalSet => currentSet == totalSets;

  /// Required points for the current set.
  int get requiredPoints =>
      isFinalSet ? config.finalSetPoints : config.pointsPerSet;

  /// Winner's name if match is complete.
  String? get matchWinnerName {
    if (matchWinner == null) return null;
    return matchWinner == teamAId ? teamAName : teamBName;
  }

  /// Get team name by team id.
  String teamNameById(String teamId) {
    return teamId == teamAId ? teamAName : teamBName;
  }

  VolleyballScoringState copyWith({
    int? currentSet,
    int? teamAScore,
    int? teamBScore,
    int? teamASetsWon,
    int? teamBSetsWon,
    List<SetResult>? completedSets,
    bool? isSetComplete,
    bool? isMatchComplete,
    String? matchWinner,
    String? setWinner,
    int? pointNumber,
    bool? isLoading,
    String? error,
  }) {
    return VolleyballScoringState(
      matchId: matchId,
      config: config,
      teamAId: teamAId,
      teamAName: teamAName,
      teamBId: teamBId,
      teamBName: teamBName,
      currentSet: currentSet ?? this.currentSet,
      teamAScore: teamAScore ?? this.teamAScore,
      teamBScore: teamBScore ?? this.teamBScore,
      teamASetsWon: teamASetsWon ?? this.teamASetsWon,
      teamBSetsWon: teamBSetsWon ?? this.teamBSetsWon,
      completedSets: completedSets ?? this.completedSets,
      isSetComplete: isSetComplete ?? this.isSetComplete,
      isMatchComplete: isMatchComplete ?? this.isMatchComplete,
      matchWinner: matchWinner,
      setWinner: setWinner,
      pointNumber: pointNumber ?? this.pointNumber,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

// ─── Set Win / Match Win Detection ─────────────────────────────────────────

/// Check if a set has been won.
/// Score >= requiredPoints AND lead >= 2.
bool isSetWon(int scoreA, int scoreB, int setNumber, MatchConfig config) {
  final totalSets = (config.setsToWin ?? 2) * 2 - 1;
  final isFinalSet = setNumber == totalSets;
  final requiredPoints = isFinalSet ? config.finalSetPoints : config.pointsPerSet;
  final maxScore = max(scoreA, scoreB);
  final minScore = min(scoreA, scoreB);
  return maxScore >= requiredPoints && (maxScore - minScore) >= 2;
}

/// Check if match has been won.
bool isMatchWon(int setsWonA, int setsWonB, MatchConfig config) {
  return setsWonA >= (config.setsToWin ?? 2) ||
      setsWonB >= (config.setsToWin ?? 2);
}

// ─── Notifier ──────────────────────────────────────────────────────────────

class VolleyballScoringNotifier
    extends StateNotifier<VolleyballScoringState> {
  final Ref _ref;

  VolleyballScoringNotifier(this._ref, VolleyballScoringState initial)
      : super(initial);

  QueueNotifier get _queue =>
      _ref.read(queueNotifierProvider.notifier);

  /// Score a point for the given team. Optimistic local update first.
  Future<void> scorePoint(String scoringTeamId) async {
    if (state.isMatchComplete || state.isSetComplete) return;

    // 1. Optimistic local update
    final isTeamA = scoringTeamId == state.teamAId;
    final newScoreA = isTeamA ? state.teamAScore + 1 : state.teamAScore;
    final newScoreB = isTeamA ? state.teamBScore : state.teamBScore + 1;
    final newPointNumber = state.pointNumber + 1;

    // 2. Check set win
    final setWon = isSetWon(newScoreA, newScoreB, state.currentSet, state.config);

    int newSetsWonA = state.teamASetsWon;
    int newSetsWonB = state.teamBSetsWon;
    String? newSetWinner;
    bool newIsSetComplete = false;
    bool newIsMatchComplete = false;
    String? newMatchWinner;
    List<SetResult> newCompletedSets = List.from(state.completedSets);

    if (setWon) {
      newIsSetComplete = true;
      newSetWinner = scoringTeamId;

      if (isTeamA) {
        newSetsWonA++;
      } else {
        newSetsWonB++;
      }

      // Record set result
      newCompletedSets.add(SetResult(
        id: _uuid.v4(),
        matchId: state.matchId,
        setOrGameNumber: state.currentSet,
        teamAFinalScore: newScoreA,
        teamBFinalScore: newScoreB,
        winnerTeamId: scoringTeamId,
      ));

      // 3. Check match win
      if (isMatchWon(newSetsWonA, newSetsWonB, state.config)) {
        newIsMatchComplete = true;
        newMatchWinner = scoringTeamId;
      }
    }

    state = state.copyWith(
      teamAScore: newScoreA,
      teamBScore: newScoreB,
      teamASetsWon: newSetsWonA,
      teamBSetsWon: newSetsWonB,
      completedSets: newCompletedSets,
      isSetComplete: newIsSetComplete,
      isMatchComplete: newIsMatchComplete,
      matchWinner: newMatchWinner,
      setWinner: newSetWinner,
      pointNumber: newPointNumber,
    );

    // 4. Queue event via saveEvent (fire-and-forget for responsiveness)
    _queue.saveEvent(
      matchId: state.matchId,
      action: 'point',
      payload: {
        'matchId': state.matchId,
        'setOrGameNumber': state.currentSet,
        'scoringTeamId': scoringTeamId,
        'pointType': 'rally',
      },
    );
  }

  /// Advance to the next set after a set win.
  void startNextSet() {
    if (state.isMatchComplete) return;

    state = state.copyWith(
      currentSet: state.currentSet + 1,
      teamAScore: 0,
      teamBScore: 0,
      isSetComplete: false,
      setWinner: null,
      pointNumber: 0,
    );
  }

  /// Undo the last point scored in the current set.
  Future<void> undoLastPoint() async {
    if (state.pointNumber == 0 && state.completedSets.isEmpty) return;

    // If the set just completed, undo that completion first
    if (state.isSetComplete) {
      final lastSet = state.completedSets.isNotEmpty
          ? state.completedSets.last
          : null;

      if (lastSet != null &&
          lastSet.setOrGameNumber == state.currentSet) {
        final restoredSets = List<SetResult>.from(state.completedSets)
          ..removeLast();

        // Undo the sets-won increment
        int setsA = state.teamASetsWon;
        int setsB = state.teamBSetsWon;
        if (lastSet.winnerTeamId == state.teamAId) {
          setsA--;
        } else {
          setsB--;
        }

        // Determine which team scored the winning point
        int newScoreA, newScoreB;
        if (lastSet.winnerTeamId == state.teamAId) {
          newScoreA = lastSet.teamAFinalScore - 1;
          newScoreB = lastSet.teamBFinalScore;
        } else {
          newScoreA = lastSet.teamAFinalScore;
          newScoreB = lastSet.teamBFinalScore - 1;
        }

        state = state.copyWith(
          teamAScore: newScoreA,
          teamBScore: newScoreB,
          teamASetsWon: setsA,
          teamBSetsWon: setsB,
          completedSets: restoredSets,
          isSetComplete: false,
          isMatchComplete: false,
          matchWinner: null,
          setWinner: null,
          pointNumber: state.pointNumber > 0 ? state.pointNumber - 1 : 0,
        );
      }
    } else if (state.pointNumber > 0) {
      // Simple undo: decrement the last scored team's score
      // We don't track which team scored last locally beyond the point number,
      // so we rely on the API undo response for correction.
      // For now, queue the undo and let the server reconcile.
      // Locally, we can't determine who scored last without a full event list,
      // so we'll fetch from server after undo.
      state = state.copyWith(isLoading: true);

      try {
        await _queue.saveEvent(
          matchId: state.matchId,
          action: 'undo-point',
          payload: {
            'matchId': state.matchId,
            'setOrGameNumber': state.currentSet,
          },
        );

        // Restore from server to get accurate state
        await restoreFromServer();
      } catch (e) {
        debugPrint('[VOLLEYBALL] Undo error: $e');
        state = state.copyWith(
          isLoading: false,
          error: 'Failed to undo: $e',
        );
      }
    }
  }

  /// Restore state from the server (e.g. on app resume).
  Future<void> restoreFromServer() async {
    state = state.copyWith(isLoading: true);

    try {
      final data = await GraphQLService.query(
        _getVolleyballStateQuery,
        variables: {'matchId': state.matchId},
      );

      // Parse point events
      final pointEventsRaw =
          data['point_events'] as List<dynamic>? ?? [];
      final pointEvents = pointEventsRaw
          .map((e) => PointEvent.fromJson(e as Map<String, dynamic>))
          .toList();

      // Parse set results
      final setResultsRaw =
          data['set_results'] as List<dynamic>? ?? [];
      final setResults = setResultsRaw
          .map((e) => SetResult.fromJson(e as Map<String, dynamic>))
          .toList();

      // Compute current state from server data
      int setsWonA = 0;
      int setsWonB = 0;
      for (final sr in setResults) {
        if (sr.winnerTeamId == state.teamAId) {
          setsWonA++;
        } else {
          setsWonB++;
        }
      }

      // Current set number is completed sets + 1
      final currentSetNum = setResults.length + 1;

      // Get current set scores from latest point event in current set
      int currentScoreA = 0;
      int currentScoreB = 0;
      int currentPointNum = 0;
      final currentSetEvents = pointEvents
          .where((pe) => pe.setOrGameNumber == currentSetNum)
          .toList();
      if (currentSetEvents.isNotEmpty) {
        final lastEvent = currentSetEvents.last;
        currentScoreA = lastEvent.teamAScore;
        currentScoreB = lastEvent.teamBScore;
        currentPointNum = currentSetEvents.length;
      }

      // Check if match is already won
      final matchComplete =
          isMatchWon(setsWonA, setsWonB, state.config);
      String? winner;
      if (matchComplete) {
        winner = setsWonA >= (state.config.setsToWin ?? 2)
            ? state.teamAId
            : state.teamBId;
      }

      state = state.copyWith(
        currentSet: currentSetNum,
        teamAScore: currentScoreA,
        teamBScore: currentScoreB,
        teamASetsWon: setsWonA,
        teamBSetsWon: setsWonB,
        completedSets: setResults,
        isSetComplete: false,
        isMatchComplete: matchComplete,
        matchWinner: winner,
        setWinner: null,
        pointNumber: currentPointNum,
        isLoading: false,
        error: null,
      );

      debugPrint(
          '[VOLLEYBALL] Restored: Set $currentSetNum, '
          'Score $currentScoreA-$currentScoreB, '
          'Sets $setsWonA-$setsWonB');
    } catch (e) {
      debugPrint('[VOLLEYBALL] Restore error: $e');
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to restore: $e',
      );
    }
  }
}

// ─── GraphQL Query ─────────────────────────────────────────────────────────

const _getVolleyballStateQuery = r'''
query GetVolleyballState($matchId: uuid!) {
  point_events(
    where: { match_id: { _eq: $matchId } }
    order_by: { point_number: asc, set_or_game_number: asc }
  ) {
    id
    match_id
    set_or_game_number
    point_number
    scoring_team_id
    team_a_score
    team_b_score
    is_set_point
    is_match_point
    serving_team_id
    point_type
  }
  set_results(
    where: { match_id: { _eq: $matchId } }
    order_by: { set_or_game_number: asc }
  ) {
    id
    match_id
    set_or_game_number
    team_a_final_score
    team_b_final_score
    winner_team_id
  }
}
''';

// ─── Riverpod Provider ─────────────────────────────────────────────────────

/// Family provider keyed by matchId. Create via:
///   ref.read(volleyballScoringProvider(matchId).notifier)
///
/// Initialize by calling the provider with an initial state, or use
/// the [volleyballScoringProvider] after setting up initial state.
final volleyballScoringProvider = StateNotifierProvider.family<
    VolleyballScoringNotifier,
    VolleyballScoringState,
    String>(
  (ref, matchId) {
    // This will be overridden when the screen provides the initial state.
    // Returning a placeholder; the screen MUST override via
    // ProviderScope or call restoreFromServer().
    throw UnimplementedError(
      'volleyballScoringProvider must be overridden with initial state. '
      'Use volleyballScoringNotifierProvider instead.',
    );
  },
);

/// A simpler approach: a single provider initialized by the scoring screen.
/// The screen creates the notifier and passes it via ProviderScope override
/// or uses this auto-dispose provider.
final volleyballScoringNotifierProvider = StateNotifierProvider.autoDispose<
    VolleyballScoringNotifier, VolleyballScoringState>(
  (ref) {
    // Placeholder — the scoring screen must override this.
    throw UnimplementedError(
      'volleyballScoringNotifierProvider must be overridden '
      'with ProviderScope.',
    );
  },
);

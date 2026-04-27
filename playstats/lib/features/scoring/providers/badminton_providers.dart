import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/set_result.dart';

const _uuid = Uuid();

// ─── Point History Entry ───────────────────────────────────────────────────

/// A single point event stored locally for undo support.
class BadmintonPointEntry {
  final String id;
  final int gameNumber;
  final String scoringTeamId;
  final String servingTeamId;
  final int teamAScoreAfter;
  final int teamBScoreAfter;

  const BadmintonPointEntry({
    required this.id,
    required this.gameNumber,
    required this.scoringTeamId,
    required this.servingTeamId,
    required this.teamAScoreAfter,
    required this.teamBScoreAfter,
  });
}

// ─── Badminton Scoring State ───────────────────────────────────────────────

class BadmintonScoringState {
  final String matchId;
  final MatchConfig config;
  final String teamAId;
  final String teamAName;
  final String teamBId;
  final String teamBName;

  final int currentGame; // 1, 2, or 3
  final int teamAScore;
  final int teamBScore;
  final int teamAGamesWon;
  final int teamBGamesWon;
  final List<SetResult> completedGames;
  final String? servingTeamId;

  final bool isGameComplete;
  final bool isMatchComplete;
  final bool isAtInterval; // when leading score reaches 11
  final String? matchWinner; // teamId of match winner

  final List<BadmintonPointEntry> pointHistory;
  final bool isLoading;

  const BadmintonScoringState({
    required this.matchId,
    required this.config,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
    this.currentGame = 1,
    this.teamAScore = 0,
    this.teamBScore = 0,
    this.teamAGamesWon = 0,
    this.teamBGamesWon = 0,
    this.completedGames = const [],
    this.servingTeamId,
    this.isGameComplete = false,
    this.isMatchComplete = false,
    this.isAtInterval = false,
    this.matchWinner,
    this.pointHistory = const [],
    this.isLoading = false,
  });

  BadmintonScoringState copyWith({
    String? matchId,
    MatchConfig? config,
    String? teamAId,
    String? teamAName,
    String? teamBId,
    String? teamBName,
    int? currentGame,
    int? teamAScore,
    int? teamBScore,
    int? teamAGamesWon,
    int? teamBGamesWon,
    List<SetResult>? completedGames,
    String? servingTeamId,
    bool? isGameComplete,
    bool? isMatchComplete,
    bool? isAtInterval,
    String? matchWinner,
    List<BadmintonPointEntry>? pointHistory,
    bool? isLoading,
  }) {
    return BadmintonScoringState(
      matchId: matchId ?? this.matchId,
      config: config ?? this.config,
      teamAId: teamAId ?? this.teamAId,
      teamAName: teamAName ?? this.teamAName,
      teamBId: teamBId ?? this.teamBId,
      teamBName: teamBName ?? this.teamBName,
      currentGame: currentGame ?? this.currentGame,
      teamAScore: teamAScore ?? this.teamAScore,
      teamBScore: teamBScore ?? this.teamBScore,
      teamAGamesWon: teamAGamesWon ?? this.teamAGamesWon,
      teamBGamesWon: teamBGamesWon ?? this.teamBGamesWon,
      completedGames: completedGames ?? this.completedGames,
      servingTeamId: servingTeamId ?? this.servingTeamId,
      isGameComplete: isGameComplete ?? this.isGameComplete,
      isMatchComplete: isMatchComplete ?? this.isMatchComplete,
      isAtInterval: isAtInterval ?? this.isAtInterval,
      matchWinner: matchWinner ?? this.matchWinner,
      pointHistory: pointHistory ?? this.pointHistory,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  /// Total points played in the current game.
  int get totalPoints => teamAScore + teamBScore;

  /// Get the serving player/team name.
  String get servingName {
    if (servingTeamId == teamAId) return teamAName;
    if (servingTeamId == teamBId) return teamBName;
    return '';
  }
}

// ─── Game Win Detection ────────────────────────────────────────────────────

/// Check if a game has been won.
///
/// Rules:
/// - Normal win: score >= pointsPerGame (default 21) AND lead >= 2
/// - Hard cap: first to 30 wins regardless of lead
bool isGameWon(int scoreA, int scoreB, int pointsPerGame) {
  final maxScore = max(scoreA, scoreB);
  final minScore = min(scoreA, scoreB);

  // Hard cap at 30
  if (maxScore >= 30) return true;

  // Normal win: reached target and has 2-point lead
  return maxScore >= pointsPerGame && (maxScore - minScore) >= 2;
}

/// Check if either player is at the interval (leading score first reaches 11).
bool checkInterval(int scoreA, int scoreB) {
  return (scoreA == 11 && scoreB < 11) || (scoreB == 11 && scoreA < 11);
}

// ─── Badminton Scoring Notifier ────────────────────────────────────────────

class BadmintonScoringNotifier extends StateNotifier<BadmintonScoringState> {
  final Ref _ref;

  BadmintonScoringNotifier(this._ref, BadmintonScoringState initial)
      : super(initial);

  /// Score a point for the given team.
  ///
  /// In badminton, the winner of each rally serves next.
  Future<void> scorePoint(String scoringTeamId) async {
    if (state.isMatchComplete || state.isGameComplete) return;

    final isTeamA = scoringTeamId == state.teamAId;
    final newAScore = isTeamA ? state.teamAScore + 1 : state.teamAScore;
    final newBScore = isTeamA ? state.teamBScore : state.teamBScore + 1;
    final pointsPerGame = state.config.pointsPerGame;

    // Service: winner of rally serves next
    final newServingTeamId = scoringTeamId;

    // Interval check
    final atInterval = checkInterval(newAScore, newBScore);

    // Game win check
    final gameWon = isGameWon(newAScore, newBScore, pointsPerGame);
    final gameWinnerId = gameWon
        ? (newAScore > newBScore ? state.teamAId : state.teamBId)
        : null;

    // Record the point in history
    final pointEntry = BadmintonPointEntry(
      id: _uuid.v4(),
      gameNumber: state.currentGame,
      scoringTeamId: scoringTeamId,
      servingTeamId: newServingTeamId,
      teamAScoreAfter: newAScore,
      teamBScoreAfter: newBScore,
    );

    // Check for set/match point flags
    final isSetPoint = gameWon;
    var isMatchPoint = false;
    var newAGamesWon = state.teamAGamesWon;
    var newBGamesWon = state.teamBGamesWon;
    List<SetResult> newCompletedGames = List.from(state.completedGames);
    String? matchWinner;

    if (gameWon) {
      if (gameWinnerId == state.teamAId) {
        newAGamesWon++;
      } else {
        newBGamesWon++;
      }

      // Record completed game
      newCompletedGames.add(SetResult(
        id: _uuid.v4(),
        matchId: state.matchId,
        setOrGameNumber: state.currentGame,
        teamAFinalScore: newAScore,
        teamBFinalScore: newBScore,
        winnerTeamId: gameWinnerId!,
      ));

      // Check match win
      final gamesToWin = state.config.gamesToWin;
      if (newAGamesWon >= gamesToWin) {
        matchWinner = state.teamAId;
        isMatchPoint = true;
      } else if (newBGamesWon >= gamesToWin) {
        matchWinner = state.teamBId;
        isMatchPoint = true;
      }
    }

    // Optimistic update
    state = state.copyWith(
      teamAScore: newAScore,
      teamBScore: newBScore,
      servingTeamId: newServingTeamId,
      isAtInterval: atInterval,
      isGameComplete: gameWon,
      teamAGamesWon: newAGamesWon,
      teamBGamesWon: newBGamesWon,
      completedGames: newCompletedGames,
      isMatchComplete: matchWinner != null,
      matchWinner: matchWinner,
      pointHistory: [...state.pointHistory, pointEntry],
    );

    // Queue the point event
    await _ref.read(queueNotifierProvider.notifier).saveEvent(
      matchId: state.matchId,
      action: 'point',
      payload: {
        'matchId': state.matchId,
        'setOrGameNumber': state.currentGame,
        'scoringTeamId': scoringTeamId,
        'servingTeamId': newServingTeamId,
        'teamAScore': newAScore,
        'teamBScore': newBScore,
        'isSetPoint': isSetPoint,
        'isMatchPoint': isMatchPoint,
      },
    );

    debugPrint(
      '[BADMINTON] Point: $newAScore-$newBScore '
      '(Game ${state.currentGame}, serving: $newServingTeamId'
      '${gameWon ? ", GAME WON by $gameWinnerId" : ""}'
      '${matchWinner != null ? ", MATCH WON" : ""})',
    );
  }

  /// Advance to the next game after a game has been completed.
  void startNextGame() {
    if (state.isMatchComplete) return;
    if (!state.isGameComplete) return;

    state = state.copyWith(
      currentGame: state.currentGame + 1,
      teamAScore: 0,
      teamBScore: 0,
      isGameComplete: false,
      isAtInterval: false,
      // In badminton, the loser of the previous game serves first in the next
      servingTeamId: _loserOfLastGame(),
    );
  }

  /// Get the team that lost the last completed game (they serve first next).
  String _loserOfLastGame() {
    if (state.completedGames.isEmpty) return state.servingTeamId ?? state.teamAId;
    final lastGame = state.completedGames.last;
    return lastGame.winnerTeamId == state.teamAId
        ? state.teamBId
        : state.teamAId;
  }

  /// Undo the last point scored.
  Future<void> undoLastPoint() async {
    if (state.pointHistory.isEmpty) return;

    final history = List<BadmintonPointEntry>.from(state.pointHistory);
    history.removeLast();

    // If we're undoing a game-winning point, need to reverse game state
    if (state.isGameComplete) {
      // Remove the last completed game
      final games = List<SetResult>.from(state.completedGames);
      if (games.isNotEmpty) {
        final removedGame = games.removeLast();
        var newAGamesWon = state.teamAGamesWon;
        var newBGamesWon = state.teamBGamesWon;
        if (removedGame.winnerTeamId == state.teamAId) {
          newAGamesWon--;
        } else {
          newBGamesWon--;
        }

        state = state.copyWith(
          teamAGamesWon: newAGamesWon,
          teamBGamesWon: newBGamesWon,
          completedGames: games,
          isGameComplete: false,
          isMatchComplete: false,
          matchWinner: null,
        );
      }
    }

    // Restore scores to the state before the last point
    if (history.isNotEmpty) {
      final prev = history.last;
      state = state.copyWith(
        teamAScore: prev.teamAScoreAfter,
        teamBScore: prev.teamBScoreAfter,
        servingTeamId: prev.servingTeamId,
        isAtInterval: checkInterval(prev.teamAScoreAfter, prev.teamBScoreAfter),
        pointHistory: history,
        isGameComplete: false,
        isMatchComplete: false,
        matchWinner: null,
      );
    } else {
      // No more points, reset to 0-0
      state = state.copyWith(
        teamAScore: 0,
        teamBScore: 0,
        servingTeamId: state.servingTeamId,
        isAtInterval: false,
        pointHistory: history,
        isGameComplete: false,
        isMatchComplete: false,
        matchWinner: null,
      );
    }

    // Queue the undo event
    await _ref.read(queueNotifierProvider.notifier).saveEvent(
      matchId: state.matchId,
      action: 'undo-point',
      payload: {
        'matchId': state.matchId,
        'setOrGameNumber': state.currentGame,
      },
    );

    debugPrint(
      '[BADMINTON] Undo: score now ${state.teamAScore}-${state.teamBScore} '
      '(Game ${state.currentGame})',
    );
  }

  /// Restore state from server (for resuming a match).
  Future<void> restoreFromServer() async {
    state = state.copyWith(isLoading: true);

    try {
      final data = await GraphQLService.query(
        _getPointEventsQuery,
        variables: {'matchId': state.matchId},
      );

      final pointEvents = data['point_events'] as List? ?? [];
      final setResults = data['set_results'] as List? ?? [];

      // Rebuild completed games
      final completedGames = setResults
          .map((s) => SetResult.fromJson(s as Map<String, dynamic>))
          .toList();

      int aGamesWon = 0;
      int bGamesWon = 0;
      for (final g in completedGames) {
        if (g.winnerTeamId == state.teamAId) {
          aGamesWon++;
        } else {
          bGamesWon++;
        }
      }

      // Determine current game number
      final currentGame = completedGames.length + 1;

      // Get points for the current game
      final currentGamePoints = pointEvents
          .cast<Map<String, dynamic>>()
          .where((p) => (p['set_or_game_number'] as int) == currentGame)
          .toList();

      int aScore = 0;
      int bScore = 0;
      String? servingTeamId;
      final history = <BadmintonPointEntry>[];

      for (final p in currentGamePoints) {
        aScore = (p['team_a_score'] as int?) ?? 0;
        bScore = (p['team_b_score'] as int?) ?? 0;
        servingTeamId = p['serving_team_id'] as String?;

        history.add(BadmintonPointEntry(
          id: p['id'] as String,
          gameNumber: currentGame,
          scoringTeamId: p['scoring_team_id'] as String,
          servingTeamId: servingTeamId ?? state.teamAId,
          teamAScoreAfter: aScore,
          teamBScoreAfter: bScore,
        ));
      }

      // Check match completion
      final gamesToWin = state.config.gamesToWin;
      final isMatchComplete =
          aGamesWon >= gamesToWin || bGamesWon >= gamesToWin;

      state = state.copyWith(
        currentGame: currentGame,
        teamAScore: aScore,
        teamBScore: bScore,
        teamAGamesWon: aGamesWon,
        teamBGamesWon: bGamesWon,
        completedGames: completedGames,
        servingTeamId: servingTeamId ?? state.teamAId,
        isAtInterval: checkInterval(aScore, bScore),
        isGameComplete:
            isGameWon(aScore, bScore, state.config.pointsPerGame),
        isMatchComplete: isMatchComplete,
        matchWinner: isMatchComplete
            ? (aGamesWon >= gamesToWin ? state.teamAId : state.teamBId)
            : null,
        pointHistory: history,
        isLoading: false,
      );

      debugPrint(
        '[BADMINTON] Restored: Game $currentGame, '
        'Score $aScore-$bScore, Games $aGamesWon-$bGamesWon',
      );
    } catch (e) {
      debugPrint('[BADMINTON] Restore failed: $e');
      state = state.copyWith(isLoading: false);
    }
  }

  /// Set the initial serving team (e.g., from a coin toss).
  void setInitialServer(String teamId) {
    state = state.copyWith(servingTeamId: teamId);
  }
}

// ─── GraphQL Query ─────────────────────────────────────────────────────────

const _getPointEventsQuery = r'''
query GetBadmintonState($matchId: uuid!) {
  point_events(
    where: { match_id: { _eq: $matchId } }
    order_by: { point_number: asc }
  ) {
    id
    set_or_game_number
    point_number
    scoring_team_id
    team_a_score
    team_b_score
    serving_team_id
    is_set_point
    is_match_point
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

// ─── Providers ─────────────────────────────────────────────────────────────

/// Holds the initial parameters for the badminton scoring screen.
/// Set once when the screen initializes.
final badmintonScoringParamsProvider =
    StateProvider<BadmintonScoringState?>((ref) => null);

/// The main scoring notifier provider.
/// Depends on [badmintonScoringParamsProvider] for initial state.
final badmintonScoringProvider = StateNotifierProvider<
    BadmintonScoringNotifier, BadmintonScoringState>((ref) {
  final params = ref.watch(badmintonScoringParamsProvider);

  final initial = params ??
      BadmintonScoringState(
        matchId: '',
        config: const MatchConfig(
          id: '',
          matchId: '',
          sportType: 'badminton',
        ),
        teamAId: '',
        teamAName: '',
        teamBId: '',
        teamBName: '',
      );

  return BadmintonScoringNotifier(ref, initial);
});

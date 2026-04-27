import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/match_config.dart';
import 'package:playstats/features/scoring/models/set_result.dart';
import 'package:playstats/features/scoring/models/innings_model.dart';
import 'package:playstats/features/scoring/models/match_player.dart';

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

const _getSetResultsQuery = r'''
query GetSetResults($matchId: uuid!) {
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

const _getInningsQuery = r'''
query GetMatchInnings($matchId: uuid!) {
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

// ─── Providers ─────────────────────────────────────────────────────────────

/// Fetch match config for a given match.
/// Returns null if no config exists (match not yet set up).
final matchConfigProvider =
    FutureProvider.family<MatchConfig?, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _getMatchConfigQuery,
      variables: {'matchId': matchId},
    );
    final configs = data['match_config'] as List? ?? [];
    if (configs.isEmpty) return null;
    return MatchConfig.fromJson(configs[0] as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

/// Fetch set results for volleyball/badminton matches.
final matchSetResultsProvider =
    FutureProvider.family<List<SetResult>, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _getSetResultsQuery,
      variables: {'matchId': matchId},
    );
    final results = data['set_results'] as List? ?? [];
    return results
        .map((r) => SetResult.fromJson(r as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return [];
  }
});

/// Fetch innings for cricket matches (read-only).
final matchInningsReadProvider =
    FutureProvider.family<List<InningsModel>, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _getInningsQuery,
      variables: {'matchId': matchId},
    );
    final innings = data['innings'] as List? ?? [];
    return innings
        .map((i) => InningsModel.fromJson(i as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return [];
  }
});

/// Fetch match players for a match (read-only).
final matchPlayersReadProvider =
    FutureProvider.family<List<MatchPlayer>, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _getMatchPlayersQuery,
      variables: {'matchId': matchId},
    );
    final players = data['match_players'] as List? ?? [];
    return players.map((p) {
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
  } catch (_) {
    return [];
  }
});

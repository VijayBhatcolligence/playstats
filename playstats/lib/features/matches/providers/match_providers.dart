import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/auth/auth_service.dart';
import 'package:playstats/core/graphql/graphql_service.dart';

// ─── Data models ────────────────────────────────────────────────────────────

class MatchScoreRow {
  final String id;
  final int inningsOrSet;
  final String? teamAScore;
  final String? teamBScore;
  final String? liveNote;
  final String? result;
  final bool isCurrent;

  const MatchScoreRow({
    required this.id,
    required this.inningsOrSet,
    this.teamAScore,
    this.teamBScore,
    this.liveNote,
    this.result,
    this.isCurrent = false,
  });

  factory MatchScoreRow.fromJson(Map<String, dynamic> json) {
    return MatchScoreRow(
      id: json['id'] as String,
      inningsOrSet: json['innings_or_set'] as int? ?? 1,
      teamAScore: json['team_a_score'] as String?,
      teamBScore: json['team_b_score'] as String?,
      liveNote: json['live_note'] as String?,
      result: json['result'] as String?,
      isCurrent: json['is_current'] as bool? ?? false,
    );
  }
}

class MatchDetailData {
  final String id;
  final String status;
  final String? round;
  final int? matchNumber;
  final String? winnerTeamId;
  final String tournamentId;
  final String tournamentName;
  final String tournamentFormat;
  final String createdBy;
  final String sportName;
  final Map<String, dynamic> teamA;
  final Map<String, dynamic> teamB;
  final List<MatchScoreRow> scores;
  final Map<String, dynamic>? metadata;

  const MatchDetailData({
    required this.id,
    required this.status,
    this.round,
    this.matchNumber,
    this.winnerTeamId,
    required this.tournamentId,
    required this.tournamentName,
    required this.tournamentFormat,
    required this.createdBy,
    required this.sportName,
    required this.teamA,
    required this.teamB,
    required this.scores,
    this.metadata,
  });

  String get teamAName => teamA['name'] as String? ?? 'TBD';
  String get teamBName => teamB['name'] as String? ?? 'TBD';
  String get teamAId => teamA['id'] as String? ?? '';
  String get teamBId => teamB['id'] as String? ?? '';

  factory MatchDetailData.fromJson(Map<String, dynamic> json) {
    final tournament = json['tournament'] as Map<String, dynamic>? ?? {};
    final scoresJson = json['scores'] as List? ?? [];

    return MatchDetailData(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'upcoming',
      round: json['round'] as String?,
      matchNumber: json['match_number'] as int?,
      winnerTeamId: json['winner_team_id'] as String?,
      tournamentId: json['tournament_id'] as String? ??
          tournament['id'] as String? ??
          '',
      tournamentName: tournament['name'] as String? ?? '',
      tournamentFormat: tournament['format'] as String? ?? '',
      createdBy: tournament['created_by'] as String? ?? '',
      sportName: tournament['sport']?['name'] as String? ?? 'cricket',
      teamA: json['team_a'] as Map<String, dynamic>? ?? {'id': '', 'name': 'TBD'},
      teamB: json['team_b'] as Map<String, dynamic>? ?? {'id': '', 'name': 'TBD'},
      scores: scoresJson
          .map((s) => MatchScoreRow.fromJson(s as Map<String, dynamic>))
          .toList(),
      metadata: json['metadata'] is Map<String, dynamic>
          ? json['metadata'] as Map<String, dynamic>
          : null,
    );
  }
}

// ─── GraphQL queries ────────────────────────────────────────────────────────

const _matchDetailQuery = r'''
query GetMatchDetail($matchId: uuid!) {
  matches_by_pk(id: $matchId) {
    id
    status
    round
    match_number
    winner_team_id
    metadata
    tournament_id
    tournament {
      id
      name
      format
      created_by
      sport { name }
    }
    team_a { id name metadata }
    team_b { id name metadata }
    scores(order_by: { innings_or_set: asc }) {
      id
      innings_or_set
      team_a_score
      team_b_score
      live_note
      result
      is_current
    }
  }
}
''';

const _checkAdminQuery = r'''
query CheckScoreAdmin($tournamentId: uuid!, $userId: uuid!) {
  tournaments_by_pk(id: $tournamentId) {
    id
    created_by
  }
  tournament_admins(
    where: {
      tournament_id: { _eq: $tournamentId }
      user_id: { _eq: $userId }
    }
  ) {
    user_id
  }
}
''';

// ─── Providers ──────────────────────────────────────────────────────────────

/// Fetch single match detail by ID.
final matchDetailProvider =
    FutureProvider.family<MatchDetailData?, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _matchDetailQuery,
      variables: {'matchId': matchId},
    );
    final json = data['matches_by_pk'];
    if (json == null) return null;
    return MatchDetailData.fromJson(json as Map<String, dynamic>);
  } catch (e) {
    debugPrint('[MATCH-DETAIL] Error: $e');
    return null;
  }
});

/// Check if current user is a score admin for the given tournament.
/// Returns true if the user is the tournament creator or a tournament_admin.
final isScoreAdminProvider =
    FutureProvider.family<bool, String>((ref, tournamentId) async {
  try {
    final userId = await AuthService().getUserId();
    debugPrint('[SCORE-ADMIN] Checking: userId=$userId, tournamentId=$tournamentId');
    if (userId == null) {
      debugPrint('[SCORE-ADMIN] No userId, returning false');
      return false;
    }

    final data = await GraphQLService.query(
      _checkAdminQuery,
      variables: {'tournamentId': tournamentId, 'userId': userId},
    );

    final tournament = data['tournaments_by_pk'] as Map<String, dynamic>?;
    debugPrint('[SCORE-ADMIN] tournament=$tournament');
    if (tournament == null) {
      debugPrint('[SCORE-ADMIN] Tournament not found, returning false');
      return false;
    }

    // Check if creator
    if (tournament['created_by'] == userId) {
      debugPrint('[SCORE-ADMIN] User is creator, returning true');
      return true;
    }

    // Check if in tournament_admins
    final admins = data['tournament_admins'] as List? ?? [];
    debugPrint('[SCORE-ADMIN] admins count=${admins.length}');
    return admins.isNotEmpty;
  } catch (e) {
    debugPrint('[SCORE-ADMIN] Error: $e');
    return false;
  }
});

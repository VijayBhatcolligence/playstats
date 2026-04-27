import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/graphql/graphql_service.dart';

// ─── Data model for a single match_scores row ─────────────────────────────
class MatchScoreData {
  final String id;
  final int inningsOrSet;
  final String? teamAScore;
  final String? teamBScore;
  final String? liveNote;
  final String? result;
  final bool isCurrent;

  const MatchScoreData({
    required this.id,
    required this.inningsOrSet,
    this.teamAScore,
    this.teamBScore,
    this.liveNote,
    this.result,
    this.isCurrent = false,
  });

  factory MatchScoreData.fromJson(Map<String, dynamic> json) {
    return MatchScoreData(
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

// ─── GraphQL query ─────────────────────────────────────────────────────────
const _getMatchScoresQuery = r'''
query GetMatchScores($matchId: uuid!) {
  match_scores(
    where: { match_id: { _eq: $matchId } }
    order_by: { innings_or_set: asc }
  ) {
    id
    innings_or_set
    team_a_score
    team_b_score
    live_note
    result
    is_current
  }
}
''';

// ─── Providers ─────────────────────────────────────────────────────────────

/// Which innings/set is currently selected in the UI (1-based).
final currentInningsProvider = StateProvider<int>((ref) => 1);

/// Fetches existing scores for a match from the backend.
final matchScoresProvider =
    FutureProvider.family<List<MatchScoreData>, String>((ref, matchId) async {
  try {
    final data = await GraphQLService.query(
      _getMatchScoresQuery,
      variables: {'matchId': matchId},
    );
    final scores = data['match_scores'] as List? ?? [];
    debugPrint(
        '[SCORING] Loaded ${scores.length} score rows for match $matchId');
    return scores
        .map((s) => MatchScoreData.fromJson(s as Map<String, dynamic>))
        .toList();
  } catch (e) {
    debugPrint('[SCORING] Error loading scores: $e');
    return [];
  }
});

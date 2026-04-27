import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/auth/auth_service.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/dashboard/widgets/match_card.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

// ─── Live matches from real data ─────────────────────────────────────────

const _liveMatchesQuery = r'''
query LiveMatches($sportId: uuid!) {
  matches(
    where: {
      status: { _eq: "live" }
      tournament: { sport_id: { _eq: $sportId } }
    }
    order_by: { created_at: desc }
    limit: 10
  ) {
    id
    status
    round
    match_number
    metadata
    team_a { id name }
    team_b { id name }
    scores(order_by: { innings_or_set: desc }, limit: 1) {
      team_a_score
      team_b_score
      live_note
    }
    tournament { id name format }
  }
}
''';

const _myMatchesQuery = r'''
query MyMatches($sportId: uuid!, $userId: uuid!) {
  matches(
    where: {
      tournament: {
        sport_id: { _eq: $sportId }
        created_by: { _eq: $userId }
      }
    }
    order_by: { created_at: desc }
    limit: 20
  ) {
    id
    status
    round
    match_number
    scheduled_at
    winner_team_id
    metadata
    team_a { id name }
    team_b { id name }
    scores(order_by: { innings_or_set: desc }, limit: 1) {
      team_a_score
      team_b_score
      result
    }
    tournament { id name format }
  }
}
''';

/// Live matches provider — real data from Nhost
final liveMatchesProvider = FutureProvider<List<MatchCardData>>((ref) async {
  ref.keepAlive();
  final sport = ref.watch(sportProvider);
  final sportId = SportIds.fromSport(sport);

  try {
    final data = await GraphQLService.query(
      _liveMatchesQuery,
      variables: {'sportId': sportId},
    );

    final matches = data['matches'] as List? ?? [];
    return matches.map((m) {
      final map = m as Map<String, dynamic>;
      final scores = (map['scores'] as List?)?.isNotEmpty == true
          ? map['scores'][0] as Map<String, dynamic>
          : null;

      return MatchCardData(
        matchId: map['id'] as String?,
        team1: (map['team_a'] as Map<String, dynamic>?)?['name'] as String? ?? 'TBD',
        team2: (map['team_b'] as Map<String, dynamic>?)?['name'] as String? ?? 'TBD',
        score1: scores?['team_a_score'] as String? ?? '',
        score2: scores?['team_b_score'] as String? ?? '',
        subtitle: (map['tournament'] as Map<String, dynamic>?)?['name'] as String? ?? '',
        status: MatchStatus.live,
      );
    }).toList();
  } catch (_) {
    return [];
  }
});

/// My matches provider — real data from Nhost
final myMatchesProvider = FutureProvider<List<MatchCardData>>((ref) async {
  ref.keepAlive();
  final sport = ref.watch(sportProvider);
  final sportId = SportIds.fromSport(sport);
  final userId = await AuthService().getUserId();

  if (userId == null) {
    debugPrint('[MY-MATCHES] No userId, returning empty');
    return [];
  }

  try {
    debugPrint('[MY-MATCHES] Querying sport=$sportId, user=$userId');
    final data = await GraphQLService.query(
      _myMatchesQuery,
      variables: {'sportId': sportId, 'userId': userId},
    );

    final matches = data['matches'] as List? ?? [];
    debugPrint('[MY-MATCHES] Found ${matches.length} matches');
    return matches.map((m) {
      final map = m as Map<String, dynamic>;
      final status = map['status'] as String? ?? 'upcoming';
      final matchStatus = status == 'live'
          ? MatchStatus.live
          : status == 'completed'
              ? MatchStatus.finished
              : MatchStatus.upcoming;

      final scores = (map['scores'] as List?)?.isNotEmpty == true
          ? map['scores'][0] as Map<String, dynamic>
          : null;

      String? result;
      if (matchStatus == MatchStatus.finished) {
        result = scores?['result'] as String?;
        if (result == null && map['winner_team_id'] != null) {
          final teamA = map['team_a'] as Map<String, dynamic>?;
          final teamB = map['team_b'] as Map<String, dynamic>?;
          final isTeamAWinner = map['winner_team_id'] == teamA?['id'];
          final winnerName = isTeamAWinner
              ? (teamA?['name'] as String? ?? 'Team A')
              : (teamB?['name'] as String? ?? 'Team B');
          result = '$winnerName won';
        }
      }

      return MatchCardData(
        matchId: map['id'] as String?,
        team1: (map['team_a'] as Map<String, dynamic>?)?['name'] as String? ?? 'TBD',
        team2: (map['team_b'] as Map<String, dynamic>?)?['name'] as String? ?? 'TBD',
        score1: scores?['team_a_score'] as String? ?? '',
        score2: scores?['team_b_score'] as String? ?? '',
        subtitle: (map['tournament'] as Map<String, dynamic>?)?['name'] as String? ?? '',
        status: matchStatus,
        result: result,
      );
    }).toList();
  } catch (e) {
    debugPrint('[MY-MATCHES] Error: $e');
    return [];
  }
});

/// Match section tabs
enum MatchSection { createdByYou, following, publicMatches }

final matchSectionProvider =
    StateProvider<MatchSection>((ref) => MatchSection.createdByYou);

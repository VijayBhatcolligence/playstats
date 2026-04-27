import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/auth/auth_service.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

// ─── Sport ID constants (seeded in Nhost) ───────────────────────────────────
class SportIds {
  static const String cricket = 'e677929b-29b8-46f5-bffd-5e663ff8da30';
  static const String volleyball = '00e3f094-09fd-410e-ac13-d0eb40506ade';
  static const String badminton = '812bf813-b16e-4bb8-97ef-735e507bb9e3';

  static String fromSport(String sport) {
    switch (sport) {
      case 'cricket':
        return cricket;
      case 'volleyball':
        return volleyball;
      case 'badminton':
        return badminton;
      default:
        return cricket;
    }
  }
}

// ─── Data model ─────────────────────────────────────────────────────────────
class TournamentData {
  final String id;
  final String name;
  final String format;
  final String status; // 'active', 'upcoming', 'completed', 'draft'
  final bool isPublic;
  final String? startDate;
  final String? endDate;
  final String createdBy;
  final Map<String, dynamic>? metadata;
  final String? createdAt;
  final int teamCount;
  final int matchCount;
  final int completedMatchCount;
  final String sportName;
  final String sportId;

  const TournamentData({
    required this.id,
    required this.name,
    required this.format,
    required this.status,
    required this.isPublic,
    this.startDate,
    this.endDate,
    required this.createdBy,
    this.metadata,
    this.createdAt,
    required this.teamCount,
    required this.matchCount,
    required this.completedMatchCount,
    required this.sportName,
    required this.sportId,
  });

  /// Venue extracted from metadata
  String get venue {
    if (metadata != null) {
      return metadata!['venue_name'] as String? ??
          metadata!['venue'] as String? ??
          'No venue';
    }
    return 'No venue';
  }

  /// City extracted from metadata
  String get city {
    if (metadata != null) {
      return metadata!['location_city'] as String? ??
          metadata!['city'] as String? ??
          '';
    }
    return '';
  }

  /// Max teams from metadata
  int get maxTeams {
    if (metadata != null) {
      final val = metadata!['max_teams'];
      if (val is int) return val;
      if (val is String) return int.tryParse(val) ?? 0;
    }
    return 0;
  }

  /// Progress: teamCount / maxTeams (or 0 if no max)
  double get progress {
    final max = maxTeams > 0 ? maxTeams : teamCount;
    return max > 0 ? (teamCount / max).clamp(0.0, 1.0) : 0.0;
  }

  /// Match progress
  double get matchProgress {
    return matchCount > 0 ? completedMatchCount / matchCount : 0.0;
  }

  /// Resolved status enum
  TournamentStatus get statusEnum {
    switch (status.toLowerCase()) {
      case 'active':
      case 'in_progress':
      case 'live':
        return TournamentStatus.active;
      case 'upcoming':
      case 'draft':
      case 'registration':
        return TournamentStatus.upcoming;
      case 'completed':
      case 'finished':
        return TournamentStatus.finished;
      default:
        return TournamentStatus.upcoming;
    }
  }

  factory TournamentData.fromJson(Map<String, dynamic> json) {
    final teamsAgg = json['teams_aggregate']?['aggregate']?['count'] ?? 0;
    final matchesAgg = json['matches_aggregate']?['aggregate']?['count'] ?? 0;
    final completedMatches = json['matches'] as List? ?? [];
    final meta = json['metadata'];

    return TournamentData(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Untitled',
      format: json['format'] as String? ?? 'Unknown',
      status: json['status'] as String? ?? 'upcoming',
      isPublic: json['is_public'] as bool? ?? true,
      startDate: json['start_date'] as String?,
      endDate: json['end_date'] as String?,
      createdBy: json['created_by'] as String? ?? '',
      metadata: meta is Map<String, dynamic> ? meta : null,
      createdAt: json['created_at'] as String?,
      teamCount: teamsAgg is int ? teamsAgg : 0,
      matchCount: matchesAgg is int ? matchesAgg : 0,
      completedMatchCount: completedMatches.length,
      sportName: json['sport']?['name'] as String? ?? '',
      sportId: json['sport']?['id'] as String? ?? '',
    );
  }
}

enum TournamentStatus { active, upcoming, finished }

// ─── Filter ─────────────────────────────────────────────────────────────────
enum TournamentFilter { mine, all, active, upcoming, finished }

final tournamentFilterProvider =
    StateProvider<TournamentFilter>((ref) => TournamentFilter.all);

// ─── GraphQL queries ────────────────────────────────────────────────────────
const _getTournamentsQuery = r'''
query GetTournaments($sportId: uuid!) {
  tournaments(
    where: { sport_id: { _eq: $sportId } }
    order_by: { created_at: desc }
  ) {
    id
    name
    format
    status
    is_public
    start_date
    end_date
    created_by
    metadata
    created_at
    sport {
      id
      name
    }
    teams_aggregate {
      aggregate {
        count
      }
    }
    matches_aggregate {
      aggregate {
        count
      }
    }
    matches(where: { status: { _eq: "completed" } }) {
      id
    }
  }
}
''';

const _getTournamentDetailQuery = r'''
query GetTournamentDetail($id: uuid!) {
  tournaments_by_pk(id: $id) {
    id
    name
    format
    status
    is_public
    start_date
    end_date
    created_by
    metadata
    created_at
    sport {
      id
      name
    }
    teams_aggregate {
      aggregate {
        count
      }
    }
    matches_aggregate {
      aggregate {
        count
      }
    }
    matches(where: { status: { _eq: "completed" } }) {
      id
    }
  }
}
''';

const _getTournamentTeamsQuery = r'''
query GetTournamentTeams($tournamentId: uuid!) {
  teams(
    where: { tournament_id: { _eq: $tournamentId } }
    order_by: { created_at: asc }
  ) {
    id
    name
    metadata
    captain_user_id
    captain {
      id
      name
      mobile_number
    }
    created_at
    players_aggregate {
      aggregate {
        count
      }
    }
    players {
      id
      user_id
      name
      jersey_number
      user {
        id
        name
        mobile_number
      }
    }
  }
}
''';

const _getTournamentMatchesQuery = r'''
query GetTournamentMatches($tournamentId: uuid!) {
  matches(
    where: { tournament_id: { _eq: $tournamentId } }
    order_by: { match_number: asc_nulls_last }
  ) {
    id
    match_number
    round
    status
    scheduled_at
    team_a_id
    team_b_id
    winner_team_id
    metadata
    team_a {
      id
      name
      metadata
    }
    team_b {
      id
      name
      metadata
    }
    scores(order_by: { innings_or_set: desc }, limit: 1) {
      team_a_score
      team_b_score
      result
      live_note
    }
  }
}
''';

const _getPointsTableQuery = r'''
query GetPointsTable($tournamentId: uuid!) {
  points_table(
    where: { tournament_id: { _eq: $tournamentId } }
    order_by: { points: desc, net_run_rate: desc_nulls_last }
  ) {
    id
    team_id
    played
    won
    lost
    drawn
    points
    net_run_rate
    team {
      id
      name
      logo_url
    }
  }
}
''';

// ─── Providers ──────────────────────────────────────────────────────────────

/// Fetches all tournaments for the currently selected sport
final tournamentsProvider = FutureProvider<List<TournamentData>>((ref) async {
  ref.keepAlive();
  final sport = ref.watch(sportProvider);
  final sportId = SportIds.fromSport(sport);

  try {
    final data = await GraphQLService.query(
      _getTournamentsQuery,
      variables: {'sportId': sportId},
    );

    final tournaments = data['tournaments'] as List? ?? [];
    debugPrint('[TOURNAMENTS] Loaded ${tournaments.length} tournaments for sport $sportId');
    return tournaments
        .where((t) {
          // Filter out hidden quick matches from tournament list
          final meta = (t as Map<String, dynamic>)['metadata'] as Map<String, dynamic>?;
          return meta?['hidden'] != true;
        })
        .map((t) => TournamentData.fromJson(t as Map<String, dynamic>))
        .toList();
  } catch (e) {
    debugPrint('[TOURNAMENTS] Error loading: $e');
    return [];
  }
});

/// Filtered tournaments based on current filter + user ownership
final filteredTournamentsProvider =
    FutureProvider<List<TournamentData>>((ref) async {
  ref.keepAlive();
  final allTournaments = await ref.watch(tournamentsProvider.future);
  final filter = ref.watch(tournamentFilterProvider);
  final userId = await AuthService().getUserId();

  switch (filter) {
    case TournamentFilter.mine:
      return allTournaments.where((t) => t.createdBy == userId).toList();
    case TournamentFilter.active:
      return allTournaments
          .where((t) => t.statusEnum == TournamentStatus.active)
          .toList();
    case TournamentFilter.upcoming:
      return allTournaments
          .where((t) => t.statusEnum == TournamentStatus.upcoming)
          .toList();
    case TournamentFilter.finished:
      return allTournaments
          .where((t) => t.statusEnum == TournamentStatus.finished)
          .toList();
    case TournamentFilter.all:
      return allTournaments;
  }
});

/// Fetches single tournament detail by ID
final tournamentDetailProvider =
    FutureProvider.family<TournamentData?, String>((ref, id) async {
  try {
    final data = await GraphQLService.query(
      _getTournamentDetailQuery,
      variables: {'id': id},
    );
    final json = data['tournaments_by_pk'];
    if (json == null) return null;
    return TournamentData.fromJson(json as Map<String, dynamic>);
  } catch (e) {
    return null;
  }
});

/// Teams data model
class TeamData {
  final String id;
  final String name;
  final String? logoUrl;
  final String? captainName;
  final String? captainPhone;
  final int playerCount;
  final List<PlayerData> players;

  const TeamData({
    required this.id,
    required this.name,
    this.logoUrl,
    this.captainName,
    this.captainPhone,
    required this.playerCount,
    required this.players,
  });

  factory TeamData.fromJson(Map<String, dynamic> json) {
    final playersAgg =
        json['players_aggregate']?['aggregate']?['count'] ?? 0;
    final playersList = json['players'] as List? ?? [];
    final captain = json['captain'] as Map<String, dynamic>?;
    final meta = json['metadata'] as Map<String, dynamic>?;

    return TeamData(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Unnamed Team',
      logoUrl: meta?['logo_url'] as String?,
      captainName: captain?['name'] as String?,
      captainPhone: captain?['mobile_number'] as String?,
      playerCount: playersAgg is int ? playersAgg : 0,
      players: playersList
          .map((p) => PlayerData.fromJson(p as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PlayerData {
  final String id;
  final String? userId;
  final String playerName;
  final int? jerseyNumber;
  final String? displayName;
  final String? phoneNumber;

  const PlayerData({
    required this.id,
    this.userId,
    this.playerName = '',
    this.jerseyNumber,
    this.displayName,
    this.phoneNumber,
  });

  factory PlayerData.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    return PlayerData(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      playerName: json['name'] as String? ?? '',
      jerseyNumber: json['jersey_number'] as int?,
      displayName: user?['name'] as String? ?? json['name'] as String?,
      phoneNumber: user?['mobile_number'] as String?,
    );
  }
}

/// Fetches teams for a tournament
final tournamentTeamsProvider =
    FutureProvider.family<List<TeamData>, String>((ref, tournamentId) async {
  try {
    final data = await GraphQLService.query(
      _getTournamentTeamsQuery,
      variables: {'tournamentId': tournamentId},
    );
    final teams = data['teams'] as List? ?? [];
    return teams
        .map((t) => TeamData.fromJson(t as Map<String, dynamic>))
        .toList();
  } catch (e) {
    return [];
  }
});

/// Match data model
class MatchData {
  final String id;
  final int? matchNumber;
  final String? round;
  final String status;
  final String? scheduledAt;
  final String? teamAId;
  final String? teamBId;
  final String? winnerTeamId;
  final Map<String, dynamic>? metadata;
  final Map<String, dynamic>? teamA;
  final Map<String, dynamic>? teamB;
  final List<dynamic>? scores;

  const MatchData({
    required this.id,
    this.matchNumber,
    this.round,
    required this.status,
    this.scheduledAt,
    this.teamAId,
    this.teamBId,
    this.winnerTeamId,
    this.metadata,
    this.teamA,
    this.teamB,
    this.scores,
  });

  String get team1Name => teamA?['name'] as String? ?? 'TBD';
  String get team2Name => teamB?['name'] as String? ?? 'TBD';

  String? get team1Logo {
    final meta = teamA?['metadata'] as Map<String, dynamic>?;
    return meta?['logo_url'] as String?;
  }

  String? get team2Logo {
    final meta = teamB?['metadata'] as Map<String, dynamic>?;
    return meta?['logo_url'] as String?;
  }

  Map<String, dynamic>? get _latestScore {
    if (scores == null || scores!.isEmpty) return null;
    return scores![0] as Map<String, dynamic>?;
  }

  String get score1Display => _latestScore?['team_a_score'] as String? ?? '-';
  String get score2Display => _latestScore?['team_b_score'] as String? ?? '-';
  String? get resultText => _latestScore?['result'] as String?;
  String? get liveNote => _latestScore?['live_note'] as String?;

  factory MatchData.fromJson(Map<String, dynamic> json) {
    return MatchData(
      id: json['id'] as String,
      matchNumber: json['match_number'] as int?,
      round: json['round'] as String?,
      status: json['status'] as String? ?? 'upcoming',
      scheduledAt: json['scheduled_at'] as String?,
      teamAId: json['team_a_id'] as String?,
      teamBId: json['team_b_id'] as String?,
      winnerTeamId: json['winner_team_id'] as String?,
      metadata: json['metadata'] is Map<String, dynamic>
          ? json['metadata'] as Map<String, dynamic>
          : null,
      teamA: json['team_a'] as Map<String, dynamic>?,
      teamB: json['team_b'] as Map<String, dynamic>?,
      scores: json['scores'] as List<dynamic>?,
    );
  }
}

/// Fetches matches for a tournament
final tournamentMatchesProvider =
    FutureProvider.family<List<MatchData>, String>((ref, tournamentId) async {
  try {
    final data = await GraphQLService.query(
      _getTournamentMatchesQuery,
      variables: {'tournamentId': tournamentId},
    );
    final matches = data['matches'] as List? ?? [];
    return matches
        .map((m) => MatchData.fromJson(m as Map<String, dynamic>))
        .toList();
  } catch (e) {
    return [];
  }
});

/// Points table data model
class PointsTableEntry {
  final String id;
  final String teamId;
  final int played;
  final int won;
  final int lost;
  final int drawn;
  final int points;
  final double? netRunRate;
  final String teamName;
  final String? teamLogo;

  const PointsTableEntry({
    required this.id,
    required this.teamId,
    required this.played,
    required this.won,
    required this.lost,
    required this.drawn,
    required this.points,
    this.netRunRate,
    required this.teamName,
    this.teamLogo,
  });

  factory PointsTableEntry.fromJson(Map<String, dynamic> json) {
    return PointsTableEntry(
      id: json['id'] as String,
      teamId: json['team_id'] as String? ?? '',
      played: json['played'] as int? ?? 0,
      won: json['won'] as int? ?? 0,
      lost: json['lost'] as int? ?? 0,
      drawn: json['drawn'] as int? ?? 0,
      points: json['points'] as int? ?? 0,
      netRunRate: (json['net_run_rate'] as num?)?.toDouble(),
      teamName: json['team']?['name'] as String? ?? 'Unknown',
      teamLogo: json['team']?['logo_url'] as String?,
    );
  }
}

/// Fetches points table for a tournament
final pointsTableProvider = FutureProvider.family<List<PointsTableEntry>, String>(
    (ref, tournamentId) async {
  try {
    final data = await GraphQLService.query(
      _getPointsTableQuery,
      variables: {'tournamentId': tournamentId},
    );
    final entries = data['points_table'] as List? ?? [];
    return entries
        .map((e) => PointsTableEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (e) {
    return [];
  }
});

/// Dashboard stats provider — real counts from Nhost
final dashboardStatsProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final sport = ref.watch(sportProvider);
  final sportId = SportIds.fromSport(sport);
  final userId = await AuthService().getUserId();

  const query = r'''
query DashboardStats($sportId: uuid!, $userId: uuid!) {
  tournaments_aggregate(where: {
    sport_id: { _eq: $sportId }
    created_by: { _eq: $userId }
  }) {
    aggregate { count }
  }
  matches_aggregate(where: {
    tournament: {
      sport_id: { _eq: $sportId }
      created_by: { _eq: $userId }
    }
  }) {
    aggregate { count }
  }
}
''';

  try {
    final data = await GraphQLService.query(
      query,
      variables: {'sportId': sportId, 'userId': userId ?? ''},
    );
    return {
      'tournaments':
          data['tournaments_aggregate']?['aggregate']?['count'] as int? ?? 0,
      'matches':
          data['matches_aggregate']?['aggregate']?['count'] as int? ?? 0,
    };
  } catch (_) {
    return {'tournaments': 0, 'matches': 0};
  }
});

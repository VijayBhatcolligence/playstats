import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/graphql/graphql_service.dart';
import 'package:playstats/features/scoring/models/ball_event.dart';
import 'package:playstats/features/scoring/models/innings_model.dart';
import 'package:playstats/features/scoring/models/match_player.dart';

// ─── GraphQL Queries ───────────────────────────────────────────────────────

const _getBallEventsQuery = r'''
query GetBallEvents($inningsId: uuid!) {
  ball_events(
    where: { innings_id: { _eq: $inningsId } }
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

const _getMatchInningsQuery = r'''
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

/// Fetch all ball events for a given innings.
final inningsBallEventsProvider =
    FutureProvider.family<List<BallEvent>, String>((ref, inningsId) async {
  final data = await GraphQLService.query(
    _getBallEventsQuery,
    variables: {'inningsId': inningsId},
  );

  final events = data['ball_events'] as List? ?? [];
  return events
      .map((e) => BallEvent.fromJson(e as Map<String, dynamic>))
      .toList();
});

/// Fetch all innings for a match.
final matchInningsProvider =
    FutureProvider.family<List<InningsModel>, String>((ref, matchId) async {
  final data = await GraphQLService.query(
    _getMatchInningsQuery,
    variables: {'matchId': matchId},
  );

  final innings = data['innings'] as List? ?? [];
  return innings
      .map((i) => InningsModel.fromJson(i as Map<String, dynamic>))
      .toList();
});

/// Fetch all match players for a match.
final matchPlayersProvider =
    FutureProvider.family<List<MatchPlayer>, String>((ref, matchId) async {
  final data = await GraphQLService.query(
    _getMatchPlayersQuery,
    variables: {'matchId': matchId},
  );

  final players = data['match_players'] as List? ?? [];
  return players.map((p) {
    final raw = p as Map<String, dynamic>;
    // Flatten player.name into player_name for MatchPlayer.fromJson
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
});

// ─── Derived Data Models ───────────────────────────────────────────────────

/// Batting scorecard entry for a single batsman.
class ScorecardBatsman {
  final String playerId;
  final String name;
  final int runs;
  final int balls;
  final int fours;
  final int sixes;
  final double strikeRate;
  final bool isOut;
  final String? dismissalText;
  final bool isCaptain;
  final bool isKeeper;

  const ScorecardBatsman({
    required this.playerId,
    required this.name,
    required this.runs,
    required this.balls,
    required this.fours,
    required this.sixes,
    required this.strikeRate,
    required this.isOut,
    this.dismissalText,
    this.isCaptain = false,
    this.isKeeper = false,
  });
}

/// Bowling scorecard entry for a single bowler.
class ScorecardBowler {
  final String playerId;
  final String name;
  final int completedOvers;
  final int ballsInCurrentOver;
  final int maidens;
  final int runsConceded;
  final int wickets;
  final double economy;

  const ScorecardBowler({
    required this.playerId,
    required this.name,
    required this.completedOvers,
    required this.ballsInCurrentOver,
    required this.maidens,
    required this.runsConceded,
    required this.wickets,
    required this.economy,
  });

  String get oversDisplay => '$completedOvers.$ballsInCurrentOver';
}

/// A fall-of-wicket entry.
class FallOfWicket {
  final int score;
  final int wicketNumber;
  final String oversDisplay;
  final String batsmanName;

  const FallOfWicket({
    required this.score,
    required this.wicketNumber,
    required this.oversDisplay,
    required this.batsmanName,
  });
}

/// Complete scorecard data for one innings.
class InningsScorecardData {
  final InningsModel innings;
  final String battingTeamName;
  final String bowlingTeamName;
  final List<ScorecardBatsman> batsmen;
  final List<ScorecardBowler> bowlers;
  final List<FallOfWicket> fallOfWickets;
  final int extrasTotal;
  final int extrasWides;
  final int extrasNoBalls;
  final int extrasByes;
  final int extrasLegByes;

  const InningsScorecardData({
    required this.innings,
    required this.battingTeamName,
    required this.bowlingTeamName,
    required this.batsmen,
    required this.bowlers,
    required this.fallOfWickets,
    required this.extrasTotal,
    required this.extrasWides,
    required this.extrasNoBalls,
    required this.extrasByes,
    required this.extrasLegByes,
  });
}

// ─── Scorecard Computation ─────────────────────────────────────────────────

/// Build full scorecard data from ball events + players + innings.
InningsScorecardData buildInningsScorecard({
  required InningsModel innings,
  required List<BallEvent> ballEvents,
  required List<MatchPlayer> allPlayers,
  required String battingTeamName,
  required String bowlingTeamName,
  required int ballsPerOver,
}) {
  // Build player lookup
  final playerMap = <String, MatchPlayer>{};
  for (final p in allPlayers) {
    playerMap[p.playerId] = p;
  }

  String playerName(String id) =>
      playerMap[id]?.playerName ?? 'Player';
  bool isCaptain(String id) => playerMap[id]?.isCaptain ?? false;
  bool isKeeper(String id) => playerMap[id]?.isKeeper ?? false;

  // Build batsman stats
  final batsmanMap = <String, _BatsmanAccum>{};
  final bowlerMap = <String, _BowlerAccum>{};
  final fallOfWickets = <FallOfWicket>[];
  int wicketCount = 0;

  for (final ball in ballEvents) {
    // Batsman stats
    final batter = batsmanMap.putIfAbsent(
      ball.batsmanId,
      () => _BatsmanAccum(playerId: ball.batsmanId),
    );

    if (!ball.isWide) {
      batter.balls++;
    }

    if (!ball.isBye && !ball.isLegBye) {
      batter.runs += ball.runsScored;
    }

    if (ball.isBoundaryFour) batter.fours++;
    if (ball.isBoundarySix) batter.sixes++;

    // Also ensure non-striker is tracked (0 balls batsmen who just stood there)
    batsmanMap.putIfAbsent(
      ball.nonStrikerId,
      () => _BatsmanAccum(playerId: ball.nonStrikerId),
    );

    // Wicket
    if (ball.isWicket) {
      final dismissedId = ball.dismissedPlayerId ?? ball.batsmanId;
      final dismissed = batsmanMap.putIfAbsent(
        dismissedId,
        () => _BatsmanAccum(playerId: dismissedId),
      );
      dismissed.isOut = true;

      // Build dismissal text
      final bowlerName = playerName(ball.bowlerId);
      final fielderName =
          ball.fielderId != null ? playerName(ball.fielderId!) : null;
      dismissed.dismissalText =
          _buildDismissalText(ball.wicketType, bowlerName, fielderName);

      wicketCount++;
      final overDisp =
          '${ball.overNumber}.${ball.ballNumber}';
      fallOfWickets.add(FallOfWicket(
        score: ball.totalScore,
        wicketNumber: wicketCount,
        oversDisplay: overDisp,
        batsmanName: playerName(dismissedId),
      ));
    }

    // Bowler stats
    final bowler = bowlerMap.putIfAbsent(
      ball.bowlerId,
      () => _BowlerAccum(playerId: ball.bowlerId),
    );

    final runsAgainst = ball.totalRunsThisBall;
    bowler.runsConceded += runsAgainst;

    if (ball.isLegalBall) {
      bowler.ballsInCurrentOver++;
      bowler.runsInThisOver += runsAgainst;

      if (bowler.ballsInCurrentOver >= ballsPerOver) {
        bowler.completedOvers++;
        if (bowler.runsInThisOver == 0) bowler.maidens++;
        bowler.runsInThisOver = 0;
        bowler.ballsInCurrentOver = 0;
      }
    }

    if (ball.isWicket &&
        ball.wicketType != 'run_out' &&
        ball.wicketType != 'retired') {
      bowler.wickets++;
    }
  }

  // Convert to scorecard entries, preserving batting order
  final battingTeamPlayerIds = allPlayers
      .where((p) => p.teamId == innings.battingTeamId)
      .map((p) => p.playerId)
      .toList();

  final batsmen = <ScorecardBatsman>[];
  // First add batsmen who actually batted, in order they appeared
  final orderedBatsmanIds = <String>[];
  for (final ball in ballEvents) {
    if (!orderedBatsmanIds.contains(ball.batsmanId)) {
      orderedBatsmanIds.add(ball.batsmanId);
    }
    if (!orderedBatsmanIds.contains(ball.nonStrikerId)) {
      orderedBatsmanIds.add(ball.nonStrikerId);
    }
  }

  // Filter to only batting team players
  final battingSet = battingTeamPlayerIds.toSet();
  for (final pid in orderedBatsmanIds) {
    if (!battingSet.contains(pid)) continue;
    final acc = batsmanMap[pid];
    if (acc == null) continue;
    batsmen.add(ScorecardBatsman(
      playerId: pid,
      name: playerName(pid),
      runs: acc.runs,
      balls: acc.balls,
      fours: acc.fours,
      sixes: acc.sixes,
      strikeRate: acc.balls > 0 ? (acc.runs / acc.balls) * 100 : 0,
      isOut: acc.isOut,
      dismissalText: acc.dismissalText,
      isCaptain: isCaptain(pid),
      isKeeper: isKeeper(pid),
    ));
  }

  // Bowlers in order of first appearance
  final orderedBowlerIds = <String>[];
  for (final ball in ballEvents) {
    if (!orderedBowlerIds.contains(ball.bowlerId)) {
      orderedBowlerIds.add(ball.bowlerId);
    }
  }

  final bowlers = <ScorecardBowler>[];
  for (final bid in orderedBowlerIds) {
    final acc = bowlerMap[bid];
    if (acc == null) continue;
    final totalOvers =
        acc.completedOvers + (acc.ballsInCurrentOver / ballsPerOver);
    bowlers.add(ScorecardBowler(
      playerId: bid,
      name: playerName(bid),
      completedOvers: acc.completedOvers,
      ballsInCurrentOver: acc.ballsInCurrentOver,
      maidens: acc.maidens,
      runsConceded: acc.runsConceded,
      wickets: acc.wickets,
      economy: totalOvers > 0 ? acc.runsConceded / totalOvers : 0,
    ));
  }

  return InningsScorecardData(
    innings: innings,
    battingTeamName: battingTeamName,
    bowlingTeamName: bowlingTeamName,
    batsmen: batsmen,
    bowlers: bowlers,
    fallOfWickets: fallOfWickets,
    extrasTotal: innings.totalExtras,
    extrasWides: innings.extrasWides,
    extrasNoBalls: innings.extrasNoBalls,
    extrasByes: innings.extrasByes,
    extrasLegByes: innings.extrasLegByes,
  );
}

String _buildDismissalText(
    String? wicketType, String bowlerName, String? fielderName) {
  switch (wicketType) {
    case 'bowled':
      return 'b $bowlerName';
    case 'caught':
      if (fielderName != null && fielderName != bowlerName) {
        return 'c $fielderName b $bowlerName';
      }
      return 'c & b $bowlerName';
    case 'lbw':
      return 'lbw b $bowlerName';
    case 'stumped':
      if (fielderName != null) {
        return 'st $fielderName b $bowlerName';
      }
      return 'st b $bowlerName';
    case 'run_out':
      if (fielderName != null) {
        return 'run out ($fielderName)';
      }
      return 'run out';
    case 'hit_wicket':
      return 'hit wicket b $bowlerName';
    case 'retired':
      return 'retired';
    default:
      return 'out';
  }
}

// Internal accumulators
class _BatsmanAccum {
  final String playerId;
  int runs = 0;
  int balls = 0;
  int fours = 0;
  int sixes = 0;
  bool isOut = false;
  String? dismissalText;

  _BatsmanAccum({required this.playerId});
}

class _BowlerAccum {
  final String playerId;
  int completedOvers = 0;
  int ballsInCurrentOver = 0;
  int maidens = 0;
  int runsConceded = 0;
  int wickets = 0;
  int runsInThisOver = 0;

  _BowlerAccum({required this.playerId});
}

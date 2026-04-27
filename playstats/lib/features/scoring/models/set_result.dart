/// Data model for a completed set/game result (DB: set_results table).
///
/// Stores the final scores and winner for one set (volleyball) or
/// game (badminton) within a match.
class SetResult {
  final String id;
  final String matchId;
  final int setOrGameNumber;
  final int teamAFinalScore;
  final int teamBFinalScore;
  final String winnerTeamId;

  const SetResult({
    required this.id,
    required this.matchId,
    required this.setOrGameNumber,
    required this.teamAFinalScore,
    required this.teamBFinalScore,
    required this.winnerTeamId,
  });

  factory SetResult.fromJson(Map<String, dynamic> json) {
    return SetResult(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      setOrGameNumber: json['set_or_game_number'] as int,
      teamAFinalScore: json['team_a_final_score'] as int,
      teamBFinalScore: json['team_b_final_score'] as int,
      winnerTeamId: json['winner_team_id'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'set_or_game_number': setOrGameNumber,
        'team_a_final_score': teamAFinalScore,
        'team_b_final_score': teamBFinalScore,
        'winner_team_id': winnerTeamId,
      };
}

/// Data model for a single point in volleyball/badminton (DB: point_events table).
///
/// Records which team scored, running scores, set/match point flags, and
/// serving information for point-based sports.
class PointEvent {
  final String id;
  final String matchId;
  final int setOrGameNumber;
  final int pointNumber;
  final String scoringTeamId;
  final int teamAScore;
  final int teamBScore;
  final bool isSetPoint;
  final bool isMatchPoint;
  final String? servingTeamId;
  final String? pointType;

  const PointEvent({
    required this.id,
    required this.matchId,
    required this.setOrGameNumber,
    required this.pointNumber,
    required this.scoringTeamId,
    this.teamAScore = 0,
    this.teamBScore = 0,
    this.isSetPoint = false,
    this.isMatchPoint = false,
    this.servingTeamId,
    this.pointType,
  });

  factory PointEvent.fromJson(Map<String, dynamic> json) {
    return PointEvent(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      setOrGameNumber: json['set_or_game_number'] as int,
      pointNumber: json['point_number'] as int,
      scoringTeamId: json['scoring_team_id'] as String,
      teamAScore: (json['team_a_score'] as int?) ?? 0,
      teamBScore: (json['team_b_score'] as int?) ?? 0,
      isSetPoint: (json['is_set_point'] as bool?) ?? false,
      isMatchPoint: (json['is_match_point'] as bool?) ?? false,
      servingTeamId: json['serving_team_id'] as String?,
      pointType: json['point_type'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'set_or_game_number': setOrGameNumber,
        'point_number': pointNumber,
        'scoring_team_id': scoringTeamId,
        'team_a_score': teamAScore,
        'team_b_score': teamBScore,
        'is_set_point': isSetPoint,
        'is_match_point': isMatchPoint,
        'serving_team_id': servingTeamId,
        'point_type': pointType,
      };
}

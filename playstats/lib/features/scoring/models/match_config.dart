/// Data model for match configuration (DB: match_config table).
///
/// Holds sport-specific settings (cricket overs, volleyball sets, badminton
/// games), toss info, officials, and result metadata.
class MatchConfig {
  final String id;
  final String matchId;
  final String sportType; // cricket, volleyball, badminton

  // Cricket
  final int? oversPerInnings;
  final int ballsPerOver;
  final String? ballType;
  final String? pitchType;

  // Toss
  final String? tossWinnerTeamId;
  final String? tossDecision; // bat, bowl

  // Volleyball
  final int? setsToWin;
  final int pointsPerSet;
  final int finalSetPoints;

  // Badminton
  final int gamesToWin;
  final int pointsPerGame;
  final String? matchType; // singles, doubles, mixed_doubles
  final String? shuttlecockType;

  // General
  final String? courtType;
  final String? umpire1Name;
  final String? umpire1Phone;
  final String? umpire2Name;
  final String? umpire2Phone;
  final String? scorerUserId;
  final String? manOfMatchPlayerId;
  final String? resultText;

  const MatchConfig({
    required this.id,
    required this.matchId,
    required this.sportType,
    this.oversPerInnings,
    this.ballsPerOver = 6,
    this.ballType,
    this.pitchType,
    this.tossWinnerTeamId,
    this.tossDecision,
    this.setsToWin,
    this.pointsPerSet = 25,
    this.finalSetPoints = 15,
    this.gamesToWin = 2,
    this.pointsPerGame = 21,
    this.matchType,
    this.shuttlecockType,
    this.courtType,
    this.umpire1Name,
    this.umpire1Phone,
    this.umpire2Name,
    this.umpire2Phone,
    this.scorerUserId,
    this.manOfMatchPlayerId,
    this.resultText,
  });

  factory MatchConfig.fromJson(Map<String, dynamic> json) {
    return MatchConfig(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      sportType: json['sport_type'] as String,
      oversPerInnings: json['overs_per_innings'] as int?,
      ballsPerOver: (json['balls_per_over'] as int?) ?? 6,
      ballType: json['ball_type'] as String?,
      pitchType: json['pitch_type'] as String?,
      tossWinnerTeamId: json['toss_winner_team_id'] as String?,
      tossDecision: json['toss_decision'] as String?,
      setsToWin: json['sets_to_win'] as int?,
      pointsPerSet: (json['points_per_set'] as int?) ?? 25,
      finalSetPoints: (json['final_set_points'] as int?) ?? 15,
      gamesToWin: (json['games_to_win'] as int?) ?? 2,
      pointsPerGame: (json['points_per_game'] as int?) ?? 21,
      matchType: json['match_type'] as String?,
      shuttlecockType: json['shuttlecock_type'] as String?,
      courtType: json['court_type'] as String?,
      umpire1Name: json['umpire_1_name'] as String?,
      umpire1Phone: json['umpire_1_phone'] as String?,
      umpire2Name: json['umpire_2_name'] as String?,
      umpire2Phone: json['umpire_2_phone'] as String?,
      scorerUserId: json['scorer_user_id'] as String?,
      manOfMatchPlayerId: json['man_of_match_player_id'] as String?,
      resultText: json['result_text'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'sport_type': sportType,
        'overs_per_innings': oversPerInnings,
        'balls_per_over': ballsPerOver,
        'ball_type': ballType,
        'pitch_type': pitchType,
        'toss_winner_team_id': tossWinnerTeamId,
        'toss_decision': tossDecision,
        'sets_to_win': setsToWin,
        'points_per_set': pointsPerSet,
        'final_set_points': finalSetPoints,
        'games_to_win': gamesToWin,
        'points_per_game': pointsPerGame,
        'match_type': matchType,
        'shuttlecock_type': shuttlecockType,
        'court_type': courtType,
        'umpire1_name': umpire1Name,
        'umpire1_phone': umpire1Phone,
        'umpire2_name': umpire2Name,
        'umpire2_phone': umpire2Phone,
        'scorer_user_id': scorerUserId,
        'man_of_match_player_id': manOfMatchPlayerId,
        'result_text': resultText,
      };
}

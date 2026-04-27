/// Data model for a single ball delivery in cricket (DB: ball_events table).
///
/// Contains all information about runs, extras, wickets, and running totals
/// for one delivery. Provides computed helpers for display in the scoring UI.
class BallEvent {
  final String id;
  final String matchId;
  final String inningsId;
  final int overNumber;
  final int ballNumber;
  final int sequenceNumber;
  final String batsmanId;
  final String nonStrikerId;
  final String bowlerId;
  final int runsScored;
  final bool isBoundaryFour;
  final bool isBoundarySix;
  final bool isWide;
  final bool isNoBall;
  final bool isBye;
  final bool isLegBye;
  final int extraRuns;
  final bool isWicket;
  final String? wicketType;
  final String? dismissedPlayerId;
  final String? fielderId;
  final int totalScore;
  final int totalWickets;
  final String? totalOversDisplay;
  final bool isLegalBall;

  const BallEvent({
    required this.id,
    required this.matchId,
    required this.inningsId,
    required this.overNumber,
    required this.ballNumber,
    required this.sequenceNumber,
    required this.batsmanId,
    required this.nonStrikerId,
    required this.bowlerId,
    this.runsScored = 0,
    this.isBoundaryFour = false,
    this.isBoundarySix = false,
    this.isWide = false,
    this.isNoBall = false,
    this.isBye = false,
    this.isLegBye = false,
    this.extraRuns = 0,
    this.isWicket = false,
    this.wicketType,
    this.dismissedPlayerId,
    this.fielderId,
    this.totalScore = 0,
    this.totalWickets = 0,
    this.totalOversDisplay,
    this.isLegalBall = true,
  });

  /// Total runs added to the score from this delivery.
  int get totalRunsThisBall {
    if (isWide) return 1 + extraRuns;
    if (isNoBall) return 1 + runsScored + extraRuns;
    if (isBye || isLegBye) return extraRuns;
    return runsScored;
  }

  /// Short display text for the scoring wheel / ball-by-ball view.
  String get displayText {
    if (isWicket) return 'W';
    if (isWide) return 'Wd${extraRuns > 0 ? "+$extraRuns" : ""}';
    if (isNoBall) return 'Nb${runsScored > 0 ? "+$runsScored" : ""}';
    if (isBye) return '${extraRuns}b';
    if (isLegBye) return '${extraRuns}lb';
    if (isBoundarySix) return '6';
    if (isBoundaryFour) return '4';
    return '$runsScored';
  }

  factory BallEvent.fromJson(Map<String, dynamic> json) {
    return BallEvent(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      inningsId: json['innings_id'] as String,
      overNumber: json['over_number'] as int,
      ballNumber: json['ball_number'] as int,
      sequenceNumber: json['sequence_number'] as int,
      batsmanId: json['batsman_id'] as String,
      nonStrikerId: json['non_striker_id'] as String,
      bowlerId: json['bowler_id'] as String,
      runsScored: (json['runs_scored'] as int?) ?? 0,
      isBoundaryFour: (json['is_boundary_four'] as bool?) ?? false,
      isBoundarySix: (json['is_boundary_six'] as bool?) ?? false,
      isWide: (json['is_wide'] as bool?) ?? false,
      isNoBall: (json['is_no_ball'] as bool?) ?? false,
      isBye: (json['is_bye'] as bool?) ?? false,
      isLegBye: (json['is_leg_bye'] as bool?) ?? false,
      extraRuns: (json['extra_runs'] as int?) ?? 0,
      isWicket: (json['is_wicket'] as bool?) ?? false,
      wicketType: json['wicket_type'] as String?,
      dismissedPlayerId: json['dismissed_player_id'] as String?,
      fielderId: json['fielder_id'] as String?,
      totalScore: (json['total_score'] as int?) ?? 0,
      totalWickets: (json['total_wickets'] as int?) ?? 0,
      totalOversDisplay: json['total_overs_display'] as String?,
      isLegalBall: (json['is_legal_ball'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'innings_id': inningsId,
        'over_number': overNumber,
        'ball_number': ballNumber,
        'sequence_number': sequenceNumber,
        'batsman_id': batsmanId,
        'non_striker_id': nonStrikerId,
        'bowler_id': bowlerId,
        'runs_scored': runsScored,
        'is_boundary_four': isBoundaryFour,
        'is_boundary_six': isBoundarySix,
        'is_wide': isWide,
        'is_no_ball': isNoBall,
        'is_bye': isBye,
        'is_leg_bye': isLegBye,
        'extra_runs': extraRuns,
        'is_wicket': isWicket,
        'wicket_type': wicketType,
        'dismissed_player_id': dismissedPlayerId,
        'fielder_id': fielderId,
        'total_score': totalScore,
        'total_wickets': totalWickets,
        'total_overs_display': totalOversDisplay,
        'is_legal_ball': isLegalBall,
      };
}

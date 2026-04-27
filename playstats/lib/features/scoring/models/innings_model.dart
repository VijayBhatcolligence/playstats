/// Data model for a cricket innings (DB: innings table).
///
/// Tracks runs, wickets, overs, extras breakdown, target, and completion
/// status for one innings of a cricket match.
class InningsModel {
  final String id;
  final String matchId;
  final int inningsNumber;
  final String battingTeamId;
  final String bowlingTeamId;
  final int totalRuns;
  final int totalWickets;
  final double totalOvers;
  final int totalExtras;
  final int extrasWides;
  final int extrasNoBalls;
  final int extrasByes;
  final int extrasLegByes;
  final int? target;
  final bool isCompleted;
  final String? completedReason;

  const InningsModel({
    required this.id,
    required this.matchId,
    required this.inningsNumber,
    required this.battingTeamId,
    required this.bowlingTeamId,
    this.totalRuns = 0,
    this.totalWickets = 0,
    this.totalOvers = 0.0,
    this.totalExtras = 0,
    this.extrasWides = 0,
    this.extrasNoBalls = 0,
    this.extrasByes = 0,
    this.extrasLegByes = 0,
    this.target,
    this.isCompleted = false,
    this.completedReason,
  });

  /// Display string like "156-4 (18.3)".
  String get scoreDisplay => '$totalRuns-$totalWickets ($totalOvers)';

  factory InningsModel.fromJson(Map<String, dynamic> json) {
    return InningsModel(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      inningsNumber: json['innings_number'] as int,
      battingTeamId: json['batting_team_id'] as String,
      bowlingTeamId: json['bowling_team_id'] as String,
      totalRuns: (json['total_runs'] as int?) ?? 0,
      totalWickets: (json['total_wickets'] as int?) ?? 0,
      totalOvers: (json['total_overs'] as num?)?.toDouble() ?? 0.0,
      totalExtras: (json['total_extras'] as int?) ?? 0,
      extrasWides: (json['extras_wides'] as int?) ?? 0,
      extrasNoBalls: (json['extras_no_balls'] as int?) ?? 0,
      extrasByes: (json['extras_byes'] as int?) ?? 0,
      extrasLegByes: (json['extras_leg_byes'] as int?) ?? 0,
      target: json['target'] as int?,
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedReason: json['completed_reason'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'innings_number': inningsNumber,
        'batting_team_id': battingTeamId,
        'bowling_team_id': bowlingTeamId,
        'total_runs': totalRuns,
        'total_wickets': totalWickets,
        'total_overs': totalOvers,
        'total_extras': totalExtras,
        'extras_wides': extrasWides,
        'extras_no_balls': extrasNoBalls,
        'extras_byes': extrasByes,
        'extras_leg_byes': extrasLegByes,
        'target': target,
        'is_completed': isCompleted,
        'completed_reason': completedReason,
      };
}

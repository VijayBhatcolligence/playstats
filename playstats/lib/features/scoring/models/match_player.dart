/// Data model for a player assigned to a match (DB: match_players table).
///
/// Links a player to a specific match/team with cricket-specific metadata
/// like batting order, keeper/captain flags, and role.
class MatchPlayer {
  final String id;
  final String matchId;
  final String teamId;
  final String playerId;
  final int? battingOrder;
  final bool isKeeper;
  final bool isCaptain;
  final String? role;
  final String? playerName; // from joined player data

  const MatchPlayer({
    required this.id,
    required this.matchId,
    required this.teamId,
    required this.playerId,
    this.battingOrder,
    this.isKeeper = false,
    this.isCaptain = false,
    this.role,
    this.playerName,
  });

  factory MatchPlayer.fromJson(Map<String, dynamic> json) {
    return MatchPlayer(
      id: json['id'] as String,
      matchId: json['match_id'] as String,
      teamId: json['team_id'] as String,
      playerId: json['player_id'] as String,
      battingOrder: json['batting_order'] as int?,
      isKeeper: (json['is_keeper'] as bool?) ?? false,
      isCaptain: (json['is_captain'] as bool?) ?? false,
      role: json['role'] as String?,
      playerName: json['player_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'team_id': teamId,
        'player_id': playerId,
        'batting_order': battingOrder,
        'is_keeper': isKeeper,
        'is_captain': isCaptain,
        'role': role,
        'player_name': playerName,
      };
}

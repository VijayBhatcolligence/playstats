import 'package:flutter_riverpod/flutter_riverpod.dart';

// ─── Selected player model ─────────────────────────────────────────────────

class SelectedPlayer {
  final String playerId;
  final String teamId;
  final String name;
  final int? jerseyNumber;
  int? battingOrder;
  bool isKeeper;
  bool isCaptain;

  SelectedPlayer({
    required this.playerId,
    required this.teamId,
    required this.name,
    this.jerseyNumber,
    this.battingOrder,
    this.isKeeper = false,
    this.isCaptain = false,
  });

  SelectedPlayer copyWith({
    String? playerId,
    String? teamId,
    String? name,
    int? jerseyNumber,
    int? battingOrder,
    bool? isKeeper,
    bool? isCaptain,
  }) {
    return SelectedPlayer(
      playerId: playerId ?? this.playerId,
      teamId: teamId ?? this.teamId,
      name: name ?? this.name,
      jerseyNumber: jerseyNumber ?? this.jerseyNumber,
      battingOrder: battingOrder ?? this.battingOrder,
      isKeeper: isKeeper ?? this.isKeeper,
      isCaptain: isCaptain ?? this.isCaptain,
    );
  }

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'teamId': teamId,
        'name': name,
        'jerseyNumber': jerseyNumber,
        'battingOrder': battingOrder,
        'isKeeper': isKeeper,
        'isCaptain': isCaptain,
      };
}

// ─── Match setup state ─────────────────────────────────────────────────────

class MatchSetupState {
  final int oversPerInnings;
  final int ballsPerOver;
  final String? ballType;
  final String? pitchType;
  final String? groundType;
  final String? tossWinnerTeamId;
  final String? tossDecision; // 'bat' or 'bowl'
  final List<SelectedPlayer> teamAPlayers;
  final List<SelectedPlayer> teamBPlayers;
  final String? umpire1Name;
  final String? umpire1Phone;
  final String? umpire2Name;
  final String? umpire2Phone;

  const MatchSetupState({
    this.oversPerInnings = 20,
    this.ballsPerOver = 6,
    this.ballType,
    this.pitchType,
    this.groundType,
    this.tossWinnerTeamId,
    this.tossDecision,
    this.teamAPlayers = const [],
    this.teamBPlayers = const [],
    this.umpire1Name,
    this.umpire1Phone,
    this.umpire2Name,
    this.umpire2Phone,
  });

  MatchSetupState copyWith({
    int? oversPerInnings,
    int? ballsPerOver,
    String? ballType,
    String? pitchType,
    String? groundType,
    String? tossWinnerTeamId,
    String? tossDecision,
    List<SelectedPlayer>? teamAPlayers,
    List<SelectedPlayer>? teamBPlayers,
    String? umpire1Name,
    String? umpire1Phone,
    String? umpire2Name,
    String? umpire2Phone,
  }) {
    return MatchSetupState(
      oversPerInnings: oversPerInnings ?? this.oversPerInnings,
      ballsPerOver: ballsPerOver ?? this.ballsPerOver,
      ballType: ballType ?? this.ballType,
      pitchType: pitchType ?? this.pitchType,
      groundType: groundType ?? this.groundType,
      tossWinnerTeamId: tossWinnerTeamId ?? this.tossWinnerTeamId,
      tossDecision: tossDecision ?? this.tossDecision,
      teamAPlayers: teamAPlayers ?? this.teamAPlayers,
      teamBPlayers: teamBPlayers ?? this.teamBPlayers,
      umpire1Name: umpire1Name ?? this.umpire1Name,
      umpire1Phone: umpire1Phone ?? this.umpire1Phone,
      umpire2Name: umpire2Name ?? this.umpire2Name,
      umpire2Phone: umpire2Phone ?? this.umpire2Phone,
    );
  }

  /// Build the config body for POST /api/scoring action:"config"
  Map<String, dynamic> toConfigJson({
    required String matchId,
    required String sportType,
  }) {
    return {
      'action': 'config',
      'matchId': matchId,
      'sportType': sportType,
      'oversPerInnings': oversPerInnings,
      'ballsPerOver': ballsPerOver,
      'ballType': ballType,
      'pitchType': pitchType,
      'courtType': groundType,
      'tossWinnerTeamId': tossWinnerTeamId,
      'tossDecision': tossDecision,
      'umpire1Name': umpire1Name,
      'umpire1Phone': umpire1Phone,
      'umpire2Name': umpire2Name,
      'umpire2Phone': umpire2Phone,
    };
  }

  /// Build the players body for POST /api/scoring action:"players"
  Map<String, dynamic> toPlayersJson({required String matchId}) {
    final allPlayers = [
      ...teamAPlayers.map((p) => p.toJson()),
      ...teamBPlayers.map((p) => p.toJson()),
    ];
    return {
      'action': 'players',
      'matchId': matchId,
      'players': allPlayers,
    };
  }
}

// ─── Providers ─────────────────────────────────────────────────────────────

/// Holds the match setup state being built across the wizard steps.
final matchSetupProvider =
    StateProvider.autoDispose<MatchSetupState>((ref) => const MatchSetupState());

/// Current step in the wizard (0-indexed: 0=Config, 1=Toss, 2=Playing XI, 3=Umpires)
final matchSetupStepProvider = StateProvider.autoDispose<int>((ref) => 0);

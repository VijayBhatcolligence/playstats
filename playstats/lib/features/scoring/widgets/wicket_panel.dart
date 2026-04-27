import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/models/match_player.dart';
import 'package:playstats/features/scoring/providers/ball_by_ball_providers.dart';

/// Bottom sheet dialog for recording a wicket.
///
/// Returns [WicketData] with wicket type, dismissed player, and optional fielder.
class WicketPanel extends StatefulWidget {
  final String onStrikeBatsmanId;
  final String nonStrikerId;
  final List<MatchPlayer> fieldingTeamPlayers;
  final Map<String, BatsmanStats> batsmanStats;

  const WicketPanel({
    super.key,
    required this.onStrikeBatsmanId,
    required this.nonStrikerId,
    required this.fieldingTeamPlayers,
    required this.batsmanStats,
  });

  /// Shows the wicket panel bottom sheet and returns [WicketData] or null.
  static Future<WicketData?> show(
    BuildContext context, {
    required String onStrikeBatsmanId,
    required String nonStrikerId,
    required List<MatchPlayer> fieldingTeamPlayers,
    required Map<String, BatsmanStats> batsmanStats,
  }) {
    return showModalBottomSheet<WicketData>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => WicketPanel(
        onStrikeBatsmanId: onStrikeBatsmanId,
        nonStrikerId: nonStrikerId,
        fieldingTeamPlayers: fieldingTeamPlayers,
        batsmanStats: batsmanStats,
      ),
    );
  }

  @override
  State<WicketPanel> createState() => _WicketPanelState();
}

class _WicketPanelState extends State<WicketPanel> {
  static const _wicketTypes = [
    'bowled',
    'caught',
    'run_out',
    'lbw',
    'stumped',
    'hit_wicket',
    'retired',
  ];

  static const _wicketLabels = {
    'bowled': 'Bowled',
    'caught': 'Caught',
    'run_out': 'Run Out',
    'lbw': 'LBW',
    'stumped': 'Stumped',
    'hit_wicket': 'Hit Wicket',
    'retired': 'Retired',
  };

  String? _selectedType;
  String? _selectedFielderId;
  String? _dismissedPlayerId;

  bool get _needsFielder =>
      _selectedType == 'caught' ||
      _selectedType == 'run_out' ||
      _selectedType == 'stumped';

  bool get _needsDismissedSelection => _selectedType == 'run_out';

  bool get _canConfirm {
    if (_selectedType == null) return false;
    if (_dismissedPlayerId == null) return false;
    if (_needsFielder && _selectedFielderId == null) return false;
    return true;
  }

  String _getPlayerName(String playerId) {
    // Check batting stats
    final stats = widget.batsmanStats[playerId];
    if (stats != null && stats.name != playerId) return stats.name;

    // Check fielding team
    for (final p in widget.fieldingTeamPlayers) {
      if (p.playerId == playerId) return p.playerName ?? 'Player';
    }
    return 'Player';
  }

  @override
  void initState() {
    super.initState();
    // Default dismissed player is the striker
    _dismissedPlayerId = widget.onStrikeBatsmanId;
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: ListView(
            controller: scrollController,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textDim,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                'WICKET',
                style: GoogleFonts.inter(
                  color: const Color(0xFFef4444),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 16),

              // Wicket type selection
              Text(
                'DISMISSAL TYPE',
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _wicketTypes.map((type) {
                  final isSelected = _selectedType == type;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedType = type;
                        _selectedFielderId = null;
                        // Reset dismissed player based on type
                        if (type != 'run_out') {
                          _dismissedPlayerId = widget.onStrikeBatsmanId;
                        }
                        // For stumped, auto-select keeper
                        if (type == 'stumped') {
                          final keeper = widget.fieldingTeamPlayers
                              .where((p) => p.isKeeper)
                              .toList();
                          if (keeper.isNotEmpty) {
                            _selectedFielderId = keeper.first.playerId;
                          }
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF7f1d1d)
                            : AppColors.bgMain,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFef4444).withValues(alpha: 0.5)
                              : AppColors.bgBorder,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        _wicketLabels[type] ?? type,
                        style: GoogleFonts.inter(
                          color: isSelected
                              ? const Color(0xFFfca5a5)
                              : AppColors.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              // Run Out: who is out?
              if (_needsDismissedSelection) ...[
                const SizedBox(height: 20),
                Text(
                  'WHO IS OUT?',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _batsmanOption(
                      widget.onStrikeBatsmanId,
                      '${_getPlayerName(widget.onStrikeBatsmanId)} (Striker)',
                    ),
                    const SizedBox(width: 10),
                    _batsmanOption(
                      widget.nonStrikerId,
                      '${_getPlayerName(widget.nonStrikerId)} (Non-striker)',
                    ),
                  ],
                ),
              ],

              // Fielder selection
              if (_needsFielder && _selectedType != null) ...[
                const SizedBox(height: 20),
                Text(
                  _selectedType == 'stumped'
                      ? 'WICKETKEEPER'
                      : 'FIELDER',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                ...widget.fieldingTeamPlayers.map((player) {
                  final isSelected =
                      _selectedFielderId == player.playerId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedFielderId = player.playerId;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? accent.withValues(alpha: 0.12)
                              : AppColors.bgMain,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? accent.withValues(alpha: 0.4)
                                : AppColors.bgBorder,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (isSelected)
                              Icon(Icons.check_circle,
                                  color: accent, size: 18)
                            else
                              Icon(Icons.circle_outlined,
                                  color: AppColors.textDim, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                player.playerName ?? 'Player',
                                style: GoogleFonts.inter(
                                  color: isSelected
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (player.isKeeper)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'WK',
                                  style: GoogleFonts.inter(
                                    color: accent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            if (player.isCaptain)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.textDim
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'C',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],

              const SizedBox(height: 24),

              // Confirm button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _canConfirm
                      ? () {
                          Navigator.pop(
                            context,
                            WicketData(
                              wicketType: _selectedType!,
                              dismissedPlayerId: _dismissedPlayerId!,
                              fielderId: _selectedFielderId,
                            ),
                          );
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7f1d1d),
                    disabledBackgroundColor:
                        const Color(0xFF7f1d1d).withValues(alpha: 0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Confirm Wicket',
                    style: GoogleFonts.inter(
                      color: _canConfirm
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.4),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _batsmanOption(String playerId, String label) {
    final isSelected = _dismissedPlayerId == playerId;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _dismissedPlayerId = playerId),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFF7f1d1d).withValues(alpha: 0.5)
                : AppColors.bgMain,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFef4444).withValues(alpha: 0.5)
                  : AppColors.bgBorder,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: isSelected
                  ? const Color(0xFFfca5a5)
                  : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

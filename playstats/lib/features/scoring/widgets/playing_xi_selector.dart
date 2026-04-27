import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/scoring/providers/match_setup_providers.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';

/// Player selection list widget for the Playing XI step.
///
/// Displays a checkbox list of players with name + jersey number.
/// Supports captain (C) and keeper (WK) badge toggling.
/// Returns the list of selected [SelectedPlayer] objects via [onChanged].
class PlayingXiSelector extends StatefulWidget {
  final String teamId;
  final String teamName;
  final List<PlayerData> availablePlayers;
  final List<SelectedPlayer> initialSelection;
  final SportTheme sportTheme;
  final ValueChanged<List<SelectedPlayer>> onChanged;

  const PlayingXiSelector({
    super.key,
    required this.teamId,
    required this.teamName,
    required this.availablePlayers,
    required this.initialSelection,
    required this.sportTheme,
    required this.onChanged,
  });

  @override
  State<PlayingXiSelector> createState() => _PlayingXiSelectorState();
}

class _PlayingXiSelectorState extends State<PlayingXiSelector> {
  late List<SelectedPlayer> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.initialSelection);
  }

  @override
  void didUpdateWidget(covariant PlayingXiSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teamId != widget.teamId) {
      _selected = List.from(widget.initialSelection);
    }
  }

  bool _isSelected(String playerId) {
    return _selected.any((p) => p.playerId == playerId);
  }

  SelectedPlayer? _findSelected(String playerId) {
    final idx = _selected.indexWhere((p) => p.playerId == playerId);
    return idx >= 0 ? _selected[idx] : null;
  }

  void _togglePlayer(PlayerData player) {
    setState(() {
      final idx = _selected.indexWhere((p) => p.playerId == player.id);
      if (idx >= 0) {
        _selected.removeAt(idx);
      } else {
        _selected.add(SelectedPlayer(
          playerId: player.id,
          teamId: widget.teamId,
          name: player.displayName ?? player.playerName,
          jerseyNumber: player.jerseyNumber,
        ));
      }
    });
    widget.onChanged(_selected);
  }

  void _toggleCaptain(String playerId) {
    setState(() {
      final idx = _selected.indexWhere((p) => p.playerId == playerId);
      if (idx < 0) return;

      // Remove captain from any other player
      for (int i = 0; i < _selected.length; i++) {
        if (_selected[i].isCaptain && i != idx) {
          _selected[i] = _selected[i].copyWith(isCaptain: false);
        }
      }
      // Toggle this player
      _selected[idx] = _selected[idx].copyWith(
        isCaptain: !_selected[idx].isCaptain,
      );
    });
    widget.onChanged(_selected);
  }

  void _toggleKeeper(String playerId) {
    setState(() {
      final idx = _selected.indexWhere((p) => p.playerId == playerId);
      if (idx < 0) return;

      // Remove keeper from any other player
      for (int i = 0; i < _selected.length; i++) {
        if (_selected[i].isKeeper && i != idx) {
          _selected[i] = _selected[i].copyWith(isKeeper: false);
        }
      }
      // Toggle this player
      _selected[idx] = _selected[idx].copyWith(
        isKeeper: !_selected[idx].isKeeper,
      );
    });
    widget.onChanged(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.sportTheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header with count ──
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.teamName.toUpperCase(),
              style: GoogleFonts.inter(
                color: AppColors.textHint,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${_selected.length}/${widget.availablePlayers.length} selected',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // ── Player list ──
        if (widget.availablePlayers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.bgBorder, width: 1),
            ),
            child: Column(
              children: [
                Icon(Icons.group_off_rounded,
                    color: AppColors.textDim, size: 32),
                const SizedBox(height: 8),
                Text(
                  'No players registered for this team',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else
          ...widget.availablePlayers.map((player) {
            final isSelected = _isSelected(player.id);
            final selectedPlayer = _findSelected(player.id);

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => _togglePlayer(player),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? accent.withValues(alpha: 0.06)
                        : AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? accent : AppColors.bgBorder,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Checkbox
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? accent
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isSelected
                                ? accent
                                : AppColors.textDim,
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 16)
                            : null,
                      ),
                      const SizedBox(width: 12),

                      // Jersey number badge
                      if (player.jerseyNumber != null) ...[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? accent.withValues(alpha: 0.15)
                                : AppColors.bgBorder,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              '${player.jerseyNumber}',
                              style: GoogleFonts.inter(
                                color: isSelected
                                    ? accent
                                    : AppColors.textMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],

                      // Player name
                      Expanded(
                        child: Text(
                          player.displayName ?? player.playerName,
                          style: GoogleFonts.inter(
                            color: isSelected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      // Captain / Keeper badges (only visible when selected)
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        _buildRoleBadge(
                          label: 'C',
                          isActive: selectedPlayer?.isCaptain ?? false,
                          accent: accent,
                          onTap: () => _toggleCaptain(player.id),
                        ),
                        const SizedBox(width: 6),
                        _buildRoleBadge(
                          label: 'WK',
                          isActive: selectedPlayer?.isKeeper ?? false,
                          accent: accent,
                          onTap: () => _toggleKeeper(player.id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildRoleBadge({
    required String label,
    required bool isActive,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive ? accent : AppColors.textDim,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: isActive ? Colors.white : AppColors.textDim,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';

/// Animated coin toss widget for pre-match setup.
///
/// Shows a circular "coin" that rotates on the Y-axis for 1.5 seconds,
/// alternating team initials, then lands on a random result.
/// The user can also manually tap a team card to override the result.
class TossWidget extends StatefulWidget {
  final String teamAId;
  final String teamBId;
  final String teamAName;
  final String teamBName;
  final SportTheme sportTheme;
  final String? selectedWinnerId;
  final String? tossDecision;
  final ValueChanged<String> onWinnerSelected;
  final ValueChanged<String> onDecisionSelected;

  const TossWidget({
    super.key,
    required this.teamAId,
    required this.teamBId,
    required this.teamAName,
    required this.teamBName,
    required this.sportTheme,
    this.selectedWinnerId,
    this.tossDecision,
    required this.onWinnerSelected,
    required this.onDecisionSelected,
  });

  @override
  State<TossWidget> createState() => _TossWidgetState();
}

class _TossWidgetState extends State<TossWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;
  bool _isFlipping = false;
  String? _coinResult; // teamId that the coin lands on

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );
    _flipController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _isFlipping = false;
        });
        // Notify parent of the random result
        if (_coinResult != null) {
          widget.onWinnerSelected(_coinResult!);
        }
      }
    });
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _flipCoin() {
    if (_isFlipping) return;

    // Pick a random winner
    final random = Random();
    _coinResult =
        random.nextBool() ? widget.teamAId : widget.teamBId;

    setState(() {
      _isFlipping = true;
    });
    _flipController.reset();
    _flipController.forward();
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.length == 1) {
      return words[0].substring(0, min(2, words[0].length)).toUpperCase();
    }
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.sportTheme.primary;
    final hasWinner = widget.selectedWinnerId != null;
    final winnerName = widget.selectedWinnerId == widget.teamAId
        ? widget.teamAName
        : widget.selectedWinnerId == widget.teamBId
            ? widget.teamBName
            : null;

    return Column(
      children: [
        // ── Coin ──
        Center(
          child: AnimatedBuilder(
            animation: _flipAnimation,
            builder: (context, child) {
              // Total rotations: 5 full turns
              final angle = _flipAnimation.value * pi * 10;
              // Determine which "side" is showing
              final showTeamA = (cos(angle) >= 0);
              final displayInitials = showTeamA
                  ? _getInitials(widget.teamAName)
                  : _getInitials(widget.teamBName);

              // When animation completes, show the result
              final String initials;
              if (!_isFlipping && _coinResult != null && widget.selectedWinnerId != null) {
                initials = widget.selectedWinnerId == widget.teamAId
                    ? _getInitials(widget.teamAName)
                    : _getInitials(widget.teamBName);
              } else if (_isFlipping) {
                initials = displayInitials;
              } else {
                initials = '?';
              }

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(_isFlipping ? angle : 0),
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        accent,
                        accent.withValues(alpha: 0.7),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.3),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      initials,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 16),

        // ── Flip Coin button ──
        if (!hasWinner)
          GestureDetector(
            onTap: _isFlipping ? null : _flipCoin,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                color: _isFlipping
                    ? AppColors.bgBorder
                    : accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isFlipping
                      ? AppColors.bgBorder
                      : accent.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Text(
                _isFlipping ? 'Flipping...' : 'Flip Coin',
                style: GoogleFonts.inter(
                  color: _isFlipping ? AppColors.textMuted : accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),

        const SizedBox(height: 20),

        // ── Manual team selection ──
        Text(
          'OR TAP TO SELECT',
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildTeamCard(
                name: widget.teamAName,
                teamId: widget.teamAId,
                accent: accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTeamCard(
                name: widget.teamBName,
                teamId: widget.teamBId,
                accent: accent,
              ),
            ),
          ],
        ),

        // ── Toss decision ──
        if (hasWinner) ...[
          const SizedBox(height: 24),
          Text(
            'CHOOSE TO...',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDecisionPill(
                  label: 'Bat First',
                  value: 'bat',
                  accent: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDecisionPill(
                  label: 'Bowl First',
                  value: 'bowl',
                  accent: accent,
                ),
              ),
            ],
          ),
        ],

        // ── Summary text ──
        if (hasWinner && widget.tossDecision != null) ...[
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: accent.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: Text(
              '$winnerName won the toss and chose to ${widget.tossDecision == 'bat' ? 'bat' : 'bowl'}',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: accent,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTeamCard({
    required String name,
    required String teamId,
    required Color accent,
  }) {
    final isSelected = widget.selectedWinnerId == teamId;

    return GestureDetector(
      onTap: _isFlipping
          ? null
          : () => widget.onWinnerSelected(teamId),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.1)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? accent : AppColors.bgBorder,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected
                    ? accent.withValues(alpha: 0.15)
                    : AppColors.bgBorder,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  _getInitials(name),
                  style: GoogleFonts.inter(
                    color: isSelected ? accent : AppColors.textMuted,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: isSelected
                    ? AppColors.textPrimary
                    : AppColors.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(height: 4),
              Icon(Icons.check_circle_rounded, color: accent, size: 20),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDecisionPill({
    required String label,
    required String value,
    required Color accent,
  }) {
    final isSelected = widget.tossDecision == value;

    return GestureDetector(
      onTap: () => widget.onDecisionSelected(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.1)
              : AppColors.bgCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? accent : AppColors.bgBorder,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                value == 'bat'
                    ? Icons.sports_cricket_rounded
                    : Icons.sports_baseball_rounded,
                color: isSelected ? accent : AppColors.textMuted,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected ? accent : AppColors.textMuted,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// AnimatedBuilder is the same as AnimatedWidget but using a builder pattern.
/// Flutter's built-in AnimatedBuilder does exactly this.

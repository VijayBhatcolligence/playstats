import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';

/// Toggle state for extras.
class ExtrasState {
  final bool isWide;
  final bool isNoBall;
  final bool isBye;
  final bool isLegBye;

  const ExtrasState({
    this.isWide = false,
    this.isNoBall = false,
    this.isBye = false,
    this.isLegBye = false,
  });

  bool get hasExtra => isWide || isNoBall || isBye || isLegBye;

  ExtrasState copyWith({
    bool? isWide,
    bool? isNoBall,
    bool? isBye,
    bool? isLegBye,
  }) {
    return ExtrasState(
      isWide: isWide ?? this.isWide,
      isNoBall: isNoBall ?? this.isNoBall,
      isBye: isBye ?? this.isBye,
      isLegBye: isLegBye ?? this.isLegBye,
    );
  }
}

/// Row of toggle buttons: Wide, No-ball, Bye, Leg-bye.
///
/// Wide and No-ball are mutually exclusive.
/// Bye and Leg-bye are mutually exclusive.
/// When toggled, highlighted with accent color.
class ExtrasPanel extends StatelessWidget {
  final ExtrasState state;
  final bool enabled;
  final ValueChanged<ExtrasState> onChanged;

  const ExtrasPanel({
    super.key,
    required this.state,
    required this.enabled,
    required this.onChanged,
  });

  void _toggleWide() {
    if (!enabled) return;
    onChanged(ExtrasState(
      isWide: !state.isWide,
      isNoBall: false, // mutually exclusive
      isBye: state.isBye,
      isLegBye: state.isLegBye,
    ));
  }

  void _toggleNoBall() {
    if (!enabled) return;
    onChanged(ExtrasState(
      isWide: false, // mutually exclusive
      isNoBall: !state.isNoBall,
      isBye: state.isBye,
      isLegBye: state.isLegBye,
    ));
  }

  void _toggleBye() {
    if (!enabled) return;
    onChanged(ExtrasState(
      isWide: state.isWide,
      isNoBall: state.isNoBall,
      isBye: !state.isBye,
      isLegBye: false, // mutually exclusive
    ));
  }

  void _toggleLegBye() {
    if (!enabled) return;
    onChanged(ExtrasState(
      isWide: state.isWide,
      isNoBall: state.isNoBall,
      isBye: false, // mutually exclusive
      isLegBye: !state.isLegBye,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket.primary;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1.0 : 0.4,
      child: Row(
        children: [
          Expanded(child: _pill('Wide', state.isWide, accent, _toggleWide)),
          const SizedBox(width: 8),
          Expanded(
              child: _pill('No-ball', state.isNoBall, accent, _toggleNoBall)),
          const SizedBox(width: 8),
          Expanded(child: _pill('Bye', state.isBye, accent, _toggleBye)),
          const SizedBox(width: 8),
          Expanded(
              child: _pill('Leg-bye', state.isLegBye, accent, _toggleLegBye)),
        ],
      ),
    );
  }

  Widget _pill(String label, bool active, Color accent, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 40,
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.15)
              : AppColors.bgBorder,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.5)
                : AppColors.bgBorder,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: active ? accent : AppColors.textMuted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

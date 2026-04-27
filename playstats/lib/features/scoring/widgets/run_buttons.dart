import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';

/// Six circular/rounded run buttons: 0, 1, 2, 3, 4, 6.
///
/// 4 = blue tint, 6 = green tint. Large tap targets (min 56px).
/// Calls [onRun] with (runs, isFour, isSix).
class RunButtons extends StatelessWidget {
  final bool enabled;
  final void Function(int runs, bool isFour, bool isSix) onRun;

  const RunButtons({
    super.key,
    required this.enabled,
    required this.onRun,
  });

  static const _runValues = [0, 1, 2, 3, 4, 6];

  Color _bgColor(int runs) {
    if (runs == 0) return const Color(0xFF374151); // gray
    if (runs == 4) return const Color(0xFF1e3a5f); // blue tint
    if (runs == 6) return const Color(0xFF064e3b); // green tint
    return AppColors.bgCard;
  }

  Color _borderColor(int runs) {
    if (runs == 4) return const Color(0xFF3b82f6).withValues(alpha: 0.4);
    if (runs == 6) return const Color(0xFF10b981).withValues(alpha: 0.4);
    return AppColors.bgBorder;
  }

  Color _textColor(int runs) {
    if (runs == 4) return const Color(0xFF60a5fa);
    if (runs == 6) return const Color(0xFF34d399);
    return AppColors.textPrimary;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: _runValues.map((runs) {
        final isFour = runs == 4;
        final isSix = runs == 6;

        return GestureDetector(
          onTap: enabled ? () => onRun(runs, isFour, isSix) : null,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: enabled ? 1.0 : 0.4,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: _bgColor(runs),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _borderColor(runs),
                  width: 1.5,
                ),
                boxShadow: (isFour || isSix)
                    ? [
                        BoxShadow(
                          color: _bgColor(runs).withValues(alpha: 0.3),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                '$runs',
                style: GoogleFonts.inter(
                  color: _textColor(runs),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

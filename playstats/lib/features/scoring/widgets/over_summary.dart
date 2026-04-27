import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/scoring/models/ball_event.dart';

/// Horizontal row showing balls in the current over.
///
/// Each ball is a small circle/badge with color coding:
/// - 0 = gray dot (".")
/// - 1-3 = white
/// - 4 = blue
/// - 6 = green
/// - W = red
/// - Wd = yellow
/// - Nb = yellow
///
/// Scrollable for overs with extras (> 6 entries).
class OverSummary extends StatelessWidget {
  final List<BallEvent> balls;
  final int overNumber;

  const OverSummary({
    super.key,
    required this.balls,
    required this.overNumber,
  });

  Color _ballBg(BallEvent ball) {
    if (ball.isWicket) return const Color(0xFF7f1d1d);
    if (ball.isWide || ball.isNoBall) return const Color(0xFF713f12);
    if (ball.isBoundarySix) return const Color(0xFF064e3b);
    if (ball.isBoundaryFour) return const Color(0xFF1e3a5f);
    if (ball.runsScored == 0 && !ball.isBye && !ball.isLegBye) {
      return const Color(0xFF374151);
    }
    return AppColors.bgCard;
  }

  Color _ballBorder(BallEvent ball) {
    if (ball.isWicket) return const Color(0xFFef4444).withValues(alpha: 0.5);
    if (ball.isWide || ball.isNoBall) {
      return const Color(0xFFf59e0b).withValues(alpha: 0.5);
    }
    if (ball.isBoundarySix) {
      return const Color(0xFF10b981).withValues(alpha: 0.5);
    }
    if (ball.isBoundaryFour) {
      return const Color(0xFF3b82f6).withValues(alpha: 0.5);
    }
    return AppColors.bgBorder;
  }

  Color _textColor(BallEvent ball) {
    if (ball.isWicket) return const Color(0xFFfca5a5);
    if (ball.isWide || ball.isNoBall) return const Color(0xFFfcd34d);
    if (ball.isBoundarySix) return const Color(0xFF34d399);
    if (ball.isBoundaryFour) return const Color(0xFF60a5fa);
    if (ball.runsScored == 0 && !ball.isBye && !ball.isLegBye) {
      return AppColors.textDim;
    }
    return AppColors.textPrimary;
  }

  String _ballText(BallEvent ball) {
    if (ball.isWicket) return 'W';
    if (ball.isWide) return 'Wd';
    if (ball.isNoBall) return 'Nb';
    if (ball.isBye) return '${ball.extraRuns}b';
    if (ball.isLegBye) return '${ball.extraRuns}lb';
    if (ball.runsScored == 0) return '.';
    return '${ball.runsScored}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgCard.withValues(alpha: 0.5),
        border: Border(
          top: BorderSide(color: AppColors.bgBorder, width: 0.5),
          bottom: BorderSide(color: AppColors.bgBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Text(
            'Over ${overNumber + 1}',
            style: GoogleFonts.inter(
              color: AppColors.textHint,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: balls.isEmpty
                ? Text(
                    'No balls bowled',
                    style: GoogleFonts.inter(
                      color: AppColors.textDim,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: balls.map((ball) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _ballBg(ball),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _ballBorder(ball),
                                width: 1,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _ballText(ball),
                              style: GoogleFonts.inter(
                                color: _textColor(ball),
                                fontSize: _ballText(ball).length > 2
                                    ? 8
                                    : _ballText(ball).length > 1
                                        ? 9
                                        : 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

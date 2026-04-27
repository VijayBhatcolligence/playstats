import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Displays who is currently serving in badminton.
///
/// Shows a shuttlecock emoji and the server's name on a tinted background.
/// Service rules in badminton singles: the winner of each rally serves next.
class ServiceIndicator extends StatelessWidget {
  final String serverName;
  final Color accentColor;

  const ServiceIndicator({
    super.key,
    required this.serverName,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    if (serverName.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Shuttlecock emoji
          Text(
            '\u{1F3F8}',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(width: 8),
          Text(
            '$serverName serving',
            style: GoogleFonts.inter(
              color: accentColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

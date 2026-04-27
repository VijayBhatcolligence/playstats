import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/shared/providers/sport_provider.dart';
import 'package:playstats/shared/widgets/queue_status_badge.dart';

class AppHeader extends ConsumerWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sportTheme = ref.watch(sportThemeProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // PlayStats gradient logo
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [sportTheme.primary, sportTheme.secondary],
            ).createShader(bounds),
            child: Text(
              'PlayStats',
              style: GoogleFonts.inter(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),

          // Queue badge + Avatar
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const QueueStatusBadge(),
              const SizedBox(width: 10),
              // Avatar circle
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: sportTheme.gradient,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    'U',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF111111),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

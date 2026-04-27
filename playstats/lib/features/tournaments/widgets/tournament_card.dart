import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/auth/auth_service.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

class TournamentCard extends ConsumerWidget {
  final TournamentData data;
  final VoidCallback? onTap;

  const TournamentCard({super.key, required this.data, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sportTheme = ref.watch(sportThemeProvider);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.bgBorder, width: 1),
        ),
        child: Row(
          children: [
            // Left accent border
            Container(
              width: 3,
              height: 100,
              decoration: BoxDecoration(
                color: sportTheme.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                ),
              ),
            ),

            // Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title row with status badge + mine badge
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            data.name,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _MineBadge(createdBy: data.createdBy),
                        const SizedBox(width: 6),
                        _buildStatusBadge(sportTheme),
                      ],
                    ),

                    const SizedBox(height: 6),

                    // Format
                    Text(
                      data.format,
                      style: GoogleFonts.inter(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Progress bar
                    _buildProgressBar(sportTheme),

                    const SizedBox(height: 8),

                    // Venue + team count
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                color: AppColors.textDim,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  data.venue != 'No venue'
                                      ? data.venue
                                      : 'No venue set',
                                  style: GoogleFonts.inter(
                                    color: AppColors.textDim,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${data.teamCount}${data.maxTeams > 0 ? '/${data.maxTeams}' : ''} teams',
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(SportTheme sportTheme) {
    Color bgColor;
    Color textColor;
    String text;

    switch (data.statusEnum) {
      case TournamentStatus.active:
        bgColor = sportTheme.bgTint;
        textColor = sportTheme.primary;
        text = 'ACTIVE';
        break;
      case TournamentStatus.upcoming:
        bgColor = const Color(0xFF1e293b);
        textColor = AppColors.textMuted;
        text = 'UPCOMING';
        break;
      case TournamentStatus.finished:
        bgColor = AppColors.finishedBg;
        textColor = AppColors.finishedText;
        text = 'FINISHED';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildProgressBar(SportTheme sportTheme) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: data.progress,
        backgroundColor: AppColors.bgBorder,
        valueColor: AlwaysStoppedAnimation<Color>(sportTheme.primary),
        minHeight: 4,
      ),
    );
  }
}

/// Shows a "MINE" badge if the tournament was created by the current user
class _MineBadge extends StatefulWidget {
  final String createdBy;

  const _MineBadge({required this.createdBy});

  @override
  State<_MineBadge> createState() => _MineBadgeState();
}

class _MineBadgeState extends State<_MineBadge> {
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadUserId();
  }

  Future<void> _loadUserId() async {
    final userId = await AuthService().getUserId();
    if (mounted) setState(() => _userId = userId);
  }

  @override
  Widget build(BuildContext context) {
    if (_userId == null || _userId != widget.createdBy) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF3b82f6).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'MINE',
        style: GoogleFonts.inter(
          color: const Color(0xFF3b82f6),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

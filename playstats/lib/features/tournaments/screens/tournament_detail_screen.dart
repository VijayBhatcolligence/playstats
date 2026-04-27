import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:playstats/core/auth/auth_service.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/features/tournaments/widgets/add_team_panel.dart';
import 'package:playstats/features/tournaments/widgets/add_player_panel.dart';
import 'package:playstats/features/tournaments/widgets/fixture_generator_panel.dart';
import 'package:playstats/features/matches/screens/match_detail_screen.dart';
import 'package:playstats/shared/providers/sport_provider.dart';
import 'package:playstats/core/api/vercel_api_service.dart';

class TournamentDetailScreen extends ConsumerStatefulWidget {
  final TournamentData tournament;

  const TournamentDetailScreen({super.key, required this.tournament});

  @override
  ConsumerState<TournamentDetailScreen> createState() =>
      _TournamentDetailScreenState();
}

class _TournamentDetailScreenState
    extends ConsumerState<TournamentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _matchFilter = 'All';
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadUserId();
  }

  Future<void> _loadUserId() async {
    final userId = await AuthService().getUserId();
    if (mounted) setState(() => _currentUserId = userId);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get _isOwner =>
      _currentUserId != null && _currentUserId == widget.tournament.createdBy;

  @override
  Widget build(BuildContext context) {
    final sportTheme = ref.watch(sportThemeProvider);
    final t = widget.tournament;

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──
            _buildHeader(sportTheme, t),

            // ── Info Strip ──
            _buildInfoStrip(sportTheme, t),

            const SizedBox(height: 8),

            // ── Tab Bar ──
            _buildTabBar(sportTheme),

            // ── Tab Content ──
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildMatchesTab(sportTheme, t),
                  _buildTeamsTab(sportTheme, t),
                  _buildStandingsTab(sportTheme, t),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Header ─────────────────────────────────────────────────────────────
  Widget _buildHeader(dynamic sportTheme, TournamentData t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.bgBorder),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              t.name,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_isOwner)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded,
                  color: AppColors.textMuted),
              color: AppColors.bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.bgBorder),
              ),
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    // TODO: Edit tournament
                    break;
                  case 'delete':
                    _confirmDeleteTournament(context);
                    break;
                  case 'share':
                    // TODO: Share tournament
                    break;
                }
              },
              itemBuilder: (_) => [
                _popupItem('edit', Icons.edit_outlined, 'Edit Tournament'),
                _popupItem('share', Icons.share_outlined, 'Share'),
                _popupItem('delete', Icons.delete_outline, 'Delete',
                    color: AppColors.liveRed),
              ],
            ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _popupItem(
    String value,
    IconData icon,
    String label, {
    Color? color,
  }) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: color ?? AppColors.textMuted, size: 18),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.inter(
              color: color ?? AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Info Strip ─────────────────────────────────────────────────────────
  Widget _buildInfoStrip(dynamic sportTheme, TournamentData t) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [sportTheme.bgTint, AppColors.bgCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: sportTheme.borderTint, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status + Format row
          Row(
            children: [
              _buildStatusBadge(sportTheme, t),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  t.format,
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${t.teamCount} teams',
                style: GoogleFonts.inter(
                  color: sportTheme.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Venue row
          if (t.venue != 'No venue')
            Row(
              children: [
                Icon(Icons.location_on_outlined,
                    color: AppColors.textMuted, size: 15),
                const SizedBox(width: 5),
                Text(
                  '${t.venue}${t.city.isNotEmpty ? ', ${t.city}' : ''}',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

          if (t.startDate != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.calendar_today_outlined,
                    color: AppColors.textMuted, size: 14),
                const SizedBox(width: 5),
                Text(
                  _formatDateRange(t.startDate, t.endDate),
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),

          // Progress bar
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: t.matchProgress,
                    backgroundColor: AppColors.bgBorder,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(sportTheme.primary),
                    minHeight: 5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${t.completedMatchCount}/${t.matchCount} matches',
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
    );
  }

  String _formatDateRange(String? start, String? end) {
    try {
      final fmt = DateFormat('MMM dd');
      final s = start != null ? fmt.format(DateTime.parse(start)) : '';
      final e = end != null ? fmt.format(DateTime.parse(end)) : '';
      if (s.isNotEmpty && e.isNotEmpty) return '$s - $e';
      if (s.isNotEmpty) return 'Starts $s';
      return '';
    } catch (_) {
      return '';
    }
  }

  Widget _buildStatusBadge(dynamic sportTheme, TournamentData t) {
    Color bgColor;
    Color textColor;
    String text;

    switch (t.statusEnum) {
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  // ─── Tab Bar ────────────────────────────────────────────────────────────
  Widget _buildTabBar(dynamic sportTheme) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: sportTheme.bgTint,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: sportTheme.borderTint),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: sportTheme.primary,
        unselectedLabelColor: AppColors.textMuted,
        labelStyle: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.all(4),
        tabs: const [
          Tab(text: 'Matches'),
          Tab(text: 'Teams'),
          Tab(text: 'Standings'),
        ],
      ),
    );
  }

  // ─── MATCHES TAB ────────────────────────────────────────────────────────
  Widget _buildMatchesTab(dynamic sportTheme, TournamentData t) {
    final matchesAsync = ref.watch(tournamentMatchesProvider(t.id));

    return matchesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.textMuted),
      ),
      error: (e, _) => _buildErrorState('Failed to load matches'),
      data: (matches) {
        if (matches.isEmpty) {
          return _buildNoMatchesState(sportTheme, t);
        }

        // Filter
        final filtered = _matchFilter == 'All'
            ? matches
            : matches
                .where((m) =>
                    m.status.toLowerCase() == _matchFilter.toLowerCase())
                .toList();

        return Column(
          children: [
            const SizedBox(height: 12),
            // Filter pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: ['All', 'Upcoming', 'Live', 'Completed']
                    .map((f) => _buildFilterPill(f, sportTheme))
                    .toList(),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No $_matchFilter matches',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) =>
                          _buildMatchCard(filtered[i], sportTheme),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFilterPill(String label, dynamic sportTheme) {
    final isActive = _matchFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _matchFilter = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: isActive
              ? sportTheme.pillActiveDecoration
              : BoxDecoration(
                  color: AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(20),
                ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: isActive ? sportTheme.primary : AppColors.textHint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMatchCard(MatchData match, dynamic sportTheme) {
    Color statusColor;
    String statusText;
    switch (match.status.toLowerCase()) {
      case 'live':
      case 'in_progress':
        statusColor = AppColors.liveRed;
        statusText = 'LIVE';
        break;
      case 'completed':
      case 'finished':
        statusColor = AppColors.finishedText;
        statusText = 'COMPLETED';
        break;
      default:
        statusColor = AppColors.textMuted;
        statusText = 'UPCOMING';
    }

    return GestureDetector(
      onTap: () async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MatchDetailScreen(matchId: match.id),
          ),
        );
        // Refresh matches list if match was deleted or modified
        if (result == 'deleted' && mounted) {
          ref.invalidate(tournamentMatchesProvider(widget.tournament.id));
        }
      },
      onLongPress: _isOwner
          ? () => _confirmDeleteMatch(match.id, match.team1Name, match.team2Name)
          : null,
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bgBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Round label + status
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (match.round != null)
                Text(
                  match.round!,
                  style: GoogleFonts.inter(
                    color: AppColors.textDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (match.matchNumber != null)
                Text(
                  'Match #${match.matchNumber}',
                  style: GoogleFonts.inter(
                    color: AppColors.textDim,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusText,
                  style: GoogleFonts.inter(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Team 1
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  match.team1Name,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                match.score1Display,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(height: 1, color: AppColors.bgBorder),
          const SizedBox(height: 4),
          // Team 2
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  match.team2Name,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                match.score2Display,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _confirmDeleteMatch(
      String matchId, String team1, String team2) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Delete Match',
          style: GoogleFonts.inter(
            color: AppColors.liveRed,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Delete $team1 vs $team2? This will permanently remove the match and all scoring data.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Delete',
              style: GoogleFonts.inter(
                color: AppColors.liveRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final api = VercelApiService();
        await api.post('/api/scoring', {
          'action': 'delete-match',
          'matchId': matchId,
        });

        if (mounted) {
          ref.invalidate(tournamentMatchesProvider(widget.tournament.id));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Match deleted',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              backgroundColor: const Color(0xFF065F46),
            ),
          );
        }
      } catch (e) {
        debugPrint('[TOURNAMENT] Delete match failed: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to delete match',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
              backgroundColor: AppColors.liveRed,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmDeleteTournament(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.bgBorder),
        ),
        title: Text(
          'Delete Tournament',
          style: GoogleFonts.inter(
            color: AppColors.liveRed,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Delete "${widget.tournament.name}"? This will permanently remove the tournament, all teams, matches, and scoring data.',
          style: GoogleFonts.inter(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: GoogleFonts.inter(
                    color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete',
                style: GoogleFonts.inter(
                    color: AppColors.liveRed, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final api = VercelApiService();
        await api.post('/api/scoring', {
          'action': 'delete-tournament',
          'tournamentId': widget.tournament.id,
        });

        if (mounted) {
          ref.invalidate(tournamentsProvider);
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Tournament deleted',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              backgroundColor: const Color(0xFF065F46),
            ),
          );
        }
      } catch (e) {
        debugPrint('[TOURNAMENT] Delete failed: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete tournament',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.liveRed,
            ),
          );
        }
      }
    }
  }

  Widget _buildNoMatchesState(dynamic sportTheme, TournamentData t) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Icon(
            Icons.sports_rounded,
            color: AppColors.textDim,
            size: 56,
          ),
          const SizedBox(height: 14),
          Text(
            'No matches yet',
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Generate fixtures or create matches manually',
            style: GoogleFonts.inter(
              color: AppColors.textDim,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (_isOwner) ...[
            const SizedBox(height: 28),
            _buildActionCard(
              icon: Icons.auto_fix_high_rounded,
              title: 'Generate Fixtures',
              subtitle: 'Auto-generate match schedule',
              sportTheme: sportTheme,
              onTap: () => showFixtureGeneratorPanel(context, t.id),
            ),
            const SizedBox(height: 12),
            _buildActionCard(
              icon: Icons.add_circle_outline_rounded,
              title: 'Create Match Manually',
              subtitle: 'Add individual matches one by one',
              sportTheme: sportTheme,
              onTap: () => showFixtureGeneratorPanel(context, t.id),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required dynamic sportTheme,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sportTheme.borderTint),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: sportTheme.bgTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: sportTheme.primary, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textDim,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // ─── TEAMS TAB ──────────────────────────────────────────────────────────
  Widget _buildTeamsTab(dynamic sportTheme, TournamentData t) {
    final teamsAsync = ref.watch(tournamentTeamsProvider(t.id));

    return teamsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.textMuted),
      ),
      error: (e, _) => _buildErrorState('Failed to load teams'),
      data: (teams) {
        return Column(
          children: [
            // Add Team button
            if (_isOwner)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: GestureDetector(
                  onTap: () => showAddTeamPanel(context, t.id, () {
                    ref.invalidate(tournamentTeamsProvider(t.id));
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: sportTheme.gradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_rounded,
                            color: Color(0xFF111111), size: 20),
                        const SizedBox(width: 6),
                        Text(
                          'Add Team',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF111111),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            if (teams.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.groups_outlined,
                          color: AppColors.textDim, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        'No teams added yet',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: teams.length,
                  itemBuilder: (_, i) =>
                      _buildTeamCard(teams[i], sportTheme, t),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTeamCard(
      TeamData team, dynamic sportTheme, TournamentData tournament) {
    return GestureDetector(
      onTap: () => _showTeamDetailPanel(team, sportTheme, tournament),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.bgBorder),
        ),
        child: Row(
          children: [
            // Team logo placeholder
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: sportTheme.bgTint,
                borderRadius: BorderRadius.circular(12),
                image: team.logoUrl != null
                    ? DecorationImage(
                        image: NetworkImage(team.logoUrl!),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: team.logoUrl == null
                  ? Center(
                      child: Text(
                        team.name.isNotEmpty
                            ? team.name[0].toUpperCase()
                            : '?',
                        style: GoogleFonts.inter(
                          color: sportTheme.primary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    team.name,
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (team.captainName != null) ...[
                        Icon(Icons.person_outline,
                            color: AppColors.textDim, size: 13),
                        const SizedBox(width: 3),
                        Text(
                          team.captainName!,
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Icon(Icons.groups_outlined,
                          color: AppColors.textDim, size: 13),
                      const SizedBox(width: 3),
                      Text(
                        '${team.playerCount} players',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AppColors.textDim, size: 22),
          ],
        ),
      ),
    );
  }

  void _showTeamDetailPanel(
      TeamData team, dynamic sportTheme, TournamentData tournament) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TeamDetailPanel(
        team: team,
        sportTheme: sportTheme,
        tournamentId: tournament.id,
        isOwner: _isOwner,
        onRefresh: () {
          ref.invalidate(tournamentTeamsProvider(tournament.id));
        },
      ),
    );
  }

  // ─── STANDINGS TAB ──────────────────────────────────────────────────────
  Widget _buildStandingsTab(dynamic sportTheme, TournamentData t) {
    final pointsAsync = ref.watch(pointsTableProvider(t.id));

    return pointsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.textMuted),
      ),
      error: (e, _) => _buildErrorState('Failed to load standings'),
      data: (entries) {
        if (entries.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.leaderboard_outlined,
                    color: AppColors.textDim, size: 48),
                const SizedBox(height: 12),
                Text(
                  'No standings yet',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Standings will appear after matches are played',
                  style: GoogleFonts.inter(
                    color: AppColors.textDim,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.bgBorder),
            ),
            child: Column(
              children: [
                // Table header
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.bgBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 30),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Team',
                          style: GoogleFonts.inter(
                            color: AppColors.textHint,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      _tableHeader('P'),
                      _tableHeader('W'),
                      _tableHeader('L'),
                      _tableHeader('Pts'),
                    ],
                  ),
                ),
                // Rows
                ...entries.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final e = entry.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      border: idx < entries.length - 1
                          ? const Border(
                              bottom: BorderSide(color: AppColors.bgBorder),
                            )
                          : null,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${idx + 1}',
                            style: GoogleFonts.inter(
                              color: AppColors.textMuted,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            e.teamName,
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _tableCell('${e.played}'),
                        _tableCell('${e.won}'),
                        _tableCell('${e.lost}'),
                        _tableCell(
                          '${e.points}',
                          highlight: true,
                          sportTheme: sportTheme,
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tableHeader(String text) {
    return SizedBox(
      width: 40,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.inter(
            color: AppColors.textHint,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _tableCell(String text,
      {bool highlight = false, dynamic sportTheme}) {
    return SizedBox(
      width: 40,
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.inter(
            color: highlight
                ? (sportTheme?.primary ?? AppColors.textPrimary)
                : AppColors.textSecondary,
            fontSize: 13,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ─── Shared ─────────────────────────────────────────────────────────────
  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: AppColors.liveRed, size: 40),
          const SizedBox(height: 10),
          Text(
            message,
            style: GoogleFonts.inter(
              color: AppColors.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Team Detail Slide-up Panel ─────────────────────────────────────────────
class _TeamDetailPanel extends StatelessWidget {
  final TeamData team;
  final dynamic sportTheme;
  final String tournamentId;
  final bool isOwner;
  final VoidCallback onRefresh;

  const _TeamDetailPanel({
    required this.team,
    required this.sportTheme,
    required this.tournamentId,
    required this.isOwner,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.7,
      decoration: const BoxDecoration(
        color: AppColors.bgMain,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.bgBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // Team header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: sportTheme.bgTint,
                    borderRadius: BorderRadius.circular(14),
                    image: team.logoUrl != null
                        ? DecorationImage(
                            image: NetworkImage(team.logoUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: team.logoUrl == null
                      ? Center(
                          child: Text(
                            team.name.isNotEmpty
                                ? team.name[0].toUpperCase()
                                : '?',
                            style: GoogleFonts.inter(
                              color: sportTheme.primary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        team.name,
                        style: GoogleFonts.inter(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (team.captainName != null)
                        Text(
                          'Captain: ${team.captainName}',
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Add Player button
          if (isOwner)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  showAddPlayerPanel(context, team.id, () {
                    onRefresh();
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: sportTheme.gradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.person_add_alt_1_rounded,
                          color: Color(0xFF111111), size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'Add Player',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF111111),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // Player list header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'PLAYERS (${team.playerCount})',
                style: GoogleFonts.inter(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          Expanded(
            child: team.players.isEmpty
                ? Center(
                    child: Text(
                      'No players added yet',
                      style: GoogleFonts.inter(
                        color: AppColors.textMuted,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: team.players.length,
                    itemBuilder: (_, i) {
                      final p = team.players[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.bgBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: sportTheme.bgTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  p.jerseyNumber?.toString() ?? '#',
                                  style: GoogleFonts.inter(
                                    color: sportTheme.primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.displayName ?? 'Unknown Player',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (p.phoneNumber != null)
                                    Text(
                                      p.phoneNumber!,
                                      style: GoogleFonts.inter(
                                        color: AppColors.textDim,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

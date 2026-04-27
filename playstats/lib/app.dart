import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/auth/auth_provider.dart';
import 'package:playstats/features/auth/screens/phone_entry_screen.dart';
import 'package:playstats/features/create/widgets/create_panel.dart';
import 'package:playstats/features/dashboard/screens/dashboard_screen.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:playstats/core/offline/connectivity_provider.dart';
import 'package:playstats/core/offline/queue_notifier.dart';
import 'package:playstats/features/dashboard/providers/dashboard_providers.dart';
import 'package:playstats/features/profile/screens/profile_screen.dart';
import 'package:playstats/features/tournaments/screens/tournament_list_screen.dart';
import 'package:playstats/features/tournaments/providers/tournament_providers.dart';
import 'package:playstats/shared/widgets/bottom_nav.dart';
import 'package:playstats/shared/widgets/fab_button.dart';

class PlayStatsApp extends ConsumerStatefulWidget {
  const PlayStatsApp({super.key});

  @override
  ConsumerState<PlayStatsApp> createState() => _PlayStatsAppState();
}

class _PlayStatsAppState extends ConsumerState<PlayStatsApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    Future.microtask(
        () => ref.read(authStateProvider.notifier).checkAuthStatus());
  }

  @override
  Widget build(BuildContext context) {
    // Listen to auth state changes and swap the entire navigator
    ref.listen<AuthState>(authStateProvider, (previous, next) {
      debugPrint('[APP] Auth changed: ${previous?.status} → ${next.status}');
      if (next.status == AuthStatus.authenticated &&
          previous?.status != AuthStatus.authenticated) {
        // Signed in → go to home, clear all routes
        _navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const _MainShell()),
          (_) => false,
        );
      } else if (next.status == AuthStatus.unauthenticated &&
          previous?.status == AuthStatus.authenticated) {
        // Signed out → go to login, clear all routes
        _navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const PhoneEntryScreen()),
          (_) => false,
        );
      }
    });

    final authState = ref.watch(authStateProvider);

    // Determine initial screen
    Widget home;
    if (authState.status == AuthStatus.authenticated) {
      home = const _MainShell();
    } else if (authState.status == AuthStatus.initial ||
        authState.status == AuthStatus.loading) {
      home = const Scaffold(
        backgroundColor: AppColors.bgAuth,
        body: Center(child: CircularProgressIndicator()),
      );
    } else {
      home = const PhoneEntryScreen();
    }

    return MaterialApp(
      title: 'PlayStats',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      navigatorKey: _navigatorKey,
      home: home,
    );
  }
}

/// The main app shell with bottom navigation and FAB.
class _MainShell extends ConsumerStatefulWidget {
  const _MainShell();

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(bottomNavIndexProvider);

    // Auto-flush offline queue when connectivity changes to online
    ref.listen(connectivityProvider, (_, next) {
      next.whenData((results) {
        final isOnline = results.any((r) =>
            r == ConnectivityResult.wifi ||
            r == ConnectivityResult.mobile ||
            r == ConnectivityResult.ethernet);
        if (isOnline) {
          ref.read(queueNotifierProvider.notifier).flush();
        }
      });
    });

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: IndexedStack(
        index: currentIndex,
        children: const [
          DashboardScreen(),
          TournamentListScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: const BottomNav(),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: FabButton(
          onTap: () => showCreatePanel(context),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/theme/sport_theme.dart';

/// Currently selected sport
final sportProvider = StateProvider<String>((ref) => 'cricket');

/// Resolved sport theme based on current selection
final sportThemeProvider = Provider<SportTheme>((ref) {
  final sport = ref.watch(sportProvider);
  return SportTheme.fromSport(sport);
});

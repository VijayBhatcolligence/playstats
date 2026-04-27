import 'package:flutter/material.dart';

class SportTheme {
  final String sport;
  final Color primary;
  final Color secondary;
  final Color bgTint;
  final Color borderTint;
  final String emoji;
  final String label;

  const SportTheme({
    required this.sport,
    required this.primary,
    required this.secondary,
    required this.bgTint,
    required this.borderTint,
    required this.emoji,
    required this.label,
  });

  LinearGradient get gradient => LinearGradient(
        colors: [primary, secondary],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  BoxDecoration get pillActiveDecoration => BoxDecoration(
        color: bgTint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderTint, width: 1),
      );

  static const SportTheme cricket = SportTheme(
    sport: 'cricket',
    primary: Color(0xFFF59E0B),
    secondary: Color(0xFFD97706),
    bgTint: Color(0x17F59E0B), // rgba(245,158,11,0.09)
    borderTint: Color(0x38F59E0B), // rgba(245,158,11,0.22)
    emoji: '\u{1F3CF}', // 🏏
    label: 'Cricket',
  );

  static const SportTheme volleyball = SportTheme(
    sport: 'volleyball',
    primary: Color(0xFF06B6D4),
    secondary: Color(0xFF0891B2),
    bgTint: Color(0x1706B6D4), // rgba(6,182,212,0.09)
    borderTint: Color(0x3806B6D4), // rgba(6,182,212,0.22)
    emoji: '\u{1F3D0}', // 🏐
    label: 'Volleyball',
  );

  static const SportTheme badminton = SportTheme(
    sport: 'badminton',
    primary: Color(0xFFA855F7),
    secondary: Color(0xFF9333EA),
    bgTint: Color(0x17A855F7), // rgba(168,85,247,0.09)
    borderTint: Color(0x38A855F7), // rgba(168,85,247,0.22)
    emoji: '\u{1F3F8}', // 🏸
    label: 'Badminton',
  );

  static const List<SportTheme> all = [cricket, volleyball, badminton];

  static SportTheme fromSport(String sport) {
    switch (sport) {
      case 'cricket':
        return cricket;
      case 'volleyball':
        return volleyball;
      case 'badminton':
        return badminton;
      default:
        return cricket;
    }
  }
}

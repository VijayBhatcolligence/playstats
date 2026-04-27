import 'package:flutter/material.dart';

class SportIcon extends StatelessWidget {
  final String emoji;
  final double size;
  final double opacity;

  const SportIcon({
    super.key,
    required this.emoji,
    this.size = 24,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: opacity,
      child: Text(
        emoji,
        style: TextStyle(fontSize: size),
      ),
    );
  }
}

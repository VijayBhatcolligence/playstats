import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:playstats/core/offline/queued_score_entry.dart';
import 'package:playstats/core/offline/queued_event_entry.dart';
import 'package:playstats/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // System UI overlay style
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF111827),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  // Initialize Hive (offline queue)
  await Hive.initFlutter();
  Hive.registerAdapter(QueuedScoreEntryAdapter());
  Hive.registerAdapter(QueuedEventEntryAdapter());
  await Hive.openBox<QueuedScoreEntry>('score_queue');
  await Hive.openBox<QueuedEventEntry>('event_queue');

  // Initialize Firebase
  await Firebase.initializeApp();

  runApp(
    const ProviderScope(
      child: PlayStatsApp(),
    ),
  );
}

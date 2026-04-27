import 'package:hive/hive.dart';

/// Hive model for a queued score entry.
/// Saved to local Hive box first, then flushed to Vercel API when online.
class QueuedScoreEntry extends HiveObject {
  String id; // UUID - idempotency key
  String matchId;
  int inningsOrSet;
  String? teamAScore; // TEXT scores (e.g., "156/4" for cricket)
  String? teamBScore;
  String? liveNote;
  String status; // 'live' | 'completed'
  DateTime queuedAt;
  bool isSynced;

  QueuedScoreEntry({
    required this.id,
    required this.matchId,
    required this.inningsOrSet,
    this.teamAScore,
    this.teamBScore,
    this.liveNote,
    required this.status,
    required this.queuedAt,
    this.isSynced = false,
  });
}

/// Manual TypeAdapter for [QueuedScoreEntry] (no build_runner / code-gen).
class QueuedScoreEntryAdapter extends TypeAdapter<QueuedScoreEntry> {
  @override
  final int typeId = 0;

  @override
  QueuedScoreEntry read(BinaryReader reader) {
    return QueuedScoreEntry(
      id: reader.read() as String,
      matchId: reader.read() as String,
      inningsOrSet: reader.read() as int,
      teamAScore: reader.read() as String?,
      teamBScore: reader.read() as String?,
      liveNote: reader.read() as String?,
      status: reader.read() as String,
      queuedAt: DateTime.fromMillisecondsSinceEpoch(reader.read() as int),
      isSynced: reader.read() as bool,
    );
  }

  @override
  void write(BinaryWriter writer, QueuedScoreEntry obj) {
    writer.write(obj.id);
    writer.write(obj.matchId);
    writer.write(obj.inningsOrSet);
    writer.write(obj.teamAScore);
    writer.write(obj.teamBScore);
    writer.write(obj.liveNote);
    writer.write(obj.status);
    writer.write(obj.queuedAt.millisecondsSinceEpoch);
    writer.write(obj.isSynced);
  }
}

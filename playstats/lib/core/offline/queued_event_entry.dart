import 'package:hive/hive.dart';

/// Hive model for a queued scoring event (ball, point, undo, config, etc.).
///
/// Saved to local Hive box first, then flushed to Vercel POST /api/scoring
/// when online. The [payload] is the JSON-encoded body including the action
/// field, ready to be sent directly to the API.
class QueuedEventEntry extends HiveObject {
  String id; // UUID idempotency key
  String matchId;
  String action; // 'ball', 'point', 'undo-ball', 'undo-point', 'config', 'innings', 'players'
  String payload; // JSON-encoded body for the API call
  DateTime queuedAt;
  bool isSynced;

  QueuedEventEntry({
    required this.id,
    required this.matchId,
    required this.action,
    required this.payload,
    required this.queuedAt,
    this.isSynced = false,
  });
}

/// Manual TypeAdapter for [QueuedEventEntry] (no build_runner / code-gen).
/// typeId = 1 (typeId 0 is [QueuedScoreEntry]).
class QueuedEventEntryAdapter extends TypeAdapter<QueuedEventEntry> {
  @override
  final int typeId = 1;

  @override
  QueuedEventEntry read(BinaryReader reader) {
    return QueuedEventEntry(
      id: reader.read() as String,
      matchId: reader.read() as String,
      action: reader.read() as String,
      payload: reader.read() as String,
      queuedAt: DateTime.fromMillisecondsSinceEpoch(reader.read() as int),
      isSynced: reader.read() as bool,
    );
  }

  @override
  void write(BinaryWriter writer, QueuedEventEntry obj) {
    writer.write(obj.id);
    writer.write(obj.matchId);
    writer.write(obj.action);
    writer.write(obj.payload);
    writer.write(obj.queuedAt.millisecondsSinceEpoch);
    writer.write(obj.isSynced);
  }
}

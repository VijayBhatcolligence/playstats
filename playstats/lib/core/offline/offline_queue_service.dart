import 'dart:convert';

import 'package:hive/hive.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/core/offline/queued_score_entry.dart';
import 'package:playstats/core/offline/queued_event_entry.dart';

/// Manages the local Hive queues for offline score entries and scoring events.
///
/// Scores are always written to Hive first, then flushed sequentially
/// to the Vercel API when connectivity is available.
class OfflineQueueService {
  // ── Score queue (typeId=0) ── existing, unchanged ──────────────────
  static const _boxName = 'score_queue';
  static const _maxQueueSize = 50;

  Box<QueuedScoreEntry> get _box => Hive.box<QueuedScoreEntry>(_boxName);

  /// Enqueue a score save. Always writes to Hive first.
  Future<void> enqueue(QueuedScoreEntry entry) async {
    if (_box.length >= _maxQueueSize) {
      throw Exception('Queue full ($_maxQueueSize max). Please sync first.');
    }
    await _box.put(entry.id, entry);
  }

  /// Get all pending (unsynced) entries, ordered by queuedAt ASC.
  List<QueuedScoreEntry> getPending() {
    return _box.values
        .where((e) => !e.isSynced)
        .toList()
      ..sort((a, b) => a.queuedAt.compareTo(b.queuedAt));
  }

  /// Mark an entry as synced.
  Future<void> markSynced(String id) async {
    final entry = _box.get(id);
    if (entry != null) {
      entry.isSynced = true;
      await entry.save();
    }
  }

  /// Flush all pending entries to Vercel API -- SEQUENTIAL.
  /// Returns number of successfully synced entries.
  Future<int> flush(VercelApiService api) async {
    final pending = getPending();
    int synced = 0;

    for (final entry in pending) {
      try {
        await api.post('/api/scores/save', {
          'matchId': entry.matchId,
          'inningsOrSet': entry.inningsOrSet,
          'teamAScore': entry.teamAScore,
          'teamBScore': entry.teamBScore,
          'liveNote': entry.liveNote,
        });
        await markSynced(entry.id);
        synced++;
      } catch (e) {
        // If "match already completed", mark as synced (server state is correct)
        if (e.toString().contains('completed')) {
          await markSynced(entry.id);
          synced++;
          continue;
        }
        // Network error -- stop flushing, retry on next reconnect
        break;
      }
    }

    // Clean up old synced entries (keep last 10)
    await _cleanupSynced();
    return synced;
  }

  /// Remove old synced entries to prevent Hive from growing forever.
  Future<void> _cleanupSynced() async {
    final synced = _box.values.where((e) => e.isSynced).toList()
      ..sort((a, b) => a.queuedAt.compareTo(b.queuedAt));
    if (synced.length > 10) {
      for (int i = 0; i < synced.length - 10; i++) {
        await synced[i].delete();
      }
    }
  }

  /// Number of pending (unsynced) entries.
  int get pendingCount => getPending().length;

  /// Clear all entries (for testing/reset).
  Future<void> clearAll() async => await _box.clear();

  // ── Event queue (typeId=1) ── NEW ──────────────────────────────────
  static const _eventBoxName = 'event_queue';
  static const _maxEventQueueSize = 500;

  Box<QueuedEventEntry> get _eventBox =>
      Hive.box<QueuedEventEntry>(_eventBoxName);

  /// Enqueue a scoring event (ball, point, undo, config, innings, players).
  Future<void> enqueueEvent(QueuedEventEntry entry) async {
    if (_eventBox.length >= _maxEventQueueSize) {
      throw Exception(
          'Event queue full ($_maxEventQueueSize max). Please sync first.');
    }
    await _eventBox.put(entry.id, entry);
  }

  /// Get all pending (unsynced) events, ordered by queuedAt ASC.
  List<QueuedEventEntry> getPendingEvents() {
    return _eventBox.values
        .where((e) => !e.isSynced)
        .toList()
      ..sort((a, b) => a.queuedAt.compareTo(b.queuedAt));
  }

  /// Mark an event entry as synced.
  Future<void> markEventSynced(String id) async {
    final entry = _eventBox.get(id);
    if (entry != null) {
      entry.isSynced = true;
      await entry.save();
    }
  }

  /// Flush all pending events to Vercel POST /api/scoring -- SEQUENTIAL.
  /// Each entry's [payload] already contains the action field as JSON.
  /// Returns number of successfully synced events.
  Future<int> flushEvents(VercelApiService api) async {
    final pending = getPendingEvents();
    int synced = 0;

    for (final entry in pending) {
      try {
        final body = jsonDecode(entry.payload) as Map<String, dynamic>;
        await api.post('/api/scoring', body);
        await markEventSynced(entry.id);
        synced++;
      } catch (e) {
        // If server says "already processed" or "completed", skip this entry
        if (e.toString().contains('already') ||
            e.toString().contains('completed')) {
          await markEventSynced(entry.id);
          synced++;
          continue;
        }
        // Network error -- stop flushing, retry on next reconnect
        break;
      }
    }

    // Clean up old synced events (keep last 20)
    await _cleanupSyncedEvents();
    return synced;
  }

  /// Remove old synced event entries to prevent Hive from growing forever.
  Future<void> _cleanupSyncedEvents() async {
    final synced = _eventBox.values.where((e) => e.isSynced).toList()
      ..sort((a, b) => a.queuedAt.compareTo(b.queuedAt));
    if (synced.length > 20) {
      for (int i = 0; i < synced.length - 20; i++) {
        await synced[i].delete();
      }
    }
  }

  /// Number of pending (unsynced) event entries.
  int get pendingEventCount => getPendingEvents().length;

  /// Clear all event entries (for testing/reset).
  Future<void> clearAllEvents() async => await _eventBox.clear();
}

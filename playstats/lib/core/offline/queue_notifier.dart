import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/core/offline/queued_score_entry.dart';
import 'package:playstats/core/offline/queued_event_entry.dart';
import 'package:playstats/core/offline/offline_queue_service.dart';

const _uuid = Uuid();

/// Immutable state for the offline queue.
class QueueState {
  final int pendingCount; // score queue
  final int pendingEventCount; // event queue
  final bool isFlushing;
  final String? lastError;

  const QueueState({
    this.pendingCount = 0,
    this.pendingEventCount = 0,
    this.isFlushing = false,
    this.lastError,
  });

  /// Total pending items across both queues.
  int get totalPending => pendingCount + pendingEventCount;
}

/// StateNotifier that manages the offline queue and auto-flush logic.
class QueueNotifier extends StateNotifier<QueueState> {
  final OfflineQueueService _queueService;
  final VercelApiService _api;

  QueueNotifier(this._queueService, this._api) : super(const QueueState());

  // ── Score queue (existing) ────────────────────────────────────────

  /// Enqueue a score and try to flush immediately.
  Future<void> saveScore({
    required String matchId,
    required int inningsOrSet,
    String? teamAScore,
    String? teamBScore,
    String? liveNote,
  }) async {
    final entry = QueuedScoreEntry(
      id: _uuid.v4(),
      matchId: matchId,
      inningsOrSet: inningsOrSet,
      teamAScore: teamAScore,
      teamBScore: teamBScore,
      liveNote: liveNote,
      status: 'live',
      queuedAt: DateTime.now(),
    );

    await _queueService.enqueue(entry);
    state = QueueState(
      pendingCount: _queueService.pendingCount,
      pendingEventCount: _queueService.pendingEventCount,
    );

    // Try to flush immediately
    await flush();
  }

  /// Flush all pending score entries to the API sequentially.
  Future<void> flush() async {
    if (state.isFlushing) return;
    if (_queueService.pendingCount == 0) return;

    state = QueueState(
      pendingCount: state.pendingCount,
      pendingEventCount: state.pendingEventCount,
      isFlushing: true,
    );

    try {
      await _queueService.flush(_api);
      state = QueueState(
        pendingCount: _queueService.pendingCount,
        pendingEventCount: _queueService.pendingEventCount,
      );
    } catch (e) {
      state = QueueState(
        pendingCount: _queueService.pendingCount,
        pendingEventCount: _queueService.pendingEventCount,
        lastError: e.toString(),
      );
    }
  }

  // ── Event queue (new) ─────────────────────────────────────────────

  /// Enqueue any scoring event (ball, point, undo-ball, undo-point,
  /// config, innings, players) and try to flush immediately.
  Future<void> saveEvent({
    required String matchId,
    required String action,
    required Map<String, dynamic> payload,
  }) async {
    final entry = QueuedEventEntry(
      id: _uuid.v4(),
      matchId: matchId,
      action: action,
      payload: jsonEncode({...payload, 'action': action}),
      queuedAt: DateTime.now(),
    );

    await _queueService.enqueueEvent(entry);
    state = QueueState(
      pendingCount: _queueService.pendingCount,
      pendingEventCount: _queueService.pendingEventCount,
    );

    // Try to flush immediately
    await flushEvents();
  }

  /// Flush all pending event entries to /api/scoring sequentially.
  Future<void> flushEvents() async {
    if (state.isFlushing) return;
    if (_queueService.pendingEventCount == 0) return;

    state = QueueState(
      pendingCount: state.pendingCount,
      pendingEventCount: state.pendingEventCount,
      isFlushing: true,
    );

    try {
      await _queueService.flushEvents(_api);
      state = QueueState(
        pendingCount: _queueService.pendingCount,
        pendingEventCount: _queueService.pendingEventCount,
      );
    } catch (e) {
      state = QueueState(
        pendingCount: _queueService.pendingCount,
        pendingEventCount: _queueService.pendingEventCount,
        lastError: e.toString(),
      );
    }
  }

  /// Flush both queues (scores first, then events).
  Future<void> flushAll() async {
    await flush();
    await flushEvents();
  }
}

/// Riverpod provider for the [QueueNotifier].
final queueNotifierProvider =
    StateNotifierProvider<QueueNotifier, QueueState>((ref) {
  final queueService = OfflineQueueService();
  final api = VercelApiService();
  return QueueNotifier(queueService, api);
});

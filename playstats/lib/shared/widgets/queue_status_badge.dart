import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:playstats/core/offline/queue_notifier.dart';

/// Small badge widget that shows pending offline queue count.
///
/// - If 0 pending: hidden (returns SizedBox.shrink)
/// - If N pending: amber badge showing "N pending"
/// - If flushing:  spinning indicator with "Syncing..."
class QueueStatusBadge extends ConsumerWidget {
  const QueueStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueState = ref.watch(queueNotifierProvider);

    final total = queueState.totalPending;

    // Nothing pending and not flushing -- hide completely
    if (total == 0 && !queueState.isFlushing) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: queueState.isFlushing
            ? Colors.blue.withValues(alpha: 0.15)
            : Colors.amber.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: queueState.isFlushing
              ? Colors.blue.withValues(alpha: 0.4)
              : Colors.amber.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (queueState.isFlushing) ...[
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.blue,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              'Syncing...',
              style: TextStyle(
                color: Colors.blue,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else ...[
            Icon(
              Icons.cloud_off_rounded,
              size: 14,
              color: Colors.amber.shade700,
            ),
            const SizedBox(width: 5),
            Text(
              '$total pending',
              style: TextStyle(
                color: Colors.amber.shade700,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../models/visit.dart';
import 'visit_photo_image.dart';

/// Displays a single shop visit along with its outcome, note, optional photo, and sync state.
class VisitCard extends StatelessWidget {
  const VisitCard({
    super.key,
    required this.visit,
    required this.onRetry,
    this.onPhotoTap,
  });

  final Visit visit;
  final VoidCallback onRetry;
  final VoidCallback? onPhotoTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.shopName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _OutcomeBadge(outcome: visit.outcome),
                          Text(
                            _formatTime(visit.createdAt.toLocal()),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (visit.photoPath != null) ...[
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: onPhotoTap,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: VisitPhotoImage(photoPath: visit.photoPath!),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (visit.note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                visit.note,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF374151),
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, color: Color(0xFFF3F4F6)),
            const SizedBox(height: 10),
            _SyncStatusFooter(visit: visit, onRetry: onRetry),
          ],
        ),
      ),
    );
  }

  static String _formatTime(DateTime time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }
}

class _OutcomeBadge extends StatelessWidget {
  const _OutcomeBadge({required this.outcome});

  final VisitOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: outcome.backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(outcome.icon, size: 14, color: outcome.foregroundColor),
          const SizedBox(width: 5),
          Text(
            outcome.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: outcome.foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusFooter extends StatelessWidget {
  const _SyncStatusFooter({
    required this.visit,
    required this.onRetry,
  });

  final Visit visit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    switch (visit.syncStatus) {
      case SyncStatus.synced:
        return Row(
          children: [
            const Icon(Icons.cloud_done_outlined, size: 16, color: Color(0xFF15803D)),
            const SizedBox(width: 6),
            Text(
              'Synced',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF15803D),
              ),
            ),
            if (visit.syncedAt != null) ...[
              const SizedBox(width: 6),
              Text(
                'at ${VisitCard._formatTime(visit.syncedAt!.toLocal())}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
              ),
            ],
          ],
        );

      case SyncStatus.syncing:
        return const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0F766E)),
            ),
            SizedBox(width: 8),
            Text(
              'Syncing to server...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F766E),
              ),
            ),
          ],
        );

      case SyncStatus.pending:
        return Row(
          children: [
            const Icon(Icons.schedule, size: 16, color: Color(0xFFB45309)),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Pending sync',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              icon: const Icon(Icons.sync, size: 15),
              label: const Text('Sync now'),
            ),
          ],
        );

      case SyncStatus.failed:
        final retryHint = visit.nextRetryAt != null
            ? 'Auto-retrying soon (attempt ${visit.syncAttempts})'
            : 'Sync failed (${visit.syncAttempts} attempts)';
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 16, color: Color(0xFFB91C1C)),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    retryHint,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                  if (visit.lastError != null && visit.lastError!.isNotEmpty)
                    Text(
                      visit.lastError!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: const Color(0xFFFEE2E2),
                foregroundColor: const Color(0xFFB91C1C),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              icon: const Icon(Icons.refresh, size: 15),
              label: const Text('Retry'),
            ),
          ],
        );
    }
  }
}

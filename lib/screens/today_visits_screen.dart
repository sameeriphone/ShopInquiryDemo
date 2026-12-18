import 'package:flutter/material.dart';

import '../models/visit.dart';
import '../services/visit_sync_client.dart';
import '../services/visit_sync_service.dart';
import '../widgets/visit_card.dart';
import '../widgets/visit_photo_image.dart';
import 'log_visit_screen.dart';

/// Home screen displaying all shop visits recorded today and their sync status.
class TodayVisitsScreen extends StatefulWidget {
  const TodayVisitsScreen({
    super.key,
    required this.controller,
  });

  final VisitController controller;

  @override
  State<TodayVisitsScreen> createState() => _TodayVisitsScreenState();
}

class _TodayVisitsScreenState extends State<TodayVisitsScreen> {
  Future<void> _openLogVisitForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LogVisitScreen(controller: widget.controller),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visit saved locally. Syncing in background...'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _cycleStubNetworkMode(StubVisitSyncClient stub) {
    final nextMode = stub.cycleMode();
    setState(() {});

    if (nextMode == StubNetworkMode.online) {
      widget.controller.syncUnsyncedVisits(resetRetryBudget: true);
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Stub endpoint: ${nextMode.label} — ${nextMode.description}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showFullPhoto(Visit visit) {
    if (visit.photoPath == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(visit.shopName),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: VisitPhotoImage(
                photoPath: visit.photoPath!,
                fit: BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final syncClient = widget.controller.syncClient;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final visits = widget.controller.todaysVisits;
        final pendingOrFailed = widget.controller.pendingOrFailedCount;
        final synced = widget.controller.syncedCount;

        return Scaffold(
          backgroundColor: const Color(0xFFF6F8FA),
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            centerTitle: false,
            titleSpacing: 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Today's Visits",
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
                ),
                Text(
                  _formatTodayHeader(DateTime.now()),
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
                ),
              ],
            ),
            actions: [
              if (syncClient is StubVisitSyncClient)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _NetworkModePill(
                    mode: syncClient.mode,
                    onTap: () => _cycleStubNetworkMode(syncClient),
                  ),
                ),
              if (pendingOrFailed > 0)
                IconButton(
                  key: const Key('sync_all_button'),
                  tooltip: 'Retry unsynced visits',
                  onPressed: () =>
                      widget.controller.syncUnsyncedVisits(resetRetryBudget: true),
                  icon: const Icon(Icons.sync),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('log_visit_fab'),
            onPressed: _openLogVisitForm,
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Log Visit'),
          ),
          body: !widget.controller.isInitialized
              ? const Center(child: CircularProgressIndicator())
              : visits.isEmpty
                  ? _EmptyVisitsView(onLogPressed: _openLogVisitForm)
                  : Column(
                      children: [
                        _SummaryBanner(
                          total: visits.length,
                          synced: synced,
                          pendingOrFailed: pendingOrFailed,
                          onRetryAll: pendingOrFailed > 0
                              ? () => widget.controller
                                  .syncUnsyncedVisits(resetRetryBudget: true)
                              : null,
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                            itemCount: visits.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final visit = visits[index];
                              return VisitCard(
                                key: ValueKey(visit.id),
                                visit: visit,
                                onRetry: () => widget.controller.retryVisit(visit.id),
                                onPhotoTap: visit.photoPath != null
                                    ? () => _showFullPhoto(visit)
                                    : null,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
        );
      },
    );
  }

  static String _formatTodayHeader(DateTime date) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
  }
}

class _NetworkModePill extends StatelessWidget {
  const _NetworkModePill({
    required this.mode,
    required this.onTap,
  });

  final StubNetworkMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon) = switch (mode) {
      StubNetworkMode.online => (
          const Color(0xFFDCFCE7),
          const Color(0xFF15803D),
          Icons.cloud_done_outlined,
        ),
      StubNetworkMode.flaky => (
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
          Icons.sync_problem_outlined,
        ),
      StubNetworkMode.offline => (
          const Color(0xFFFEE2E2),
          const Color(0xFFB91C1C),
          Icons.cloud_off_outlined,
        ),
    };

    return Tooltip(
      message: 'Tap to switch stub network mode (${mode.description})',
      child: InkWell(
        key: const Key('network_mode_pill'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                mode.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({
    required this.total,
    required this.synced,
    required this.pendingOrFailed,
    this.onRetryAll,
  });

  final int total;
  final int synced;
  final int pendingOrFailed;
  final VoidCallback? onRetryAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          _MetricChip(
            label: 'Total',
            value: '$total',
            color: const Color(0xFF1F2937),
          ),
          const SizedBox(width: 12),
          _MetricChip(
            label: 'Synced',
            value: '$synced',
            color: const Color(0xFF15803D),
          ),
          const SizedBox(width: 12),
          _MetricChip(
            label: 'Unsynced',
            value: '$pendingOrFailed',
            color: pendingOrFailed > 0
                ? const Color(0xFFB91C1C)
                : const Color(0xFF6B7280),
          ),
          const Spacer(),
          if (onRetryAll != null)
            TextButton.icon(
              onPressed: onRetryAll,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry all'),
            ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280)),
        ),
      ],
    );
  }
}

class _EmptyVisitsView extends StatelessWidget {
  const _EmptyVisitsView({required this.onLogPressed});

  final VoidCallback onLogPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFCCFBF1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.storefront_outlined,
                size: 36,
                color: Color(0xFF0F766E),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No visits logged today',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Record each shop visit with its outcome, notes, and an optional storefront photo. Visits save locally and sync automatically.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: Color(0xFF6B7280), height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onLogPressed,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add),
              label: const Text('Log First Visit'),
            ),
          ],
        ),
      ),
    );
  }
}


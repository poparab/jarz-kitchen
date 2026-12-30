// A calm card that shows only when changes on this device may not have reached the server.
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock.dart';
import '../l10n/l10n.dart';
import '../db/database.dart';
import '../providers.dart';
import '../theme/app_theme.dart';
import 'backend.dart';
import 'row_mapping.dart' show tableByName;
import 'sync_providers.dart';
import 'sync_service.dart';

const syncStaleAfter = Duration(hours: 24);

/// Whether local changes are still waiting to be pushed.
final syncPendingProvider = StreamProvider.autoDispose<bool>((ref) async* {
  final db = ref.watch(dbProvider);
  ref.watch(syncControllerProvider.select((s) => (s.running, s.lastAt)));
  final changes = db.tableUpdates(TableUpdateQuery.onAllTables([for (final t in AppDatabase.syncedTables) tableByName(db, t)]));
  yield await hasLocalPending(db);
  await for (final _ in changes) {
    yield await hasLocalPending(db);
  }
});

/// Signed out has its own card, so it says nothing then.
bool showSyncWarning({
  required BackendStatus status,
  required SyncState sync,
  required bool pending,
  required DateTime now,
}) {
  if (status == BackendStatus.notConfigured || status == BackendStatus.signedOut) return false;
  if (status == BackendStatus.error || sync.error != null) return true;
  if (sync.running || !pending) return false;
  return sync.lastAt == null || now.difference(sync.lastAt!) > syncStaleAfter;
}

/// Whether Today should show the card (Today leaves it out of the list otherwise, so no empty gap stays).
final syncWarningVisibleProvider = Provider.autoDispose<bool>((ref) {
  final status = ref.watch(backendStatusProvider);
  if (status == BackendStatus.notConfigured || status == BackendStatus.signedOut) return false;
  final sync = ref.watch(syncControllerProvider);
  final now = ref.watch(clockProvider);
  bool warn(bool pending) => showSyncWarning(status: status, sync: sync, pending: pending, now: now);
  // Looking for unsent rows reads every synced table after each change: only do it when the answer can matter.
  return warn(false) || (warn(true) && (ref.watch(syncPendingProvider).value ?? false));
});

class SyncWarningCard extends ConsumerStatefulWidget {
  const SyncWarningCard({super.key});

  @override
  ConsumerState<SyncWarningCard> createState() => _SyncWarningCardState();
}

class _SyncWarningCardState extends ConsumerState<SyncWarningCard> {
  bool _busy = false;

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      await ref.read(backendControllerProvider.notifier).refresh();
      await ref.read(syncControllerProvider.notifier).syncNow();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(syncWarningVisibleProvider) && !_busy) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.cloud_off_outlined, color: cs.onSurfaceVariant),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(context.tr('Not saved to the server yet. Your changes are safe on this phone.',
                  'لسه ما اتحفظش على السيرفر. تغييراتك محفوظة على الموبايل ده.')),
            ),
          ]),
          const SizedBox(height: AppSpace.s),
          FilledButton.tonalIcon(
            key: const Key('sync-warning-now'),
            onPressed: _busy ? null : _syncNow,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            label: Text(context.tr('Sync now', 'زامن دلوقتي')),
          ),
        ]),
      ),
    );
  }
}

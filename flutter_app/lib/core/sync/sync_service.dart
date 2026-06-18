// lib/core/sync/sync_service.dart
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../storage/database.dart';

// ── Sync Status ────────────────────────────────────────────────
enum SyncStatus { idle, syncing, success, failed, offline }

class SyncState {
  final SyncStatus status;
  final DateTime? lastSyncAt;
  final int pendingChanges;
  final String? error;

  const SyncState({
    this.status = SyncStatus.idle,
    this.lastSyncAt,
    this.pendingChanges = 0,
    this.error,
  });

  bool get isHealthy => status == SyncStatus.success || status == SyncStatus.idle;
  bool get isSyncing => status == SyncStatus.syncing;

  SyncState copyWith({
    SyncStatus? status,
    DateTime? lastSyncAt,
    int? pendingChanges,
    String? error,
  }) =>
      SyncState(
        status: status ?? this.status,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        pendingChanges: pendingChanges ?? this.pendingChanges,
        error: error,
      );
}

// ── Sync Change Model ─────────────────────────────────────────
class SyncChange {
  final String entityType;
  final String entityId;
  final String operation; // create | update | delete
  final Map<String, dynamic> payload;
  final DateTime changedAt;

  const SyncChange({
    required this.entityType,
    required this.entityId,
    required this.operation,
    required this.payload,
    required this.changedAt,
  });

  Map<String, dynamic> toJson() => {
        'entityType': entityType,
        'entityId': entityId,
        'operation': operation,
        'payload': payload,
        'changedAt': changedAt.toIso8601String(),
      };
}

// ── Sync Service ───────────────────────────────────────────────
class SyncNotifier extends StateNotifier<SyncState> {
  final ApiClient _api;
  final AppDatabase _db;
  Timer? _periodicSyncTimer;
  DateTime? _lastSyncAt;

  SyncNotifier(this._api, this._db) : super(const SyncState()) {
    _startPeriodicSync();
  }

  void _startPeriodicSync() {
    // Sync every 5 minutes when app is active
    _periodicSyncTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => sync(),
    );
  }

  // ── Full sync cycle ────────────────────────────────────────
  Future<void> sync() async {
    if (state.isSyncing) return;

    state = state.copyWith(status: SyncStatus.syncing, error: null);

    try {
      // 1. Push local changes
      final pushed = await _push();

      // 2. Pull server changes
      await _pull();

      _lastSyncAt = DateTime.now();
      state = state.copyWith(
        status: SyncStatus.success,
        lastSyncAt: _lastSyncAt,
        pendingChanges: 0,
      );
    } catch (e) {
      final isOffline = e.toString().contains('SocketException') ||
          e.toString().contains('network');
      state = state.copyWith(
        status: isOffline ? SyncStatus.offline : SyncStatus.failed,
        error: isOffline ? 'No internet connection' : 'Sync failed: $e',
      );
    }
  }

  // ── Push local unsynced workouts ───────────────────────────
  Future<int> _push() async {
    final unsynced = await _db.getUnsyncedWorkouts('current_user_id');
    if (unsynced.isEmpty) return 0;

    final changes = unsynced.map((w) => SyncChange(
          entityType: 'workout',
          entityId: w.id,
          operation: w.isCompleted ? 'update' : 'create',
          payload: {
            'id': w.id,
            'name': w.name,
            'notes': w.notes,
            'startedAt': w.startedAt.toIso8601String(),
            'finishedAt': w.finishedAt?.toIso8601String(),
            'totalVolumeKg': w.totalVolumeKg,
            'isCompleted': w.isCompleted,
          },
          changedAt: w.updatedAt,
        )).toList();

    final deviceId = await TokenStorage.getOrCreateDeviceId();

    final response = await _api.dio.post('/sync/push', data: {
      'changes': changes.map((c) => c.toJson()).toList(),
      'lastSyncAt': _lastSyncAt?.toIso8601String(),
    }, options: Options(headers: {'X-Device-ID': deviceId}));

    final accepted = response.data['accepted'] as int;
    final conflicts = response.data['conflicts'] as List;

    if (conflicts.isNotEmpty) {
      _handleConflicts(conflicts);
    }

    return accepted;
  }

  // ── Pull server changes ────────────────────────────────────
  Future<void> _pull() async {
    final sinceParam = _lastSyncAt?.toIso8601String() ??
        DateTime.now().subtract(const Duration(days: 30)).toIso8601String();

    final response = await _api.dio.get(
      '/sync/pull',
      queryParameters: {'since': sinceParam},
    );

    final changes = response.data['changes'] as List;
    for (final change in changes) {
      await _applyRemoteChange(change as Map<String, dynamic>);
    }
  }

  // ── Apply remote change to local DB ───────────────────────
  Future<void> _applyRemoteChange(Map<String, dynamic> change) async {
    // For now: mark local as synced if server confirmed it
    // Full implementation would upsert based on entity type
    final entityId = change['entityId'] as String;
    final entityType = change['entityType'] as String;

    if (entityType == 'workout') {
      // Update local record to mark as synced
      // await _db.markWorkoutSynced(entityId);
    }
  }

  // ── Handle conflicts (server wins for now) ─────────────────
  void _handleConflicts(List conflicts) {
    for (final conflict in conflicts) {
      // Log conflict — in production, show user a resolution UI
      debugPrint('Sync conflict: ${conflict['entityId']} — ${conflict['reason']}');
    }
  }

  // ── Queue a change for next sync ───────────────────────────
  Future<void> queueChange(SyncChange change) async {
    // Mark entity as unsynced in local DB
    // Next sync will pick it up
    state = state.copyWith(
      pendingChanges: state.pendingChanges + 1,
    );
  }

  @override
  void dispose() {
    _periodicSyncTimer?.cancel();
    super.dispose();
  }
}

// ── Providers ──────────────────────────────────────────────────
final syncProvider = StateNotifierProvider<SyncNotifier, SyncState>((ref) {
  return SyncNotifier(
    ref.watch(apiClientProvider),
    AppDatabase.instance,
  );
});

// Sync status badge — shown in UI
final syncStatusProvider = Provider<SyncStatus>((ref) {
  return ref.watch(syncProvider).status;
});

// needed imports
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

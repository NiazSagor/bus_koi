import 'dart:async';

import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_local_db.dart';
import 'package:bus_koi/prac/repo/beneficiary_repository.dart';
import 'package:flutter/foundation.dart';

class BeneficiarySyncService extends ChangeNotifier {
  BeneficiarySyncService({
    required BeneficiaryRepository repository,
    required BeneficiaryLocalDb localDb,
  }) : _repository = repository,
       _localDb = localDb;

  final BeneficiaryRepository _repository;
  final BeneficiaryLocalDb _localDb;

  Timer? _timer;
  bool _isSyncing = false;
  bool _isDisposed = false;
  int _pendingCount = 0;
  DateTime? _lastSyncedAt;
  String? _lastError;

  VoidCallback? onDataChanged;

  bool get isSyncing => _isSyncing;
  int get pendingCount => _pendingCount;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastError => _lastError;

  void startPeriodicSync({Duration interval = const Duration(seconds: 20)}) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) {
      syncNow();
    });
  }

  void stopPeriodicSync() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refreshPendingCount() async {
    _pendingCount = await _localDb.getPendingCount();
    _safeNotify();
  }

  /// Device Twin LWW Sync:
  /// 1. Pull latest server snapshot -> update `remote_beneficiaries`.
  /// 2. Compare `local_beneficiaries` vs `remote_beneficiaries` using LWW (`updatedAt`).
  /// 3. Push local winners (`pendingCreate`, `pendingUpdate`, `pendingDelete`).
  /// 4. If anything was pushed, immediately re-fetch all latest entries from server.
  Future<void> syncNow() async {
    if (_isSyncing) return;

    _isSyncing = true;
    _lastError = null;
    _safeNotify();

    try {
      // 1. Pull latest server state into local `remote_beneficiaries` twin.
      final serverSnapshot = await _repository.fetchAllRemoteBeneficiaries();
      await _localDb.replaceRemoteAll(serverSnapshot);

      // 2. Compare `local_beneficiaries` vs `remote_beneficiaries`.
      final localRecords = await _localDb.getAllLocalRecords();
      final remoteItems = await _localDb.getAllRemote();

      final localMap = {
        for (final record in localRecords) record.beneficiary.id: record,
      };
      final remoteMap = {for (final item in remoteItems) item.id: item};

      final toCreate = <Beneficiary>[];
      final toUpdate = <Beneficiary>[];
      final toDelete = <int>[];

      for (final local in localRecords) {
        final id = local.beneficiary.id;
        final remote = remoteMap[id];

        switch (local.syncStatus) {
          case SyncStatus.pendingCreate:
            // New offline record: local always wins and gets created on server.
            toCreate.add(local.beneficiary);

          case SyncStatus.pendingDelete:
            if (remote == null) {
              // Already absent on server -> remove local tombstone.
              await _localDb.deleteById(id);
            } else if (!_isRemoteNewer(local.beneficiary, remote)) {
              // LWW: local delete is newer or equal -> delete on server.
              toDelete.add(id);
            } else {
              // LWW: server was updated after local delete -> remote wins.
              await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
            }

          case SyncStatus.pendingUpdate:
            if (remote == null) {
              // Deleted on server while offline; remove local copy.
              await _localDb.deleteById(id);
            } else if (!_isRemoteNewer(local.beneficiary, remote)) {
              // LWW: local edit is newer or equal -> push update to server.
              toUpdate.add(
                local.beneficiary.copyWith(version: remote.version + 1),
              );
            } else {
              // LWW: server edit is newer -> remote wins.
              await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
            }

          case SyncStatus.synced:
            if (remote == null) {
              // Removed on server -> remove from local.
              await _localDb.deleteById(id);
            } else if (!local.beneficiary.hasSameContent(remote)) {
              // Clean local copy differs from remote -> remote wins.
              await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
            }
        }
      }

      // Insert records that exist on remote but not yet in local.
      for (final remote in remoteItems) {
        if (!localMap.containsKey(remote.id)) {
          await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
        }
      }

      // 3. Push scheduled local winners to server.
      var pushedAny = false;

      for (final draft in toCreate) {
        final created = await _repository.pushCreateRemote(draft);
        await _localDb.replaceLocalId(draft.id, created);
        pushedAny = true;
      }

      for (final draft in toUpdate) {
        final updated = await _repository.pushUpdateRemote(draft);
        await _localDb.upsert(updated, syncStatus: SyncStatus.synced);
        pushedAny = true;
      }

      for (final id in toDelete) {
        await _repository.pushDeleteRemote(id);
        await _localDb.deleteById(id);
        await _localDb.deleteRemoteById(id);
        pushedAny = true;
      }

      // 4. After pushing, immediately fetch all latest entries from server.
      if (pushedAny) {
        final latestSnapshot = await _repository.fetchAllRemoteBeneficiaries();
        await _localDb.replaceRemoteAll(latestSnapshot);
        await _reconcileSyncedLocalWithRemote(latestSnapshot);
      }

      _lastSyncedAt = DateTime.now();
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _pendingCount = await _localDb.getPendingCount();
      _isSyncing = false;
      _safeNotify();
      onDataChanged?.call();
    }
  }

  bool _isRemoteNewer(Beneficiary local, Beneficiary remote) {
    return remote.updatedAt.isAfter(local.updatedAt);
  }

  Future<void> _reconcileSyncedLocalWithRemote(
    List<Beneficiary> remoteItems,
  ) async {
    final localRecords = await _localDb.getAllLocalRecords();
    final localMap = {
      for (final record in localRecords) record.beneficiary.id: record,
    };
    final remoteMap = {for (final item in remoteItems) item.id: item};

    for (final local in localRecords) {
      if (local.syncStatus != SyncStatus.synced) continue;
      final remote = remoteMap[local.beneficiary.id];
      if (remote == null) {
        await _localDb.deleteById(local.beneficiary.id);
      } else if (!local.beneficiary.hasSameContent(remote)) {
        await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
      }
    }

    for (final remote in remoteItems) {
      if (!localMap.containsKey(remote.id)) {
        await _localDb.upsert(remote, syncStatus: SyncStatus.synced);
      }
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    stopPeriodicSync();
    super.dispose();
  }
}

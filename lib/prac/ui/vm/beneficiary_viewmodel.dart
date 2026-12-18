import 'dart:async';

import 'package:bus_koi/core/services/connectivity_service.dart';
import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_repository.dart';
import 'package:bus_koi/prac/repo/beneficiary_sync_service.dart';
import 'package:flutter/material.dart';

class BeneficiaryViewmodel extends ChangeNotifier {
  final BeneficiaryRepository _repository;
  final BeneficiarySyncService _syncService;
  final bool _ownsSyncService;

  BeneficiaryViewmodel(
    this._repository, {
    BeneficiarySyncService? syncService,
    ConnectivityService? connectivityService,
    bool enablePeriodicSync = true,
  }) : _ownsSyncService = syncService == null,
       _syncService =
           syncService ??
           BeneficiarySyncService(
             repository: _repository,
             localDb: _repository.localDb,
             connectivityService: connectivityService,
           ) {
    _syncService.onDataChanged = _reloadFromLocalCache;
    _syncService.addListener(_safeNotify);
    _syncService.refreshPendingCount();
    if (enablePeriodicSync) {
      _syncService.startPeriodicSync();
    }
  }

  static const int _pageSize = 5;

  List<Beneficiary> _beneficiaries = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isRefreshing = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String _searchQuery = '';
  String? _error;
  bool _isDisposed = false;

  List<Beneficiary> get beneficiaries => _filteredBeneficiaries;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isRefreshing => _isRefreshing;
  bool get hasMore => _hasMore;
  String? get error => _error;
  String get searchQuery => _searchQuery;
  bool get hasAnyBeneficiaries => _beneficiaries.isNotEmpty;
  bool get isSyncing => _syncService.isSyncing;
  int get pendingSyncCount => _syncService.pendingCount;
  bool isPending(int id) => _syncService.pendingIds.contains(id);
  DateTime? get lastSyncedAt => _syncService.lastSyncedAt;
  String? get syncError => _syncService.lastError;

  Future<void> syncNow() => _syncService.syncNow();

  Future<void> _reloadFromLocalCache() async {
    if (_isDisposed) return;
    try {
      final cached = await _repository.getCachedBeneficiaries();
      _beneficiaries = cached;
      _safeNotify();
    } catch (_) {
      // Ignore local reload failures during background sync.
    }
  }

  List<Beneficiary> get _filteredBeneficiaries {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _beneficiaries;
    final queryDigits = query.replaceAll(RegExp(r'\D'), '');
    final result = _beneficiaries.where((person) {
      final nameMatch = person.name.toLowerCase().contains(query);
      final phoneMatch = person.phone.toLowerCase().contains(query);
      final digits = person.phone.replaceAll(RegExp(r'\D'), '');
      final matched = queryDigits.isNotEmpty && digits.contains(queryDigits);
      return nameMatch || phoneMatch || matched;
    });
    return result.toList();
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    _safeNotify();
  }

  Future<String?> loadInitialBeneficiaries({
    bool showFullScreenLoader = false,
  }) async {
    if (_isRefreshing) return null;

    if (showFullScreenLoader) {
      _isLoading = true;
    } else {
      _isRefreshing = true;
    }
    _error = null;

    if (showFullScreenLoader && _beneficiaries.isEmpty) {
      try {
        final cached = await _repository.getCachedBeneficiaries();
        if (cached.isNotEmpty) {
          _beneficiaries = cached;
          _isLoading = false;
          _isRefreshing = true;
          _safeNotify();
        }
      } catch (_) {
        // Ignore cache read failures and fall back to network.
      }
    }

    try {
      final list = await _repository.fetchBeneficiaries(
        limit: _pageSize,
        page: 1,
      );
      _beneficiaries = list;
      _currentPage = 1;
      _hasMore = list.length == _pageSize;
      _isLoading = false;
      _isRefreshing = false;
      _safeNotify();
      return null;
    } catch (e) {
      _isLoading = false;
      _isRefreshing = false;
      if (_beneficiaries.isEmpty) {
        _error = e.toString();
      }
      _safeNotify();
      return e.toString();
    }
  }

  Future<String?> loadMore() async {
    if (_isLoading || _isRefreshing || _isLoadingMore || !_hasMore) return null;
    if (_searchQuery.trim().isNotEmpty) return null;

    _isLoadingMore = true;
    _safeNotify();

    final nextPage = _currentPage + 1;

    try {
      final moreItems = await _repository.fetchBeneficiaries(
        page: nextPage,
        limit: _pageSize,
      );
      _currentPage = nextPage;
      _beneficiaries.addAll(moreItems);
      _hasMore = moreItems.length == _pageSize;
      _isLoadingMore = false;
      _safeNotify();
      return null;
    } catch (e) {
      _isLoadingMore = false;
      _safeNotify();
      return 'Failed to load more: $e';
    }
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void updateLocally(Beneficiary updated) {
    int index = _beneficiaries.indexWhere((b) => b.id == updated.id);
    if (index != -1) {
      _beneficiaries[index] = updated;
      _safeNotify();
    }
  }

  void insertLocally(Beneficiary beneficiary) {
    _beneficiaries.insert(0, beneficiary);
    _safeNotify();
  }

  void deleteLocally(int id) {
    _beneficiaries.removeWhere((b) => b.id == id);
    _safeNotify();
  }

  Beneficiary? findById(int id) {
    for (final beneficiary in _beneficiaries) {
      if (beneficiary.id == id) return beneficiary;
    }
    return null;
  }

  Future<Beneficiary> fetchBeneficiary(int id) async {
    final beneficiary = await _repository.fetchBeneficiary(id);
    updateLocally(beneficiary);
    return beneficiary;
  }

  Future<Beneficiary> createBeneficiary(Beneficiary draft) async {
    final created = await _repository.createBeneficiary(draft);
    insertLocally(created);
    await _syncService.refreshPendingCount();
    // Push promptly rather than waiting for the next periodic tick. Routing
    // the push through the sync service (instead of pushing here too) keeps
    // every remote write behind its single `_isSyncing` gate, so this can't
    // race the periodic timer into double-creating the record on the server.
    unawaited(_syncService.syncNow());
    return created;
  }

  Future<Beneficiary> updateBeneficiary(Beneficiary draft) async {
    final updated = await _repository.updateBeneficiary(draft);
    updateLocally(updated);
    await _syncService.refreshPendingCount();
    unawaited(_syncService.syncNow());
    return updated;
  }

  Future<void> deleteBeneficiary(int id) async {
    await _repository.deleteBeneficiary(id);
    deleteLocally(id);
    await _syncService.refreshPendingCount();
    unawaited(_syncService.syncNow());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _syncService.removeListener(_safeNotify);
    _syncService.onDataChanged = null;
    if (_ownsSyncService) {
      _syncService.dispose();
    }
    super.dispose();
  }
}

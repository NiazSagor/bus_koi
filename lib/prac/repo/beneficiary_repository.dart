import 'dart:convert';

import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_local_db.dart';
import 'package:http/http.dart' as http;

class BeneficiaryRepository {
  BeneficiaryRepository({BeneficiaryLocalDb? localDb})
    : _localDb = localDb ?? BeneficiaryLocalDb();

  final BeneficiaryLocalDb _localDb;

  BeneficiaryLocalDb get localDb => _localDb;

  static const _baseUrl = 'http://localhost:3000/users';

  Future<List<Beneficiary>> getCachedBeneficiaries() => _localDb.getAll();

  /// Fetches the full server list for the Device Twin `remote_beneficiaries` table.
  Future<List<Beneficiary>> fetchAllRemoteBeneficiaries() async {
    final url = Uri.parse(_baseUrl);
    final response = await http
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Beneficiary.fromJson(json)).toList();
    }
    throw Exception('Failed to fetch remote beneficiaries');
  }

  Future<List<Beneficiary>> fetchBeneficiaries({
    int limit = 5,
    int page = 1,
  }) async {
    final url = Uri.parse('$_baseUrl?_page=$page&_limit=$limit');
    final response = await http
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      final items = data.map((json) => Beneficiary.fromJson(json)).toList();
      await _localDb.upsertAll(items, replaceAll: page == 1);
      return items;
    } else {
      throw Exception('Failed to load beneficiaries');
    }
  }

  Future<Beneficiary> fetchBeneficiary(int id) async {
    final url = Uri.parse('$_baseUrl/$id');
    final response = await http
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 200) {
      final beneficiary = Beneficiary.fromJson(jsonDecode(response.body));
      await _localDb.upsertRemote(beneficiary);
      final local = await _localDb.getLocalRecordById(id);
      if (local == null || !local.isPending) {
        await _localDb.upsert(beneficiary, syncStatus: SyncStatus.synced);
      }
      return beneficiary;
    } else {
      throw Exception('Failed to load beneficiary');
    }
  }

  Future<Beneficiary> pushCreateRemote(Beneficiary beneficiary) async {
    final url = Uri.parse(_baseUrl);
    final payload = beneficiary
        .copyWith(version: 1, updatedAt: DateTime.now().toUtc())
        .toJson();
    payload.remove('id');

    final response = await http
        .post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 201) {
      return Beneficiary.fromJson(jsonDecode(response.body));
    }
    throw Exception('Failed to create beneficiary');
  }

  Future<Beneficiary> pushUpdateRemote(Beneficiary beneficiary) async {
    final url = Uri.parse('$_baseUrl/${beneficiary.id}');
    final payload = beneficiary
        .copyWith(updatedAt: DateTime.now().toUtc())
        .toJson();

    final response = await http
        .put(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      return Beneficiary.fromJson(jsonDecode(response.body));
    }
    throw Exception('Failed to update beneficiary');
  }

  Future<void> pushDeleteRemote(int id) async {
    final url = Uri.parse('$_baseUrl/$id');
    final response = await http
        .delete(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200 &&
        response.statusCode != 204 &&
        response.statusCode != 404) {
      throw Exception(
        'Failed to delete beneficiary (Status: ${response.statusCode})',
      );
    }
  }

  /// Offline-first create: saves immediately to `local_beneficiaries` as
  /// `pendingCreate` with a temporary negative ID, then attempts remote sync.
  Future<Beneficiary> createBeneficiary(Beneficiary beneficiary) async {
    final tempId = await _localDb.nextTempId();
    final localDraft = beneficiary.copyWith(
      id: tempId,
      version: 1,
      updatedAt: DateTime.now().toUtc(),
    );
    await _localDb.upsert(localDraft, syncStatus: SyncStatus.pendingCreate);

    try {
      final created = await pushCreateRemote(localDraft);
      await _localDb.replaceLocalId(tempId, created);
      return created;
    } catch (_) {
      // Offline or server error: keep `pendingCreate` in local DB for sync.
      return localDraft;
    }
  }

  /// Offline-first update: saves immediately to `local_beneficiaries` as
  /// `pendingUpdate` (or keeps `pendingCreate` if not yet on server).
  Future<Beneficiary> updateBeneficiary(Beneficiary beneficiary) async {
    final existing = await _localDb.getLocalRecordById(beneficiary.id);
    final isPendingCreate =
        existing?.syncStatus == SyncStatus.pendingCreate || beneficiary.id < 0;

    final localDraft = beneficiary.copyWith(updatedAt: DateTime.now().toUtc());

    await _localDb.upsert(
      localDraft,
      syncStatus: isPendingCreate
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingUpdate,
    );

    if (isPendingCreate) {
      return localDraft;
    }

    try {
      final updated = await pushUpdateRemote(
        localDraft.copyWith(version: localDraft.version + 1),
      );
      await _localDb.upsert(updated, syncStatus: SyncStatus.synced);
      await _localDb.upsertRemote(updated);
      return updated;
    } catch (_) {
      // Offline or server error: keep `pendingUpdate` in local DB for sync.
      return localDraft;
    }
  }

  /// Offline-first delete: removes immediately if `pendingCreate`, otherwise
  /// marks as `pendingDelete` tombstone and attempts remote delete.
  Future<void> deleteBeneficiary(int id) async {
    final existing = await _localDb.getLocalRecordById(id);
    if (existing?.syncStatus == SyncStatus.pendingCreate || id < 0) {
      await _localDb.deleteById(id);
      return;
    }

    if (existing != null) {
      await _localDb.upsert(
        existing.beneficiary.copyWith(updatedAt: DateTime.now().toUtc()),
        syncStatus: SyncStatus.pendingDelete,
      );
    }

    try {
      await pushDeleteRemote(id);
      await _localDb.deleteById(id);
      await _localDb.deleteRemoteById(id);
    } catch (_) {
      // Offline or server error: tombstone stays `pendingDelete` for sync.
    }
  }
}

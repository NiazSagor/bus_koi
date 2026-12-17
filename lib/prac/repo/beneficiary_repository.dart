import 'dart:convert';

import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:bus_koi/prac/repo/beneficiary_local_db.dart';
import 'package:http/http.dart' as http;

class BeneficiaryRepository {
  BeneficiaryRepository({BeneficiaryLocalDb? localDb})
    : _localDb = localDb ?? BeneficiaryLocalDb();

  final BeneficiaryLocalDb _localDb;

  static const _baseUrl = 'http://localhost:3000/users';

  Future<List<Beneficiary>> getCachedBeneficiaries() => _localDb.getAll();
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
      await _localDb.upsert(beneficiary);
      return beneficiary;
    } else {
      throw Exception('Failed to load beneficiary');
    }
  }

  Future<Beneficiary> createBeneficiary(Beneficiary beneficiary) async {
    final url = Uri.parse(_baseUrl);
    final payload = beneficiary.toJson();
    if (beneficiary.id == 0) {
      payload.remove('id');
    }
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode == 201) {
      final created = Beneficiary.fromJson(jsonDecode(response.body));
      await _localDb.upsert(created);
      return created;
    } else {
      throw Exception('Failed to create beneficiary');
    }
  }

  Future<Beneficiary> updateBeneficiary(Beneficiary beneficiary) async {
    final url = Uri.parse("$_baseUrl/${beneficiary.id}");
    final response = await http
        .put(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(beneficiary.toJson()),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final updated = Beneficiary.fromJson(jsonDecode(response.body));
      await _localDb.upsert(updated);
      return updated;
    } else {
      throw Exception("");
    }
  }

  Future<void> deleteBeneficiary(int id) async {
    final url = Uri.parse('$_baseUrl/$id');

    final response = await http
        .delete(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception(
        'Failed to delete beneficiary (Status: ${response.statusCode})',
      );
    }
    await _localDb.deleteById(id);
  }
}

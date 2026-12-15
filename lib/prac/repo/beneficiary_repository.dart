import 'dart:convert';

import 'package:bus_koi/prac/model/beneficiary.dart';
import 'package:http/http.dart' as http;

class BeneficiaryRepository {
  static const _baseUrl = 'https://jsonplaceholder.typicode.com/users';
  Future<List<Beneficiary>> fetchBeneficiaries({
    int limit = 5,
    int page = 1,
  }) async {
    final url = Uri.parse(
      '$_baseUrl?_page=$page&_limit=$limit',
    );
    final response = await http
        .get(url, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((json) => Beneficiary.fromJson(json)).toList();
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
      return Beneficiary.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to load beneficiary');
    }
  }

  Future<Beneficiary> createBeneficiary(Beneficiary beneficiary) async {
    final url = Uri.parse(_baseUrl);
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(beneficiary.toJson()),
    );
    if (response.statusCode == 201) {
      return Beneficiary.fromJson(jsonDecode(response.body));
    } else {
      throw Exception('Failed to create beneficiary');
    }
  }

  Future<Beneficiary> updateBeneficiary(Beneficiary beneficiary) async {
    final url = Uri.parse(
      "$_baseUrl/${beneficiary.id}",
    );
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
      return Beneficiary.fromJson(jsonDecode(response.body));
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
  }
}

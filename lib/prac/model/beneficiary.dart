import 'dart:convert';

import 'package:http/http.dart' as http;

class Beneficiary {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String address;

  Beneficiary({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
  });

  factory Beneficiary.fromJson(Map<String, dynamic> json) {
    final addressMap = json['address'] as Map<String, dynamic>?;
    final formattedAddress = addressMap != null
        ? '${addressMap['street'] ?? ''}, ${addressMap['city'] ?? ''}'
        : '';
    return Beneficiary(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      phone: json['phone'],
      address: formattedAddress,
    );
  }
}

Future<List<Beneficiary>> fetchBeneficiaries() async {
  final url = Uri.parse('https://jsonplaceholder.typicode.com/users');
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
  final url = Uri.parse('https://jsonplaceholder.typicode.com/users/$id');
  final response = await http
      .get(url, headers: {'Accept': 'application/json'})
      .timeout(const Duration(seconds: 10));
  if (response.statusCode == 200) {
    return Beneficiary.fromJson(jsonDecode(response.body));
  } else {
    throw Exception('Failed to load beneficiary');
  }
}

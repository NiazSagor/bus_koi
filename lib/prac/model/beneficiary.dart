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
    final rawAddressMap = json['address'];
    String formattedAddress = '';
    if (rawAddressMap is Map<String, dynamic>) {
      formattedAddress =
          '${rawAddressMap['street'] ?? ''}, ${rawAddressMap['city'] ?? ''}';
    } else if (rawAddressMap is String) {
      formattedAddress = rawAddressMap;
    }

    return Beneficiary(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      phone: json['phone'],
      address: formattedAddress,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
    };
  }
}

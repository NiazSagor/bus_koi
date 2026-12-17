class Beneficiary {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String address;
  final int version;
  final DateTime updatedAt;

  Beneficiary({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    this.version = 1,
    DateTime? updatedAt,
  }) : updatedAt = (updatedAt ?? DateTime.now()).toUtc();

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
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      address: formattedAddress,
      version: (json['version'] as num?)?.toInt() ?? 1,
      updatedAt: _parseUpdatedAt(json['updatedAt'] ?? json['updated_at']),
    );
  }

  static DateTime _parseUpdatedAt(dynamic raw) {
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
    }
    if (raw is String && raw.isNotEmpty) {
      return (DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0))
          .toUtc();
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  Beneficiary copyWith({
    int? id,
    String? name,
    String? email,
    String? phone,
    String? address,
    int? version,
    DateTime? updatedAt,
  }) {
    return Beneficiary(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool hasSameContent(Beneficiary other) {
    return id == other.id &&
        name == other.name &&
        email == other.email &&
        phone == other.phone &&
        address == other.address &&
        version == other.version &&
        updatedAt.millisecondsSinceEpoch ==
            other.updatedAt.millisecondsSinceEpoch;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'version': version,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }
}

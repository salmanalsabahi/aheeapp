enum UserRole {
  doctor,
  client;

  String get dbValue => name;

  String get arabicTitle => switch (this) {
        UserRole.doctor => 'حساب طبيب / عيادة',
        UserRole.client => 'حساب عميل — وثائقي',
      };

  static UserRole fromDbValue(String value) {
    return value == 'doctor' ? UserRole.doctor : UserRole.client;
  }
}

class AppUser {
  final String id;
  final String fullName;
  final String identifier;
  final String? phone;
  final UserRole role;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.identifier,
    this.phone,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isDoctor => role == UserRole.doctor;
  bool get isClient => role == UserRole.client;

  AppUser copyWith({
    String? fullName,
    String? phone,
    DateTime? updatedAt,
  }) {
    return AppUser(
      id: id,
      fullName: fullName ?? this.fullName,
      identifier: identifier,
      phone: phone ?? this.phone,
      role: role,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

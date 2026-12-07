enum Gender { male, female }

class Patient {
  final String id;
  final String fullName;
  final String? phone;
  final Gender? gender;
  final DateTime? dateOfBirth;
  final String? address;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  Patient({
    required this.id,
    required this.fullName,
    this.phone,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  Patient copyWith({
    String? id,
    String? fullName,
    String? phone,
    Gender? gender,
    DateTime? dateOfBirth,
    String? address,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Patient(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Calculates age dynamically based on dateOfBirth.
  int? get age {
    if (dateOfBirth == null) return null;
    final today = DateTime.now();
    int age = today.year - dateOfBirth!.year;
    
    if (today.month < dateOfBirth!.month ||
        (today.month == dateOfBirth!.month && today.day < dateOfBirth!.day)) {
      age--;
    }
    return age;
  }

  @override
  String toString() {
    return 'Patient(id: $id, fullName: $fullName, age: $age)';
  }
}

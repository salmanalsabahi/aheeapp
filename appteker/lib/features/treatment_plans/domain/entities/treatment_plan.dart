class TreatmentPlan {
  final String id;
  final String patientId;
  final String title;
  final String? description;
  final DateTime startDate;
  final DateTime? endDate;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  TreatmentPlan({
    required this.id,
    required this.patientId,
    required this.title,
    this.description,
    required this.startDate,
    this.endDate,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
  });

  /// A plan is active if today is on or after startDate,
  /// and (if endDate is present) today is on or before endDate.
  bool get isActive {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    
    if (today.isBefore(start)) return false;
    
    if (endDate != null) {
      final end = DateTime(endDate!.year, endDate!.month, endDate!.day);
      if (today.isAfter(end)) return false;
    }
    
    return true;
  }

  @override
  String toString() {
    return 'TreatmentPlan(id: $id, title: $title, isActive: $isActive)';
  }
}

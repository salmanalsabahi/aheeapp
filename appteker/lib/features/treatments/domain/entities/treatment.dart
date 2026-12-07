enum DurationUnit { days, weeks, months, years }
enum TreatmentStatus { active, paused, completed }
enum TreatmentComputedStatus { active, endingSoon, expired, paused, completed }

class Treatment {
  final String id;
  final String planId;
  final String name;
  final String dosage;
  final String frequency;
  final DateTime startDate;
  final int duration;
  final DurationUnit durationUnit;
  final TreatmentStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? patientName;
  final DateTime? lastDispensedAt;

  Treatment({
    required this.id,
    required this.planId,
    required this.name,
    required this.dosage,
    required this.frequency,
    required this.startDate,
    required this.duration,
    required this.durationUnit,
    required this.status,
    this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.patientName,
    this.lastDispensedAt,
  });

  /// Calculates the exact end date using standard calendar math (clamp then subtract).
  DateTime get endDate {
    if (durationUnit == DurationUnit.days) {
      return startDate.add(Duration(days: duration - 1));
    } else if (durationUnit == DurationUnit.weeks) {
      return startDate.add(Duration(days: (duration * 7) - 1));
    }
    
    int targetYear = startDate.year;
    int targetMonth = startDate.month;
    
    if (durationUnit == DurationUnit.months) {
      targetMonth += duration;
    } else if (durationUnit == DurationUnit.years) {
      targetYear += duration;
    }
    
    int targetDay = startDate.day;
    
    // Normalization: clamp targetDay to the maximum days in the target month.
    // e.g. Jan 31 + 1 month -> Feb 31 -> clamped to Feb 28 (or 29 in leap year).
    int maxDays = DateTime(targetYear, targetMonth + 1, 0).day;
    if (targetDay > maxDays) {
      targetDay = maxDays;
    }
    
    DateTime targetDate = DateTime(targetYear, targetMonth, targetDay, startDate.hour, startDate.minute, startDate.second);
    
    // Medical rule: duration includes the start day, so end date is targetDate - 1 day.
    return targetDate.subtract(const Duration(days: 1));
  }

  /// Calculates remaining days strictly by comparing Date parts (ignoring time).
  int get remainingDays {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = endDate;
    final endDay = DateTime(end.year, end.month, end.day);
    
    return endDay.difference(today).inDays;
  }

  /// Derives the computed UI status based on dates and explicit status.
  TreatmentComputedStatus get computedStatus {
    if (status == TreatmentStatus.paused) return TreatmentComputedStatus.paused;
    if (status == TreatmentStatus.completed) return TreatmentComputedStatus.completed;

    final daysLeft = remainingDays;
    
    if (daysLeft <= 0) {
      return TreatmentComputedStatus.expired;
    } else if (daysLeft <= 3) { // 3 days threshold for 'Ending Soon'
      return TreatmentComputedStatus.endingSoon;
    } else {
      return TreatmentComputedStatus.active;
    }
  }

  /// Total duration in days (inclusive of start and end day).
  int get totalDays {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    final days = end.difference(start).inDays + 1;
    return days > 0 ? days : 1;
  }

  /// Calculates remaining progress from 1.0 (full, just started) down to 0.0
  /// (expired). Progress decreases monotonically with remaining days.
  /// If the treatment is expired or duration has ended, it strictly returns 0.0.
  double get progress {
    if (status == TreatmentStatus.completed) return 0.0;
    if (computedStatus == TreatmentComputedStatus.expired || remainingDays <= 0) return 0.0;
    if (totalDays <= 0) return 0.0;

    final ratio = remainingDays / totalDays;
    return ratio.clamp(0.0, 1.0);
  }

  /// Returns completion percentage as remaining % (100% = full treatment ahead).
  /// Expired treatments always return 0%.
  int get progressPercentage {
    if (status == TreatmentStatus.completed || 
        computedStatus == TreatmentComputedStatus.expired || 
        remainingDays <= 0 || 
        progress <= 0.0) {
      return 0;
    }
    return (progress * 100).round();
  }

  /// Checks if the medication has been dispensed today.
  bool get isDispensedToday {
    if (lastDispensedAt == null) return false;
    final now = DateTime.now();
    return lastDispensedAt!.year == now.year &&
        lastDispensedAt!.month == now.month &&
        lastDispensedAt!.day == now.day;
  }

  /// Formatted time of dispensing (e.g. "10:30 ص").
  String? get lastDispensedTimeFormatted {
    if (lastDispensedAt == null) return null;
    final hour = lastDispensedAt!.hour;
    final minute = lastDispensedAt!.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'م' : 'ص';
    final formattedHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$formattedHour:$minute $period';
  }

  @override
  String toString() {
    return 'Treatment(name: $name, status: $status, computed: $computedStatus, dispensedToday: $isDispensedToday)';
  }

  Treatment copyWith({
    String? id,
    String? planId,
    String? name,
    String? dosage,
    String? frequency,
    DateTime? startDate,
    int? duration,
    DurationUnit? durationUnit,
    TreatmentStatus? status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? patientName,
    DateTime? lastDispensedAt,
    bool clearLastDispensedAt = false,
  }) {
    return Treatment(
      id: id ?? this.id,
      planId: planId ?? this.planId,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      frequency: frequency ?? this.frequency,
      startDate: startDate ?? this.startDate,
      duration: duration ?? this.duration,
      durationUnit: durationUnit ?? this.durationUnit,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      patientName: patientName ?? this.patientName,
      lastDispensedAt: clearLastDispensedAt ? null : (lastDispensedAt ?? this.lastDispensedAt),
    );
  }
}

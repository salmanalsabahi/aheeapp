import 'package:flutter_test/flutter_test.dart';
import 'package:aheeapp/features/treatments/domain/entities/treatment.dart';

void main() {
  group('Treatment endDate Calculation', () {
    Treatment createTreatment(DateTime start, int duration, DurationUnit unit) {
      return Treatment(
        id: '1',
        planId: '1',
        name: 'Test',
        dosage: '1',
        frequency: '1',
        startDate: start,
        duration: duration,
        durationUnit: unit,
        status: TreatmentStatus.active,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }

    test('1 October + 1 day', () {
      final start = DateTime(2023, 10, 1);
      final t = createTreatment(start, 1, DurationUnit.days);
      expect(t.endDate, DateTime(2023, 10, 1));
    });

    test('1 October + 7 days', () {
      final start = DateTime(2023, 10, 1);
      final t = createTreatment(start, 7, DurationUnit.days);
      expect(t.endDate, DateTime(2023, 10, 7));
    });

    test('1 October + 30 days', () {
      final start = DateTime(2023, 10, 1);
      final t = createTreatment(start, 30, DurationUnit.days);
      expect(t.endDate, DateTime(2023, 10, 30));
    });

    test('31 January + 1 month (Leap Year)', () {
      final start = DateTime(2024, 1, 31);
      final t = createTreatment(start, 1, DurationUnit.months);
      // Target: Feb 29. Minus 1 day: Feb 28.
      expect(t.endDate, DateTime(2024, 2, 28));
    });
    
    test('31 January + 1 month (Non-Leap Year)', () {
      final start = DateTime(2023, 1, 31);
      final t = createTreatment(start, 1, DurationUnit.months);
      // Target: Feb 28. Minus 1 day: Feb 27.
      expect(t.endDate, DateTime(2023, 2, 27));
    });

    test('30 January + 1 month (Non-Leap Year)', () {
      final start = DateTime(2023, 1, 30);
      final t = createTreatment(start, 1, DurationUnit.months);
      // Target: Feb 28. Minus 1 day: Feb 27.
      expect(t.endDate, DateTime(2023, 2, 27));
    });

    test('28 February + 1 month (Non-Leap Year)', () {
      final start = DateTime(2023, 2, 28);
      final t = createTreatment(start, 1, DurationUnit.months);
      // Target: March 28. Minus 1 day: March 27.
      expect(t.endDate, DateTime(2023, 3, 27));
    });

    test('29 February + 1 year (Leap Year)', () {
      final start = DateTime(2024, 2, 29);
      final t = createTreatment(start, 1, DurationUnit.years);
      // Target: Feb 28, 2025. Minus 1 day: Feb 27, 2025.
      expect(t.endDate, DateTime(2025, 2, 27));
    });

    test('28 February + 1 year (Non-Leap Year)', () {
      final start = DateTime(2023, 2, 28);
      final t = createTreatment(start, 1, DurationUnit.years);
      // Target: Feb 28, 2024. Minus 1 day: Feb 27, 2024.
      expect(t.endDate, DateTime(2024, 2, 27));
    });

    test('31 December + 1 month', () {
      final start = DateTime(2023, 12, 31);
      final t = createTreatment(start, 1, DurationUnit.months);
      // Target: Jan 31, 2024. Minus 1 day: Jan 30, 2024.
      expect(t.endDate, DateTime(2024, 1, 30));
    });

    test('31 December + 1 year', () {
      final start = DateTime(2023, 12, 31);
      final t = createTreatment(start, 1, DurationUnit.years);
      // Target: Dec 31, 2024. Minus 1 day: Dec 30, 2024.
      expect(t.endDate, DateTime(2024, 12, 30));
    });
    
    test('remainingDays calculation - 0 days left is expired', () {
      final now = DateTime.now();
      final t = createTreatment(now, 1, DurationUnit.days);
      expect(t.remainingDays, 0);
      expect(t.computedStatus, TreatmentComputedStatus.expired);
    });

    test('remainingDays calculation - 1 day left is endingSoon', () {
      final now = DateTime.now();
      final t = createTreatment(now, 2, DurationUnit.days);
      expect(t.remainingDays, 1);
      expect(t.computedStatus, TreatmentComputedStatus.endingSoon);
    });
    
    test('remainingDays calculation - expired', () {
      final now = DateTime.now();
      final start = now.subtract(const Duration(days: 2));
      final t = createTreatment(start, 1, DurationUnit.days);
      expect(t.remainingDays < 0, true);
      expect(t.computedStatus, TreatmentComputedStatus.expired);
    });
  });
}

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aheeapp/features/auth/presentation/providers/auth_provider.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

class DoseTrackerState {
  final Map<String, Set<String>> takenDatesByDoc;

  const DoseTrackerState({this.takenDatesByDoc = const {}});

  static String isoDay(DateTime d) {
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  bool isTakenOn(String docId, DateTime day) {
    final set = takenDatesByDoc[docId];
    if (set == null) return false;
    return set.contains(isoDay(day));
  }

  bool isTakenToday(String docId) => isTakenOn(docId, DateTime.now());

  List<bool> last7DaysStatus(String docId) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List<bool>.generate(7, (i) {
      final d = today.subtract(Duration(days: 6 - i));
      return isTakenOn(docId, d);
    });
  }

  int takenCountLast7Days(String docId) =>
      last7DaysStatus(docId).where((v) => v).length;

  int adherencePercent7Days(String docId) =>
      ((takenCountLast7Days(docId) / 7) * 100).round();

  int streakDays(String docId) {
    final set = takenDatesByDoc[docId];
    if (set == null || set.isEmpty) return 0;
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!set.contains(isoDay(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var count = 0;
    while (set.contains(isoDay(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }
}

class DoseTrackerNotifier extends Notifier<DoseTrackerState> {
  String get _storageKey {
    final userId = ref.watch(authProvider).asData?.value?.id ?? 'default';
    return 'wathaiqi_dose_log_$userId';
  }

  @override
  DoseTrackerState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return const DoseTrackerState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const DoseTrackerState();
      final result = <String, Set<String>>{};
      for (final entry in decoded.entries) {
        final key = entry.key.toString();
        final list = entry.value;
        if (list is List) {
          result[key] = list.map((e) => e.toString()).toSet();
        }
      }
      return DoseTrackerState(takenDatesByDoc: result);
    } catch (_) {
      return const DoseTrackerState();
    }
  }

  Future<void> toggleTakenToday(String docId) async {
    final todayIso = DoseTrackerState.isoDay(DateTime.now());
    final updatedMap = <String, Set<String>>{
      for (final e in state.takenDatesByDoc.entries)
        e.key: Set<String>.from(e.value),
    };
    final set = updatedMap.putIfAbsent(docId, () => <String>{});
    if (set.contains(todayIso)) {
      set.remove(todayIso);
    } else {
      set.add(todayIso);
    }

    // Keep last 90 entries per document to stay lightweight
    if (set.length > 90) {
      final sorted = set.toList()..sort();
      updatedMap[docId] = sorted.sublist(sorted.length - 90).toSet();
    }

    state = DoseTrackerState(takenDatesByDoc: updatedMap);
    final prefs = ref.read(sharedPreferencesProvider);
    final encodable = <String, List<String>>{
      for (final e in updatedMap.entries) e.key: e.value.toList()..sort(),
    };
    await prefs.setString(_storageKey, jsonEncode(encodable));
  }
}

final doseTrackerProvider =
    NotifierProvider<DoseTrackerNotifier, DoseTrackerState>(
  DoseTrackerNotifier.new,
);

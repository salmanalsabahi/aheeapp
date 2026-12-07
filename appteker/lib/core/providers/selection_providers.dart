import 'package:flutter_riverpod/flutter_riverpod.dart';

final selectedPatientIdProvider = NotifierProvider<SelectedPatientIdNotifier, String?>(() {
  return SelectedPatientIdNotifier();
});

class SelectedPatientIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setId(String? id) {
    state = id;
  }
}

final selectedPlanIdProvider = NotifierProvider<SelectedPlanIdNotifier, String?>(() {
  return SelectedPlanIdNotifier();
});

class SelectedPlanIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setId(String? id) {
    state = id;
  }
}

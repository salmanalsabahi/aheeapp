import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Source of the current time.
///
/// Overridable in tests so time-based behaviour (such as the app lock grace
/// period) can be verified without really waiting.
typedef Clock = DateTime Function();

final clockProvider = Provider<Clock>((ref) => DateTime.now);

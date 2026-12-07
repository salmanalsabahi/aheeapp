import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aheeapp/data/database/app_database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

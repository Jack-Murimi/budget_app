import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../main.dart';
import '../repositories/payee_category_repository.dart';

final payeeCategoryRepositoryProvider =
    Provider<PayeeCategoryRepository>((ref) {
  return PayeeCategoryRepository(ref.watch(dbProvider));
});

final payeeCategoryRulesProvider =
    StreamProvider<List<PayeeCategoryRule>>((ref) {
  return ref.watch(payeeCategoryRepositoryProvider).watchAll();
});

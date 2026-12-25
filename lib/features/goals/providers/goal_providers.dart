import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../main.dart';
import '../repositories/goal_repository.dart';

final goalRepositoryProvider = Provider<GoalRepository>(
  (ref) => GoalRepository(ref.watch(dbProvider)),
);

final savingsGoalsProvider = StreamProvider<List<SavingsGoal>>(
  (ref) => ref.watch(goalRepositoryProvider).watchAll(),
);

final goalContributionsProvider =
    StreamProvider.autoDispose.family<List<GoalContribution>, int>(
  (ref, goalId) => ref.watch(goalRepositoryProvider).watchContributions(goalId),
);

final allGoalContributionsProvider = StreamProvider<List<GoalContribution>>(
  (ref) => ref.watch(goalRepositoryProvider).watchAllContributions(),
);

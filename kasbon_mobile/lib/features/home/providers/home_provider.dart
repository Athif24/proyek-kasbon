import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart'
    show databaseChangeTickProvider;
import '../../../models/debt_with_payments.dart';
import '../../../models/home_summary.dart';
import '../../debts/providers/debt_list_provider.dart';

final homeSummaryProvider =
    AsyncNotifierProvider<HomeSummaryNotifier, HomeSummary>(
        HomeSummaryNotifier.new);

class HomeSummaryNotifier extends AsyncNotifier<HomeSummary> {
  @override
  Future<HomeSummary> build() async {
    ref.watch(databaseChangeTickProvider);
    return ref.read(debtRepositoryProvider).getHomeSummary();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(debtRepositoryProvider).getHomeSummary(),
    );
  }
}

final upcomingDueProvider =
    AsyncNotifierProvider<UpcomingDueNotifier, List<DebtWithPayments>>(
        UpcomingDueNotifier.new);

class UpcomingDueNotifier extends AsyncNotifier<List<DebtWithPayments>> {
  @override
  Future<List<DebtWithPayments>> build() async {
    ref.watch(databaseChangeTickProvider);
    return ref.read(debtRepositoryProvider).getUpcomingDue();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(debtRepositoryProvider).getUpcomingDue(),
    );
  }
}

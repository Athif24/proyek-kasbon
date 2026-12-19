import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/service_providers.dart';
import '../../../models/debt_with_payments.dart';
import '../../home/providers/home_provider.dart';
import 'debt_list_provider.dart';

final debtDetailProvider = AsyncNotifierProvider.family<
    DebtDetailNotifier, DebtWithPayments?, String>(DebtDetailNotifier.new);

class DebtDetailNotifier
    extends FamilyAsyncNotifier<DebtWithPayments?, String> {
  late String _id;

  @override
  Future<DebtWithPayments?> build(String id) async {
    _id = id;
    return ref.read(debtRepositoryProvider).getById(id);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(debtRepositoryProvider).getById(_id),
    );
  }

  Future<void> hapus() async {
    await ref.read(debtRepositoryProvider).softDeleteDebt(_id);
    await ref.read(reminderSchedulerProvider).rescheduleDebt(_id);
    state = const AsyncData(null);
    ref.invalidate(debtListProvider);
    ref.invalidate(homeSummaryProvider);
    ref.invalidate(upcomingDueProvider);
  }
}

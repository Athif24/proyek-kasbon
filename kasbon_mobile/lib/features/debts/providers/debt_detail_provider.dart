import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart'
    show databaseChangeTickProvider;
import '../../../core/services/service_providers.dart';
import '../../../models/debt_with_payments.dart';
import 'debt_list_provider.dart';

final debtDetailProvider = AsyncNotifierProvider.family<
    DebtDetailNotifier, DebtWithPayments?, String>(DebtDetailNotifier.new);

class DebtDetailNotifier
    extends FamilyAsyncNotifier<DebtWithPayments?, String> {
  late String _id;

  @override
  Future<DebtWithPayments?> build(String id) async {
    ref.watch(databaseChangeTickProvider);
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
    // Baca dulu sebelum menulis: tick membuat provider ini dijadwalkan rebuild.
    final repo = ref.read(debtRepositoryProvider);
    final scheduler = ref.read(reminderSchedulerProvider);
    await repo.softDeleteDebt(_id);
    await scheduler.rescheduleDebt(_id);
    state = const AsyncData(null);
  }
}

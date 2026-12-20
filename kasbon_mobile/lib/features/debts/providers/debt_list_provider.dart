import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart'
    show databaseChangeTickProvider, databaseProvider;
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_filter.dart';
import '../data/debt_repository.dart';
import '../data/payment_repository.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return PaymentRepository(ref.watch(databaseProvider));
});

final debtRepositoryProvider = Provider<DebtRepository>((ref) {
  return DebtRepository(
    ref.watch(databaseProvider),
    ref.watch(paymentRepositoryProvider),
  );
});

class DebtListQuery {
  const DebtListQuery({required this.arah, required this.filter});

  final DebtDirection arah;
  final DebtFilter filter;

  @override
  bool operator ==(Object other) {
    return other is DebtListQuery &&
        other.arah == arah &&
        other.filter == filter;
  }

  @override
  int get hashCode => Object.hash(arah, filter);
}

final debtListProvider = AsyncNotifierProvider.family<
    DebtListNotifier, List<DebtWithPayments>, DebtListQuery>(DebtListNotifier.new);

class DebtListNotifier
    extends FamilyAsyncNotifier<List<DebtWithPayments>, DebtListQuery> {
  late DebtListQuery _query;

  @override
  Future<List<DebtWithPayments>> build(DebtListQuery query) async {
    ref.watch(databaseChangeTickProvider);
    _query = query;
    return ref.read(debtRepositoryProvider).getDebts(
          arah: query.arah,
          filter: query.filter,
        );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(debtRepositoryProvider).getDebts(
            arah: _query.arah,
            filter: _query.filter,
          ),
    );
  }
}

/// Semua catatan aktif (belum lunas + lunas + terlambat) untuk satu arah.
/// Dipakai pencarian/notifikasi yang perlu cakupan penuh.
final allDebtsByDirectionProvider = FutureProvider.family<
    List<DebtWithPayments>, DebtDirection>((ref, arah) async {
  ref.watch(databaseChangeTickProvider);
  final repo = ref.watch(debtRepositoryProvider);
  // Ambil semua: gabungkan belumLunas + lunas (mencakup terlambat juga di belumLunas).
  final belum = await repo.getDebts(arah: arah, filter: DebtFilter.belumLunas);
  final lunas = await repo.getDebts(arah: arah, filter: DebtFilter.lunas);
  return [...belum, ...lunas];
});

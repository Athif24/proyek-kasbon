import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart'
    show databaseChangeTickProvider;
import '../../../core/services/service_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/payment.dart';
import 'debt_list_provider.dart';

final paymentHistoryProvider = AsyncNotifierProvider.family<
    PaymentHistoryNotifier, List<Payment>, String>(PaymentHistoryNotifier.new);

class PaymentHistoryNotifier
    extends FamilyAsyncNotifier<List<Payment>, String> {
  late String _debtId;

  @override
  Future<List<Payment>> build(String debtId) async {
    ref.watch(databaseChangeTickProvider);
    _debtId = debtId;
    return ref.read(paymentRepositoryProvider).getByDebtId(debtId);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(paymentRepositoryProvider).getByDebtId(_debtId),
    );
  }
}

class PaymentActionState {
  const PaymentActionState({this.isSaving = false, this.error});

  final bool isSaving;
  final String? error;

  PaymentActionState copyWith({bool? isSaving, String? error}) {
    return PaymentActionState(
      isSaving: isSaving ?? this.isSaving,
      error: error,
    );
  }
}

final paymentActionProvider =
    NotifierProvider<PaymentActionNotifier, PaymentActionState>(
        PaymentActionNotifier.new);

class PaymentActionNotifier extends Notifier<PaymentActionState> {
  @override
  PaymentActionState build() => const PaymentActionState();

  static String? validasiNominal(String value, int sisa) {
    final nominal = MoneyUtils.parseRupiah(value);
    if (nominal <= 0) return 'Nominal harus lebih dari 0';
    if (nominal > sisa) return 'Nominal tidak boleh melebihi sisa';
    return null;
  }

  /// Batas tanggal bayar: tidak sebelum tanggal pinjam dan tidak setelah hari ini.
  /// Semua perbandingan memakai tanggal saja (jam diabaikan).
  static String? validasiTanggal({
    required DateTime tanggal,
    required DateTime tanggalPinjam,
    required DateTime today,
  }) {
    final dipilih = DateTime(tanggal.year, tanggal.month, tanggal.day);
    const pesanBawah = 'Tanggal tidak boleh sebelum tanggal pinjam';
    const pesanAtas = 'Tanggal tidak boleh melebihi hari ini';
    final bawah = DateTime(
      tanggalPinjam.year,
      tanggalPinjam.month,
      tanggalPinjam.day,
    );
    final atas = DateTime(today.year, today.month, today.day);
    if (bawah.isAfter(atas)) return pesanBawah;
    if (dipilih.isBefore(bawah)) return pesanBawah;
    if (dipilih.isAfter(atas)) return pesanAtas;
    return null;
  }

  Future<bool> catatPembayaran(
    String debtId,
    int nominal, {
    DateTime? tanggal,
  }) async {
    if (state.isSaving) return false;
    state = const PaymentActionState(isSaving: true);
    try {
      final tanggalBayar = tanggal ?? DateUtilsApp.todayJakarta();
      await ref.read(paymentRepositoryProvider).addPayment(
            debtId: debtId,
            nominal: nominal,
            tanggal: DateUtilsApp.toIsoDate(
              DateTime(tanggalBayar.year, tanggalBayar.month, tanggalBayar.day),
            ),
          );
      await ref.read(reminderSchedulerProvider).rescheduleDebt(debtId);
      state = const PaymentActionState();
      return true;
    } catch (_) {
      state = const PaymentActionState(error: 'Gagal mencatat pembayaran');
      return false;
    }
  }

  Future<bool> tandaiLunas(String debtId) async {
    if (state.isSaving) return false;
    state = const PaymentActionState(isSaving: true);
    try {
      await ref.read(debtRepositoryProvider).markAsPaid(debtId);
      await ref.read(reminderSchedulerProvider).rescheduleDebt(debtId);
      state = const PaymentActionState();
      return true;
    } catch (_) {
      state = const PaymentActionState(error: 'Gagal menandai lunas');
      return false;
    }
  }
}

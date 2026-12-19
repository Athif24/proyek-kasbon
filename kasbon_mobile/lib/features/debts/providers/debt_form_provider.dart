import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/service_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/debt_input.dart';
import '../../../models/enums/debt_direction.dart';
import '../../home/providers/home_provider.dart';
import 'debt_detail_provider.dart';
import 'debt_list_provider.dart';
import 'payment_provider.dart';

class DebtFormState {
  const DebtFormState({
    this.arah = DebtDirection.hutangSaya,
    this.nama = '',
    this.nomorWa = '',
    this.nominal = '',
    required this.tanggalPinjam,
    required this.jatuhTempo,
    this.catatan = '',
    this.pengingatH3 = true,
    this.pengingatH1 = true,
    this.pengingatH0 = true,
    this.isSaving = false,
    this.notifikasiDitolak = false,
    this.errorMessage,
    this.fieldErrors = const <String, String>{},
  });

  final DebtDirection arah;
  final String nama;
  final String nomorWa;
  final String nominal;
  final DateTime tanggalPinjam;
  final DateTime jatuhTempo;
  final String catatan;
  final bool pengingatH3;
  final bool pengingatH1;
  final bool pengingatH0;
  final bool isSaving;
  final bool notifikasiDitolak;
  final String? errorMessage;
  final Map<String, String> fieldErrors;

  DebtFormState copyWith({
    DebtDirection? arah,
    String? nama,
    String? nomorWa,
    String? nominal,
    DateTime? tanggalPinjam,
    DateTime? jatuhTempo,
    String? catatan,
    bool? pengingatH3,
    bool? pengingatH1,
    bool? pengingatH0,
    bool? isSaving,
    bool? notifikasiDitolak,
    String? errorMessage,
    Map<String, String>? fieldErrors,
  }) {
    return DebtFormState(
      arah: arah ?? this.arah,
      nama: nama ?? this.nama,
      nomorWa: nomorWa ?? this.nomorWa,
      nominal: nominal ?? this.nominal,
      tanggalPinjam: tanggalPinjam ?? this.tanggalPinjam,
      jatuhTempo: jatuhTempo ?? this.jatuhTempo,
      catatan: catatan ?? this.catatan,
      pengingatH3: pengingatH3 ?? this.pengingatH3,
      pengingatH1: pengingatH1 ?? this.pengingatH1,
      pengingatH0: pengingatH0 ?? this.pengingatH0,
      isSaving: isSaving ?? this.isSaving,
      notifikasiDitolak: notifikasiDitolak ?? this.notifikasiDitolak,
      errorMessage: errorMessage,
      fieldErrors: fieldErrors ?? this.fieldErrors,
    );
  }
}

/// Argumen family: string kosong berarti mode Tambah.
final debtFormProvider =
    AsyncNotifierProvider.family<DebtFormNotifier, DebtFormState, String>(
        DebtFormNotifier.new);

class DebtFormNotifier extends FamilyAsyncNotifier<DebtFormState, String> {
  late String _debtId;

  @override
  Future<DebtFormState> build(String debtId) async {
    _debtId = debtId;
    if (debtId.isEmpty) {
      final today = DateUtilsApp.todayJakarta();
      return DebtFormState(
        tanggalPinjam: today,
        jatuhTempo: today.add(const Duration(days: 30)),
      );
    }

    final item = await ref.read(debtRepositoryProvider).getById(debtId);
    if (item == null) throw StateError('Catatan tidak ditemukan');
    final debt = item.debt;
    return DebtFormState(
      arah: debt.arah,
      nama: debt.nama,
      nomorWa: debt.nomorWa ?? '',
      nominal: debt.nominalTotal.toString(),
      tanggalPinjam: DateUtilsApp.parseIsoDate(debt.tanggalPinjam),
      jatuhTempo: DateUtilsApp.parseIsoDate(debt.jatuhTempo),
      catatan: debt.catatan ?? '',
      pengingatH3: debt.pengingatH3,
      pengingatH1: debt.pengingatH1,
      pengingatH0: debt.pengingatH0,
    );
  }

  void setArah(DebtDirection value) => _update((s) => s.copyWith(arah: value));

  void setNama(String value) => _update((s) => s.copyWith(nama: value));

  void setNomorWa(String value) => _update((s) => s.copyWith(nomorWa: value));

  void setNominal(String value) => _update((s) => s.copyWith(nominal: value));

  void setTanggalPinjam(DateTime value) {
    _update((s) => s.copyWith(tanggalPinjam: value));
  }

  void setJatuhTempo(DateTime value) {
    _update((s) => s.copyWith(jatuhTempo: value));
  }

  void setCatatan(String value) => _update((s) => s.copyWith(catatan: value));

  void setPengingatH3(bool value) {
    _update((s) => s.copyWith(pengingatH3: value));
  }

  void setPengingatH1(bool value) {
    _update((s) => s.copyWith(pengingatH1: value));
  }

  void setPengingatH0(bool value) {
    _update((s) => s.copyWith(pengingatH0: value));
  }

  /// Mengembalikan id catatan jika berhasil, null jika validasi/gagal simpan.
  Future<String?> submit() async {
    final current = state.value;
    if (current == null) return null;

    final errors = _validasi(current);
    if (errors.isNotEmpty) {
      state = AsyncData(
        current.copyWith(
          fieldErrors: errors,
          errorMessage: errors.values.first,
          isSaving: false,
        ),
      );
      return null;
    }

    final input = DebtInput(
      arah: current.arah,
      nama: current.nama,
      nomorWa: current.nomorWa,
      nominalTotal: MoneyUtils.parseRupiah(current.nominal),
      tanggalPinjam: current.tanggalPinjam,
      jatuhTempo: current.jatuhTempo,
      catatan: current.catatan,
      pengingatH3: current.pengingatH3,
      pengingatH1: current.pengingatH1,
      pengingatH0: current.pengingatH0,
    );

    state = AsyncData(
      current.copyWith(
        isSaving: true,
        notifikasiDitolak: false,
        errorMessage: null,
        fieldErrors: const {},
      ),
    );

    try {
      final repo = ref.read(debtRepositoryProvider);
      final String id;
      if (_debtId.isEmpty) {
        id = await repo.addDebt(input);
      } else {
        await repo.updateDebt(_debtId, input);
        id = _debtId;
        ref.invalidate(debtDetailProvider(_debtId));
        ref.invalidate(paymentHistoryProvider(_debtId));
      }
      ref.invalidate(debtListProvider);
      ref.invalidate(homeSummaryProvider);
      ref.invalidate(upcomingDueProvider);

      final adaPengingat = input.pengingatH3 ||
          input.pengingatH1 ||
          input.pengingatH0;
      final ditolak = adaPengingat &&
          (await ref
                  .read(notificationServiceProvider)
                  .requestNotificationsPermissionOnce() ==
              false);

      await ref.read(reminderSchedulerProvider).rescheduleDebt(id);
      state = AsyncData(
        current.copyWith(isSaving: false, notifikasiDitolak: ditolak),
      );
      return id;
    } catch (_) {
      state = AsyncData(
        current.copyWith(
          isSaving: false,
          errorMessage: 'Gagal menyimpan catatan',
        ),
      );
      return null;
    }
  }

  void _update(DebtFormState Function(DebtFormState state) update) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(update(current));
  }

  Map<String, String> _validasi(DebtFormState value) {
    final errors = <String, String>{};
    if (value.nama.trim().isEmpty) {
      errors['nama'] = 'Nama wajib diisi';
    }
    if (MoneyUtils.parseRupiah(value.nominal) <= 0) {
      errors['nominal'] = 'Nominal harus lebih dari 0';
    }
    if (value.jatuhTempo.isBefore(value.tanggalPinjam)) {
      errors['jatuhTempo'] = 'Jatuh tempo tidak boleh sebelum tanggal pinjam';
    }
    return errors;
  }
}

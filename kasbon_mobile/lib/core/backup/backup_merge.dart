import 'package:drift/drift.dart';

import '../database/app_database.dart';
import 'backup_models.dart';

class DebtMergeAction {
  const DebtMergeAction({required this.companion, required this.action});

  final DebtsCompanion companion;
  final MergeAction action;
}

class PaymentMergeAction {
  const PaymentMergeAction({required this.companion, required this.action});

  final PaymentsCompanion companion;
  final MergeAction action;
}

enum MergeAction { tambah, perbarui, lewati }

/// Semua keputusan gabung dihitung murni dari data berkas + data lokal.
/// Tidak ada transaksi/DB di sini; pemanggil yang menjalankan dalam transaksi.
class BackupMerge {
  BackupMerge._();

  static List<DebtMergeAction> debts(
    List<Map<String, dynamic>> incoming,
    Map<String, DebtRow> existing,
  ) {
    final result = <DebtMergeAction>[];
    for (final row in incoming) {
      final id = row['id'] as String;
      final local = existing[id];
      final incomingUpdated = row['updated_at'] as String;
      if (local == null) {
        result.add(DebtMergeAction(
          companion: _debtCompanion(row),
          action: MergeAction.tambah,
        ));
        continue;
      }
      if (incomingUpdated.compareTo(local.updatedAt) <= 0) {
        result.add(const _SkipDebt());
        continue;
      }
      result.add(DebtMergeAction(
        companion: _debtCompanion(row),
        action: MergeAction.perbarui,
      ));
    }
    return result;
  }

  static List<PaymentMergeAction> payments(
    List<Map<String, dynamic>> incoming,
    Map<String, PaymentRow> existing,
  ) {
    final result = <PaymentMergeAction>[];
    for (final row in incoming) {
      final id = row['id'] as String;
      final local = existing[id];
      final incomingUpdated = row['updated_at'] as String;
      if (local == null) {
        result.add(PaymentMergeAction(
          companion: _paymentCompanion(row),
          action: MergeAction.tambah,
        ));
        continue;
      }
      if (incomingUpdated.compareTo(local.updatedAt) <= 0) {
        result.add(const _SkipPayment());
        continue;
      }
      result.add(PaymentMergeAction(
        companion: _paymentCompanion(row),
        action: MergeAction.perbarui,
      ));
    }
    return result;
  }

  static DebtsCompanion _debtCompanion(Map<String, dynamic> row) =>
      DebtsCompanion(
        id: Value(row['id'] as String),
        arah: Value(row['arah'] as String),
        nama: Value(row['nama'] as String),
        nomorWa: Value(row['nomor_wa'] as String?),
        nominalTotal: Value(row['nominal_total'] as int),
        tanggalPinjam: Value(row['tanggal_pinjam'] as String),
        jatuhTempo: Value(row['jatuh_tempo'] as String),
        catatan: Value(row['catatan'] as String?),
        pengingatH3: Value(row['pengingat_h3'] as bool),
        pengingatH1: Value(row['pengingat_h1'] as bool),
        pengingatH0: Value(row['pengingat_h0'] as bool),
        createdAt: Value(row['created_at'] as String),
        updatedAt: Value(row['updated_at'] as String),
        deletedAt: Value(row['deleted_at'] as String?),
        isDirty: const Value(true),
      );

  static PaymentsCompanion _paymentCompanion(Map<String, dynamic> row) =>
      PaymentsCompanion(
        id: Value(row['id'] as String),
        debtId: Value(row['debt_id'] as String),
        nominal: Value(row['nominal'] as int),
        tanggal: Value(row['tanggal'] as String),
        createdAt: Value(row['created_at'] as String),
        updatedAt: Value(row['updated_at'] as String),
        deletedAt: Value(row['deleted_at'] as String?),
        isDirty: const Value(true),
      );
}

class _SkipDebt extends DebtMergeAction {
  const _SkipDebt()
      : super(companion: const DebtsCompanion(), action: MergeAction.lewati);
}

class _SkipPayment extends PaymentMergeAction {
  const _SkipPayment()
      : super(companion: const PaymentsCompanion(), action: MergeAction.lewati);
}

extension MergeSummaryExt on List<DebtMergeAction> {
  MergeSummary get debtSummary => fold(
        const MergeSummary(),
        (sum, action) => sum +
            switch (action.action) {
              MergeAction.tambah =>
                const MergeSummary(added: 1),
              MergeAction.perbarui =>
                const MergeSummary(updated: 1),
              MergeAction.lewati =>
                const MergeSummary(skipped: 1),
            },
      );
}

extension PaymentMergeSummaryExt on List<PaymentMergeAction> {
  MergeSummary get paymentSummary => fold(
        const MergeSummary(),
        (sum, action) => sum +
            switch (action.action) {
              MergeAction.tambah =>
                const MergeSummary(added: 1),
              MergeAction.perbarui =>
                const MergeSummary(updated: 1),
              MergeAction.lewati =>
                const MergeSummary(skipped: 1),
            },
      );
}

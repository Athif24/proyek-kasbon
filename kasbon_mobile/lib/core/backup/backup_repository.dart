import 'dart:io';

import '../database/app_database.dart';
import '../database/daos/debt_dao.dart';
import '../database/daos/payment_dao.dart';
import '../services/reminder_scheduler.dart';
import '../settings/app_settings.dart';
import '../settings/data/settings_repository.dart';
import 'backup_merge.dart';
import 'backup_models.dart';
import 'backup_serializer.dart';

class RestoreResult {
  const RestoreResult({
    required this.debts,
    required this.payments,
    required this.settings,
  });

  final MergeSummary debts;
  final MergeSummary payments;
  final BackupSettings settings;

  MergeSummary get total => debts + payments;
}

/// Orkestrasi cadangan & pemulihan. Semua keputusan gabung ada di BackupMerge;
/// semua validasi ada di BackupValidator (dipanggil sebelum metode ini).
class BackupRepository {
  BackupRepository(this._db, this._settings, this._scheduler);

  final AppDatabase _db;
  final SettingsRepository _settings;
  final ReminderSchedulerApi _scheduler;

  Future<BackupData> kumpulkanData() async {
    final debts = await _db.select(_db.debts).get();
    final payments = await _db.select(_db.payments).get();
    final settings = await _settings.get();
    return BackupSerializer.build(debts, payments, settings);
  }

  Future<File> tulis(BackupData data) => BackupSerializer.write(data);

  /// Gabung dalam SATU transaksi. Soft delete ikut terbawa, semua baris yang
  /// berubah ditandai is_dirty = true (sudah di companion dari BackupMerge).
  Future<RestoreResult> pulihkan(BackupData data) async {
    final debtRows = await _db.select(_db.debts).get();
    final paymentRows = await _db.select(_db.payments).get();
    final debtMap = {for (final row in debtRows) row.id: row};
    final paymentMap = {for (final row in paymentRows) row.id: row};

    final debtActions = BackupMerge.debts(data.debts, debtMap);
    final paymentActions = BackupMerge.payments(data.payments, paymentMap);

    await _db.transaction(() async {
      for (final action in debtActions) {
        if (action.action == MergeAction.lewati) continue;
        await _db.into(_db.debts).insertOnConflictUpdate(action.companion);
      }
      for (final action in paymentActions) {
        if (action.action == MergeAction.lewati) continue;
        await _db.into(_db.payments).insertOnConflictUpdate(action.companion);
      }
      // Semua baris (termasuk yang sudah ada sebelum pemulihan) ditandai dirty
      // dan kursor direset agar seluruh data ikut terunggah ke server.
      await DebtDao(_db).markAllDirty();
      await PaymentDao(_db).markAllDirty();
      await _settings.resetSyncProgress();
    });

    final settingsFile = data.settings;
    await _settings.applyFromBackup(
      AppSettingsData(
        notificationsEnabled: settingsFile.notificationsEnabled,
        reminderHour: settingsFile.reminderHour,
        reminderMinute: settingsFile.reminderMinute,
        waTemplatePiutang: settingsFile.waTemplatePiutang,
        waTemplateHutang: settingsFile.waTemplateHutang,
      ),
    );
    await _scheduler.rescheduleAll();

    return RestoreResult(
      debts: debtActions.debtSummary,
      payments: paymentActions.paymentSummary,
      settings: data.settings,
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/backup/backup_models.dart';
import '../../../core/backup/backup_repository.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/export/export_rows.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/utils/date_utils.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/data/payment_repository.dart';
import '../../sync/providers/sync_provider.dart';

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(
    ref.watch(databaseProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(reminderSchedulerProvider),
  );
});

final exportSectionsProvider =
    FutureProvider.family<List<ExportSection>, ExportFilter>((ref, filter) async {
  ref.watch(databaseChangeTickProvider);
  final db = ref.watch(databaseProvider);
  final repository = DebtRepository(db, PaymentRepository(db));
  final items = await repository.getAllActive();
  return ExportRows.build(
    items: items,
    filter: filter,
    todayJakarta: DateUtilsApp.todayJakarta(),
  );
});

final backupControllerProvider =
    NotifierProvider<BackupController, RestoreResult?>(BackupController.new);

class BackupController extends Notifier<RestoreResult?> {
  @override
  RestoreResult? build() => null;

  /// Kumpulkan seluruh data, tulis ke temp, lalu bagikan.
  /// Waktu cadangan HANYA dicatat bila share tidak dibatalkan.
  Future<String> cadangkan() async {
    final data = await ref.read(backupRepositoryProvider).kumpulkanData();
    final file = await ref.read(backupRepositoryProvider).tulis(data);
    final result = await ref.read(shareServiceProvider).shareFile(
          file,
          subject: 'Cadangan Kasbon',
        );

    switch (result.status) {
      case ShareResultStatus.success:
        await ref.read(appSettingsProvider.notifier).catatBackup(data.exportedAt);
        return 'Cadangan dibagikan.';
      case ShareResultStatus.dismissed:
        // Sheet ditutup tanpa aksi: jangan catat waktu cadangan.
        return 'Cadangan dibatalkan.';
      case ShareResultStatus.unavailable:
        // Platform tidak memberi kepastian aksi pengguna.
        await ref.read(appSettingsProvider.notifier).catatBackup(data.exportedAt);
        return 'Berkas cadangan dikirim ke menu berbagi.';
    }
  }

  /// Data sudah divalidasi UI sebelum memanggil ini.
  /// Sinkron aktif ditunggu & pemicu dijeda selama pemulihan agar tidak
  /// menginterupsi transaksi; pemicu diaktifkan lagi juga bila gagal.
  Future<RestoreResult> pulihkan(BackupData data) async {
    final sync = ref.read(syncControllerProvider.notifier);
    await sync.pauseAndAwaitActiveRun();
    try {
      final result = await ref.read(backupRepositoryProvider).pulihkan(data);

      await ref.read(appSettingsProvider.notifier).refresh();
      await sync.refreshStatus();

      state = result;
      return result;
    } finally {
      sync.resumeTriggers();
      sync.scheduleOnDataChange();
    }
  }
}

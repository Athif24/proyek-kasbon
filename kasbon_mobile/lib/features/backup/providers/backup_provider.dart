import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backup/backup_models.dart';
import '../../../core/backup/backup_repository.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/export/export_rows.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/utils/date_utils.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/data/payment_repository.dart';
import '../../debts/providers/debt_detail_provider.dart';
import '../../debts/providers/debt_list_provider.dart';
import '../../home/providers/home_provider.dart';
import '../../stats/providers/stats_provider.dart';

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(
    ref.watch(databaseProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(reminderSchedulerProvider),
  );
});

final exportSectionsProvider =
    FutureProvider.family<List<ExportSection>, ExportFilter>((ref, filter) async {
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

  /// Kumpulkan seluruh data, tulis ke temp, simpan waktu, lalu bagikan.
  Future<File> cadangkan() async {
    final data = await ref.read(backupRepositoryProvider).kumpulkanData();
    final file = await ref.read(backupRepositoryProvider).tulis(data);
    await ref.read(appSettingsProvider.notifier).catatBackup(data.exportedAt);
    await ref.read(shareServiceProvider).shareFile(
          file,
          subject: 'Cadangan Kasbon',
        );
    return file;
  }

  /// Data sudah divalidasi UI sebelum memanggil ini.
  Future<RestoreResult> pulihkan(BackupData data) async {
    final result = await ref.read(backupRepositoryProvider).pulihkan(data);

    ref.invalidate(debtListProvider);
    ref.invalidate(allDebtsByDirectionProvider);
    ref.invalidate(debtDetailProvider);
    ref.invalidate(homeSummaryProvider);
    ref.invalidate(upcomingDueProvider);
    ref.invalidate(statsProvider);
    await ref.read(appSettingsProvider.notifier).refresh();

    state = result;
    return result;
  }
}

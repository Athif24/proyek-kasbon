import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/daos/debt_dao.dart';
import '../../../core/database/daos/payment_dao.dart';
import '../../../core/settings/data/settings_repository.dart';
import 'sync_models.dart';

class SyncSnapshot {
  const SyncSnapshot({
    required this.debts,
    required this.payments,
    required this.blocked,
  });

  final List<SyncDebt> debts;
  final List<SyncPayment> payments;
  final List<SyncBlockedEntry> blocked;
}

/// Kontrak penyimpanan untuk engine sinkronisasi (bisa di-fake di test).
abstract class SyncStore {
  Future<SyncSnapshot> loadDirtySnapshot();
  Future<void> clearDirtyIfUnchanged(String entity, String id, String updatedAt);
  Future<void> applyPulledRows({
    required List<Map<String, dynamic>> debts,
    required List<Map<String, dynamic>> payments,
  });
  Future<void> saveCursor(String? cursor);
  Future<void> saveLastSuccessAt(String isoUtc);
  Future<void> saveError({String? code, String? message});
  Future<void> saveBlockedRows(List<SyncBlockedEntry> entries);
  Future<String?> getCursor();
  Future<List<SyncBlockedEntry>> getBlockedRows();
  Future<int> countUnsent();
  /// True bila ada baris kotor yang masih perlu dicoba kirim (tidak termasuk
  /// baris yang sudah diingat tertolak tanpa perubahan).
  Future<bool> hasPendingPush();
  Future<void> wipeLocalData();
}

class DriftSyncStore implements SyncStore {
  DriftSyncStore(this._db, this._settings)
      : _debts = DebtDao(_db),
        _payments = PaymentDao(_db);

  final AppDatabase _db;
  final SettingsRepository _settings;
  final DebtDao _debts;
  final PaymentDao _payments;

  /// Hanya baris dirty yang dikoreksi sebelum dikirim. Bila jam HP masih maju,
  /// nilai "sekarang" juga maju bagi server sehingga pesan timestamp_in_future
  /// tetap tampil seperti semula.
  static const int _futureToleranceMs = 5 * 60 * 1000;

  Future<void> _correctFutureTimestamps() async {
    final now = DateTime.now().toUtc();
    final nowMs = now.millisecondsSinceEpoch;
    final cutoffMs = nowMs + _futureToleranceMs;
    final nowIso = now.toIso8601String();

    final debtRows = await _debts.getDirtyRows();
    for (final row in debtRows) {
      var createdAt = row.createdAt;
      var updatedAt = row.updatedAt;
      var deletedAt = row.deletedAt;
      var changed = false;
      if (parseTimestampMs(createdAt) > cutoffMs) {
        createdAt = nowIso;
        changed = true;
      }
      if (parseTimestampMs(updatedAt) > cutoffMs) {
        updatedAt = nowIso;
        changed = true;
      }
      if (deletedAt != null && parseTimestampMs(deletedAt) > cutoffMs) {
        deletedAt = nowIso;
        changed = true;
      }
      // created_at tidak boleh lebih besar dari updated_at.
      if (parseTimestampMs(createdAt) > parseTimestampMs(updatedAt)) {
        updatedAt = createdAt;
        changed = true;
      }
      if (changed) {
        await _debts.updateDebt(
          DebtsCompanion(
            id: Value(row.id),
            createdAt: Value(createdAt),
            updatedAt: Value(updatedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      }
    }

    final paymentRows = await _payments.getDirtyRows();
    for (final row in paymentRows) {
      var createdAt = row.createdAt;
      var updatedAt = row.updatedAt;
      var deletedAt = row.deletedAt;
      var changed = false;
      if (parseTimestampMs(createdAt) > cutoffMs) {
        createdAt = nowIso;
        changed = true;
      }
      if (parseTimestampMs(updatedAt) > cutoffMs) {
        updatedAt = nowIso;
        changed = true;
      }
      if (deletedAt != null && parseTimestampMs(deletedAt) > cutoffMs) {
        deletedAt = nowIso;
        changed = true;
      }
      if (parseTimestampMs(createdAt) > parseTimestampMs(updatedAt)) {
        updatedAt = createdAt;
        changed = true;
      }
      if (changed) {
        await (_db.update(_db.payments)..where((t) => t.id.equals(row.id)))
            .write(
          PaymentsCompanion(
            createdAt: Value(createdAt),
            updatedAt: Value(updatedAt),
            deletedAt: Value(deletedAt),
          ),
        );
      }
    }
  }

  @override
  Future<SyncSnapshot> loadDirtySnapshot() async {
    await _correctFutureTimestamps();
    final debtRows = await _debts.getDirtyRows();
    final paymentRows = await _payments.getDirtyRows();
    final debts = [for (final row in debtRows) SyncDebt.fromRow(row)];
    final payments = [for (final row in paymentRows) SyncPayment.fromRow(row)];
    final current = <String, String>{
      for (final d in debts) 'debts:${d.id}': d.updatedAt,
      for (final p in payments) 'payments:${p.id}': p.updatedAt,
    };

    // Ingat (entity, id, updated_at) baris tertolak. Catatan lama yang barisnya
    // sudah berubah atau sudah tidak dirty dibuang => baris itu boleh dicoba lagi.
    final stored = await getBlockedRows();
    final blocked = <SyncBlockedEntry>[];
    final stillBlocked = <String>{};
    for (final entry in stored) {
      final key = '${entry.entity}:${entry.id}';
      if (current[key] == entry.updatedAt) {
        blocked.add(entry);
        stillBlocked.add(key);
      }
    }
    if (blocked.length != stored.length) {
      await saveBlockedRows(blocked);
    }

    final toSendDebts = [
      for (final d in debts)
        if (!stillBlocked.contains('debts:${d.id}')) d,
    ];
    final toSendPayments = [
      for (final p in payments)
        if (!stillBlocked.contains('payments:${p.id}')) p,
    ];
    return SyncSnapshot(
      debts: toSendDebts,
      payments: toSendPayments,
      blocked: blocked,
    );
  }

  @override
  Future<void> clearDirtyIfUnchanged(
    String entity,
    String id,
    String updatedAt,
  ) {
    return entity == 'debts'
        ? _debts.clearDirtyIfUnchanged(id, updatedAt)
        : _payments.clearDirtyIfUnchanged(id, updatedAt);
  }

  @override
  Future<void> applyPulledRows({
    required List<Map<String, dynamic>> debts,
    required List<Map<String, dynamic>> payments,
  }) async {
    // SATU transaksi, debts dulu lalu payments. Setiap debt diproses dengan
    // insert/update berdasarkan id (TANPA insertOnConflictUpdate/replace)
    // agar FK cascade tidak menghapus payments yang sudah ada.
    await _db.transaction(() async {
      for (final json in debts) {
        final remote = SyncDebt.fromJson(json);
        final existing = await _debts.getById(remote.id);
        if (existing != null) {
          final localMs = parseTimestampMs(existing.updatedAt);
          final remoteMs = parseTimestampMs(remote.updatedAt);
          // Aturan konflik: updated_at terbaru menang (DateTime, presisi ms).
          // Saat sama, perubahan lokal yang masih dirty dipertahankan.
          if (remoteMs <= localMs ||
              (remoteMs == localMs && existing.isDirty)) {
            continue;
          }
        }
        await _debts.applyRemote(remote.toCompanion());
      }
      for (final json in payments) {
        final remote = SyncPayment.fromJson(json);
        final existing = await (_db.select(_db.payments)
              ..where((t) => t.id.equals(remote.id)))
            .getSingleOrNull();
        if (existing != null) {
          final localMs = parseTimestampMs(existing.updatedAt);
          final remoteMs = parseTimestampMs(remote.updatedAt);
          if (remoteMs <= localMs ||
              (remoteMs == localMs && existing.isDirty)) {
            continue;
          }
        }
        await _payments.applyRemote(remote.toCompanion());
      }
    });
  }

  @override
  Future<void> saveCursor(String? cursor) => _settings.setSyncCursor(cursor);

  @override
  Future<void> saveLastSuccessAt(String isoUtc) =>
      _settings.setSyncLastSuccessAt(isoUtc);

  @override
  Future<void> saveError({String? code, String? message}) =>
      _settings.setSyncError(code: code, message: message);

  @override
  Future<void> saveBlockedRows(List<SyncBlockedEntry> entries) =>
      _settings.setSyncBlockedRows(
        entries.isEmpty ? null : encodeBlockedRows(entries),
      );

  @override
  Future<String?> getCursor() async => (await _settings.get()).syncCursor;

  @override
  Future<List<SyncBlockedEntry>> getBlockedRows() async =>
      decodeBlockedRows((await _settings.get()).syncBlockedRows);

  @override
  Future<int> countUnsent() async {
    final dirty = await _debts.countDirty() + await _payments.countDirty();
    final blocked = (await getBlockedRows()).length;
    return dirty > blocked ? dirty : blocked;
  }

  @override
  Future<bool> hasPendingPush() async {
    final snapshot = await loadDirtySnapshot();
    return snapshot.debts.isNotEmpty || snapshot.payments.isNotEmpty;
  }

  /// Hard delete seluruh catatan lokal + state akun/sinkron dalam SATU
  /// transaksi. Preferensi pengingat dan template sengaja dipertahankan.
  @override
  Future<void> wipeLocalData() async {
    await _db.transaction(() async {
      await _payments.deleteAll();
      await _debts.deleteAll();
      await _settings.clearLocalAccountState();
    });
  }
}

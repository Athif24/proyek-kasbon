import 'package:timezone/timezone.dart' as tz;

import 'package:kasbon_mobile/core/services/reminder_scheduler.dart';
import 'package:kasbon_mobile/features/sync/data/sync_api.dart';
import 'package:kasbon_mobile/features/sync/data/sync_models.dart';
import 'package:kasbon_mobile/features/sync/data/sync_repository.dart';

SyncDebt fakeDebt({
  String id = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String createdAt = '2026-12-01T00:00:00.000Z',
  String? deletedAt,
  int nominalTotal = 100000,
  String nama = 'Budi',
}) =>
    SyncDebt(
      id: id,
      arah: 'piutang',
      nama: nama,
      nomorWa: '6281234567890',
      nominalTotal: nominalTotal,
      tanggalPinjam: '2026-12-01',
      jatuhTempo: '2026-12-20',
      catatan: null,
      pengingatH3: true,
      pengingatH1: true,
      pengingatH0: true,
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
    );

SyncPayment fakePayment({
  String id = 'p1',
  String debtId = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String createdAt = '2026-12-18T00:00:00.000Z',
  String? deletedAt,
  int nominal = 25000,
}) =>
    SyncPayment(
      id: id,
      debtId: debtId,
      nominal: nominal,
      tanggal: '2026-12-18',
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
    );

Map<String, dynamic> debtJson({
  String id = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String createdAt = '2026-12-01T00:00:00.000Z',
  String? deletedAt,
  String nama = 'Budi',
  int nominalTotal = 100000,
}) =>
    {
      ...fakeDebt(
        id: id,
        updatedAt: updatedAt,
        createdAt: createdAt,
        deletedAt: deletedAt,
        nama: nama,
        nominalTotal: nominalTotal,
      ).toJson(),
    };

Map<String, dynamic> paymentJson({
  String id = 'p1',
  String debtId = 'd1',
  String updatedAt = '2026-12-19T00:00:00.000Z',
  String createdAt = '2026-12-18T00:00:00.000Z',
  String? deletedAt,
}) =>
    {
      ...fakePayment(
        id: id,
        debtId: debtId,
        updatedAt: updatedAt,
        createdAt: createdAt,
        deletedAt: deletedAt,
      ).toJson(),
    };

class PushCall {
  const PushCall({required this.debts, required this.payments});
  final List<SyncDebt> debts;
  final List<SyncPayment> payments;
}

class PullCall {
  const PullCall({required this.cursor, required this.limit});
  final String? cursor;
  final int limit;
}

class FakeReminderScheduler implements ReminderSchedulerApi {
  int rescheduleCount = 0;

  @override
  Future<void> rescheduleDebt(String debtId, {tz.TZDateTime? now}) async {}

  @override
  Future<void> rescheduleAll({tz.TZDateTime? now}) async {
    rescheduleCount++;
  }
}

class FakeSyncApi implements SyncApi {
  FakeSyncApi({
    this.onPush,
    this.onPull,
  });

  List<PushCall> pushCalls = [];
  List<PullCall> pullCalls = [];
  final Future<PushResponse> Function(PushCall call)? onPush;
  final Future<PullResponse> Function(PullCall call)? onPull;

  @override
  Future<PushResponse> push({
    required String idToken,
    required List<SyncDebt> debts,
    required List<SyncPayment> payments,
  }) async {
    final call = PushCall(debts: debts, payments: payments);
    pushCalls.add(call);
    if (onPush != null) return onPush!(call);
    return PushResponse(
      acceptedDebts: [for (final d in debts) d.id],
      acceptedPayments: [for (final p in payments) p.id],
      skipped: const [],
      rejected: const [],
    );
  }

  @override
  Future<PullResponse> pull({
    required String idToken,
    String? cursor,
    int limit = syncPullPageLimit,
  }) async {
    final call = PullCall(cursor: cursor, limit: limit);
    pullCalls.add(call);
    if (onPull != null) return onPull!(call);
    return const PullResponse(
      debts: [],
      payments: [],
      nextCursor: null,
      hasMore: false,
    );
  }
}

class FakeSyncStore implements SyncStore {
  FakeSyncStore({
    List<SyncDebt>? debts,
    List<SyncPayment>? payments,
    this.cursor,
    this.blocked = const [],
    this.onClearDirty,
    this.onApplyPulledRows,
    this.onWipe,
  })  : debts = List<SyncDebt>.from(debts ?? const []),
        payments = List<SyncPayment>.from(payments ?? const []);

  final List<SyncDebt> debts;
  final List<SyncPayment> payments;
  String? cursor;
  String? lastSuccessAt;
  String? errorCode;
  String? errorMessage;
  List<SyncBlockedEntry> blocked;
  final Future<void> Function(String entity, String id, String updatedAt)?
      onClearDirty;
  final Future<void> Function({
    required List<Map<String, dynamic>> debts,
    required List<Map<String, dynamic>> payments,
  })? onApplyPulledRows;
  final Future<void> Function()? onWipe;

  int applyCount = 0;
  int saveCursorCount = 0;
  int wipeCount = 0;
  List<String> eventLog = [];

  void addDebt(SyncDebt debt) => debts.add(debt);
  void addPayment(SyncPayment payment) => payments.add(payment);

  void _updateBlocked(String entity, String id) {
    debts.removeWhere((d) => entity == 'debts' && d.id == id);
    payments.removeWhere((p) => entity == 'payments' && p.id == id);
  }

  @override
  Future<SyncSnapshot> loadDirtySnapshot() async {
    final stillBlocked = <String>{};
    final keptBlocked = <SyncBlockedEntry>[];
    final current = <String, String>{
      for (final d in debts) 'debts:${d.id}': d.updatedAt,
      for (final p in payments) 'payments:${p.id}': p.updatedAt,
    };
    for (final entry in blocked) {
      final key = '${entry.entity}:${entry.id}';
      if (current[key] == entry.updatedAt) {
        keptBlocked.add(entry);
        stillBlocked.add(key);
      }
    }
    blocked = keptBlocked;
    return SyncSnapshot(
      debts: [
        for (final d in debts)
          if (!stillBlocked.contains('debts:${d.id}')) d,
      ],
      payments: [
        for (final p in payments)
          if (!stillBlocked.contains('payments:${p.id}')) p,
      ],
      blocked: keptBlocked,
    );
  }

  @override
  Future<void> clearDirtyIfUnchanged(
    String entity,
    String id,
    String updatedAt,
  ) async {
    eventLog.add('clear:$entity:$id');
    if (onClearDirty != null) {
      await onClearDirty!(entity, id, updatedAt);
      return;
    }
    _updateBlocked(entity, id);
  }

  @override
  Future<void> applyPulledRows({
    required List<Map<String, dynamic>> debts,
    required List<Map<String, dynamic>> payments,
  }) async {
    applyCount++;
    eventLog.add('apply');
    if (onApplyPulledRows != null) {
      await onApplyPulledRows!(debts: debts, payments: payments);
    }
  }

  @override
  Future<void> saveCursor(String? cursor) async {
    saveCursorCount++;
    eventLog.add('cursor:$cursor');
    this.cursor = cursor;
  }

  @override
  Future<void> saveLastSuccessAt(String isoUtc) async {
    lastSuccessAt = isoUtc;
  }

  @override
  Future<void> saveError({String? code, String? message}) async {
    errorCode = code;
    errorMessage = message;
  }

  @override
  Future<void> saveBlockedRows(List<SyncBlockedEntry> entries) async {
    blocked = List<SyncBlockedEntry>.from(entries);
  }

  @override
  Future<String?> getCursor() async => cursor;

  @override
  Future<List<SyncBlockedEntry>> getBlockedRows() async => blocked;

  @override
  Future<int> countUnsent() async {
    final dirty = debts.length + payments.length;
    return dirty > blocked.length ? dirty : blocked.length;
  }

  @override
  Future<bool> hasPendingPush() async {
    final snapshot = await loadDirtySnapshot();
    return snapshot.debts.isNotEmpty || snapshot.payments.isNotEmpty;
  }

  @override
  Future<void> wipeLocalData() async {
    wipeCount++;
    eventLog.add('wipe');
    debts.clear();
    payments.clear();
    blocked = const [];
    cursor = null;
    if (onWipe != null) await onWipe!();
  }
}

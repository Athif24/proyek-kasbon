import 'dart:async';

import 'sync_api.dart';
import 'sync_models.dart';
import 'sync_repository.dart';

/// Orkestrasi satu siklus sinkronisasi: push baris kotor (debts dulu, payments
/// lalu, batch <= 200) -> pull semua halaman -> terapkan satu transaksi -> simpan
/// kursor. Tidak bergantung pada Flutter/UI agar bisa di-unit-test langsung.
class SyncEngine {
  SyncEngine({
    required this.store,
    required this.api,
    required this.getIdToken,
    required this.ensureProfile,
    this.pushBatchLimit = syncPushBatchLimit,
    this.pullPageLimit = syncPullPageLimit,
    this.nowUtc = _defaultNowUtc,
    this.onPullApplied,
  });

  final SyncStore store;
  final SyncApi api;
  final Future<String?> Function() getIdToken;
  /// Dipanggil sekali saat server menjawab 403 BELUM_ADA_PROFIL.
  final Future<bool> Function() ensureProfile;
  final int pushBatchLimit;
  final int pullPageLimit;
  final String Function() nowUtc;
  /// Dipanggil setelah pull diterapkan & kursor disimpan (untuk reschedule
  /// notifikasi / refresh layar).
  final Future<void> Function()? onPullApplied;

  static String _defaultNowUtc() => DateTime.now().toUtc().toIso8601String();

  Future<SyncRunOutcome> run() async {
    final initialToken = await getIdToken();
    if (initialToken == null || initialToken.isEmpty) {
      return await _fail(
        code: 'no_session',
        message: 'Belum ada sesi login.',
        blocked: await store.getBlockedRows(),
      );
    }

    final snapshot = await store.loadDirtySnapshot();
    var blocked = List<SyncBlockedEntry>.from(snapshot.blocked);
    String? errorCode;
    String? errorMessage;
    var pushedDebts = 0;
    var pushedPayments = 0;
    // Debt yang masih belum sampai ke server (dirty atau tertolak). Payment
    // yang ditolak karena induknya belum terkirim tidak boleh dibekukan.
    final unsentDebtIds = <String>{
      for (final d in snapshot.debts) d.id,
      for (final b in snapshot.blocked)
        if (b.entity == 'debts') b.id,
    };

    // Urutan WAJIB: semua debts dulu, lalu semua payments. Karena semua debt
    // mendahului payment dalam list, tiap batch selalu punya debt induk lebih
    // awal atau di batch yang sama.
    final ordered = <Object>[...snapshot.debts, ...snapshot.payments];
    for (var start = 0; start < ordered.length; start += pushBatchLimit) {
      final end = start + pushBatchLimit < ordered.length
          ? start + pushBatchLimit
          : ordered.length;
      final chunk = ordered.sublist(start, end);
      final batchDebts = chunk.whereType<SyncDebt>().toList();
      final batchPayments = chunk.whereType<SyncPayment>().toList();
      final token = await getIdToken();

      PushResponse response;
      try {
        if (token == null || token.isEmpty) {
          throw const SyncTransportException('Sesi login berakhir.');
        }
        response = await api.push(
          idToken: token,
          debts: batchDebts,
          payments: batchPayments,
        );
      } on SyncProfileMissingException {
        final created = await ensureProfile();
        if (!created) {
          return await _fail(
            code: 'BELUM_ADA_PROFIL',
            message: 'Profil belum ada di server.',
            blocked: blocked,
          );
        }
        try {
          final retryToken = await getIdToken();
          response = await api.push(
            idToken: retryToken ?? token ?? initialToken,
            debts: batchDebts,
            payments: batchPayments,
          );
        } catch (e) {
          return await _fail(
            code: _errorCode(e),
            message: _errorMessage(e),
            blocked: blocked,
            pushedDebts: pushedDebts,
            pushedPayments: pushedPayments,
          );
        }
      } catch (e) {
        return await _fail(
          code: _errorCode(e),
          message: _errorMessage(e),
          blocked: blocked,
          pushedDebts: pushedDebts,
          pushedPayments: pushedPayments,
        );
      }

      for (final id in response.acceptedDebts) {
        final updatedAt = _updatedAt('debts', id, batchDebts, batchPayments);
        if (updatedAt == null) continue;
        // Bersihkan isDirty HANYA bila baris lokal tidak berubah saat dikirim.
        await store.clearDirtyIfUnchanged('debts', id, updatedAt);
        unsentDebtIds.remove(id);
        pushedDebts++;
      }
      for (final id in response.acceptedPayments) {
        final updatedAt = _updatedAt('payments', id, batchDebts, batchPayments);
        if (updatedAt == null) continue;
        await store.clearDirtyIfUnchanged('payments', id, updatedAt);
        pushedPayments++;
      }

      // not_newer = server sudah punya versi sama/lebih baru; aman dibersihkan
      // bila lokal tidak berubah sejak snapshot (pull akan mengambil versi server).
      for (final item in response.skipped) {
        if (item.reason != 'not_newer') continue;
        final updatedAt = _updatedAt(
          item.entity,
          item.id,
          batchDebts,
          batchPayments,
        );
        if (updatedAt != null && item.id != null) {
          await store.clearDirtyIfUnchanged(item.entity, item.id!, updatedAt);
          if (item.entity == 'debts') unsentDebtIds.remove(item.id!);
        }
      }

      // not_allowed & rejected: data lokal TETAP ADA, diingat berdasarkan
      // (entity, id, updated_at) agar tidak dikirim ulang terus, dicoba lagi
      // bila baris berubah, ditampilkan di status, dan dihitung sbg belum terkirim.
      final problemRows = <PushRowResult>[
        ...response.skipped.where((e) => e.reason == 'not_allowed'),
        ...response.rejected,
      ];
      for (final item in problemRows) {
        final reason = item.reason ?? 'rejected';
        // timestamp_in_future: tampilkan pesan jam HP, TAPI jangan bekukan
        // baris & jangan hentikan batch lain; dicoba lagi pada sinkron berikutnya.
        if (reason == 'timestamp_in_future') {
          errorCode = 'timestamp_in_future';
          errorMessage = syncTimestampInFutureMessage;
          continue;
        }
        if (reason == 'not_allowed' && item.entity == 'payments') {
          final payment = _paymentById(item.id, batchPayments);
          if (payment != null && unsentDebtIds.contains(payment.debtId)) {
            // Induk debt belum sampai ke server; biarkan payment tetap dirty
            // agar dicoba lagi nanti, tanpa masuk daftar blokir.
            continue;
          }
        }
        errorCode ??= 'partial_rejected';
        errorMessage ??= 'Sebagian catatan ditolak server.';
        final updatedAt = _updatedAt(
          item.entity,
          item.id,
          batchDebts,
          batchPayments,
        );
        if (updatedAt == null || item.id == null) continue;
        blocked = _upsertBlocked(
          blocked,
          SyncBlockedEntry(
            entity: item.entity,
            id: item.id!,
            updatedAt: updatedAt,
            reason: reason,
          ),
        );
      }
      await store.saveBlockedRows(blocked);
    }

    // Pull: kumpulkan SEMUA halaman dulu sebelum menyentuh DB/kursor.
    final pulledDebts = <Map<String, dynamic>>[];
    final pulledPayments = <Map<String, dynamic>>[];
    var cursor = await store.getCursor();
    var nextCursor = cursor;
    var hasMore = true;
    var pages = 0;
    while (hasMore && pages < 1000) {
      pages++;
      final token = await getIdToken();
      PullResponse page;
      try {
        if (token == null || token.isEmpty) {
          throw const SyncTransportException('Sesi login berakhir.');
        }
        page = await api.pull(
          idToken: token,
          cursor: cursor,
          limit: pullPageLimit,
        );
      } on SyncProfileMissingException {
        final created = await ensureProfile();
        if (!created) {
          return await _fail(
            code: 'BELUM_ADA_PROFIL',
            message: 'Profil belum ada di server.',
            blocked: blocked,
            errorCode: errorCode,
            errorMessage: errorMessage,
            pushedDebts: pushedDebts,
            pushedPayments: pushedPayments,
          );
        }
        // Ulangi sekali setelah profil dibuat; kegagalan kedua tidak diulang.
        try {
          final retryToken = await getIdToken();
          page = await api.pull(
            idToken: retryToken ?? token ?? initialToken,
            cursor: cursor,
            limit: pullPageLimit,
          );
        } catch (e) {
          return await _fail(
            code: _errorCode(e),
            message: _errorMessage(e),
            blocked: blocked,
            errorCode: errorCode,
            errorMessage: errorMessage,
            pushedDebts: pushedDebts,
            pushedPayments: pushedPayments,
          );
        }
      } catch (e) {
        return await _fail(
          code: _errorCode(e),
          message: _errorMessage(e),
          blocked: blocked,
          errorCode: errorCode,
          errorMessage: errorMessage,
          pushedDebts: pushedDebts,
          pushedPayments: pushedPayments,
        );
      }
      pulledDebts.addAll(page.debts);
      pulledPayments.addAll(page.payments);
      final previousCursor = cursor;
      final pageCursor = page.nextCursor ?? cursor;
      nextCursor = pageCursor;
      cursor = pageCursor;
      hasMore = page.hasMore &&
          (page.debts.isNotEmpty ||
              page.payments.isNotEmpty ||
              pageCursor != previousCursor);
    }

    // Terapkan SATU transaksi (debts lalu payments), BARU simpan kursor.
    try {
      if (pulledDebts.isNotEmpty || pulledPayments.isNotEmpty) {
        await store.applyPulledRows(
          debts: pulledDebts,
          payments: pulledPayments,
        );
      }
      await store.saveCursor(nextCursor);
    } catch (e) {
      return await _fail(
        code: 'apply_failed',
        message: 'Gagal menyimpan data dari server.',
        blocked: blocked,
        errorCode: errorCode,
        errorMessage: errorMessage,
        pushedDebts: pushedDebts,
        pushedPayments: pushedPayments,
      );
    }

    await store.saveLastSuccessAt(nowUtc());
    if (errorCode != null) {
      await store.saveError(code: errorCode, message: errorMessage);
    } else {
      await store.saveError();
    }
    if (onPullApplied != null) {
      try {
        await onPullApplied!();
      } catch (_) {
        // Reschedule/refresh tidak boleh menggagalkan hasil sinkron.
      }
    }

    final unsent = await store.countUnsent();
    return SyncRunOutcome(
      ok: true,
      hasUnsent: unsent > 0,
      pendingCount: unsent,
      blockedCount: blocked.length,
      errorCode: errorCode,
      errorMessage: errorMessage,
      pushedDebts: pushedDebts,
      pushedPayments: pushedPayments,
      pulledDebts: pulledDebts.length,
      pulledPayments: pulledPayments.length,
    );
  }

  Future<SyncRunOutcome> _fail({
    required String code,
    required String message,
    required List<SyncBlockedEntry> blocked,
    String? errorCode,
    String? errorMessage,
    int pushedDebts = 0,
    int pushedPayments = 0,
  }) async {
    final finalCode = errorCode ?? code;
    final finalMessage = errorMessage ?? message;
    await store.saveError(code: finalCode, message: finalMessage);
    final unsent = await store.countUnsent();
    return SyncRunOutcome(
      ok: false,
      hasUnsent: unsent > 0 || blocked.isNotEmpty,
      pendingCount: unsent,
      blockedCount: blocked.length,
      errorCode: finalCode,
      errorMessage: finalMessage,
      pushedDebts: pushedDebts,
      pushedPayments: pushedPayments,
    );
  }

  static String? _updatedAt(
    String entity,
    String? id,
    List<SyncDebt> debts,
    List<SyncPayment> payments,
  ) {
    if (id == null) return null;
    if (entity == 'debts') {
      for (final d in debts) {
        if (d.id == id) return d.updatedAt;
      }
    } else {
      for (final p in payments) {
        if (p.id == id) return p.updatedAt;
      }
    }
    return null;
  }

  static SyncPayment? _paymentById(String? id, List<SyncPayment> payments) {
    if (id == null) return null;
    for (final p in payments) {
      if (p.id == id) return p;
    }
    return null;
  }

  static List<SyncBlockedEntry> _upsertBlocked(
    List<SyncBlockedEntry> current,
    SyncBlockedEntry entry,
  ) {
    final result = [
      for (final item in current)
        if (!(item.entity == entry.entity && item.id == entry.id)) item,
    ];
    result.add(entry);
    return result;
  }

  static String _errorCode(Object error) => error is SyncHttpException
      ? (error.code ?? 'http_${error.statusCode}')
      : error is SyncProfileMissingException
          ? 'BELUM_ADA_PROFIL'
          : 'network';

  static String _errorMessage(Object error) => error is SyncTransportException
      ? error.message
      : error is SyncHttpException
          ? error.message
          : error is SyncProfileMissingException
              ? 'Profil belum ada di server.'
              : 'Tidak bisa terhubung ke server.';
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/data/settings_repository.dart';
import '../../auth/data/auth_api.dart';
import '../../auth/data/profile_sync_service.dart';
import '../../auth/providers/auth_gate_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/sync_api.dart';
import '../data/sync_models.dart';
import '../data/sync_repository.dart';
import '../data/sync_service.dart';

class SyncUiState {
  const SyncUiState({
    this.isSyncing = false,
    this.lastSyncAt,
    this.errorCode,
    this.errorMessage,
    this.pendingCount = 0,
    this.blockedCount = 0,
  });

  final bool isSyncing;
  final String? lastSyncAt;
  final String? errorCode;
  final String? errorMessage;
  final int pendingCount;
  final int blockedCount;

  SyncUiState copyWith({
    bool? isSyncing,
    Object? lastSyncAt = _sentinel,
    Object? errorCode = _sentinel,
    Object? errorMessage = _sentinel,
    int? pendingCount,
    int? blockedCount,
  }) =>
      SyncUiState(
        isSyncing: isSyncing ?? this.isSyncing,
        lastSyncAt: lastSyncAt == _sentinel
            ? this.lastSyncAt
            : lastSyncAt as String?,
        errorCode:
            errorCode == _sentinel ? this.errorCode : errorCode as String?,
        errorMessage: errorMessage == _sentinel
            ? this.errorMessage
            : errorMessage as String?,
        pendingCount: pendingCount ?? this.pendingCount,
        blockedCount: blockedCount ?? this.blockedCount,
      );

  String get statusLabel {
    if (isSyncing) return 'Menyinkronkan...';
    if (errorCode != null || blockedCount > 0) return 'Gagal';
    if (pendingCount > 0) return 'Menunggu ($pendingCount)';
    if (lastSyncAt != null) {
      final parsed = DateTime.tryParse(lastSyncAt!)?.toLocal();
      if (parsed != null) {
        final hh = parsed.hour.toString().padLeft(2, '0');
        final mm = parsed.minute.toString().padLeft(2, '0');
        return 'Tersinkron $hh:$mm';
      }
    }
    return 'Menunggu (0)';
  }
}

const Object _sentinel = Object();

/// Aturan Keluar: peringatan muncul bila sinkron gagal ATAU masih ada catatan
/// belum terkirim (termasuk baris yang ditolak server).
bool logoutNeedsWarning(SyncRunOutcome outcome) =>
    !outcome.ok || outcome.hasUnsent;

/// Pesan penjelasan di sheet Sinkronisasi bila masih ada baris terblokir.
/// Tetap ditampilkan walaupun siklus terakhir tidak punya error baru.
String? syncBlockedMessage(SyncUiState state) => state.blockedCount > 0
    ? '${state.pendingCount} catatan menunggu, ${state.blockedCount} ditolak server. Ubah catatan untuk mencoba lagi.'
    : null;

class SyncController extends StateNotifier<SyncUiState> {
  SyncController({
    required this.engine,
    required this.store,
    required this.settings,
    required this.isOwnerAllowed,
    this.debounceDuration = const Duration(seconds: 3),
  }) : super(const SyncUiState()) {
    unawaited(_refreshStatus());
  }

  final SyncEngine engine;
  final SyncStore store;
  final SettingsRepository settings;
  final bool Function() isOwnerAllowed;
  final Duration debounceDuration;

  Timer? _debounce;
  Future<SyncRunOutcome>? _activeRun;
  bool _paused = false;

  bool get isPaused => _paused;

  Future<void> _refreshStatus() async {
    try {
      final current = await settings.get();
      final pending = await store.countUnsent();
      final blocked = (await store.getBlockedRows()).length;
      if (mounted) {
        state = state.copyWith(
          lastSyncAt: current.syncLastSuccessAt,
          errorCode: current.syncLastErrorCode,
          errorMessage: current.syncLastErrorMessage,
          pendingCount: pending,
          blockedCount: blocked,
        );
      }
    } catch (_) {
      // Status tampilan best-effort.
    }
  }

  /// Dipanggil dari pemantauan tableUpdates Drift. Hanya menjadwalkan bila ada
  /// baris kotor yang perlu dikirim (bukan sekadar baris tertolak yang sama).
  void scheduleOnDataChange() {
    if (_paused || !isOwnerAllowed()) return;
    _debounce?.cancel();
    _debounce = Timer(debounceDuration, () {
      unawaited(() async {
        if (_paused || !isOwnerAllowed()) return;
        if (!await store.hasPendingPush()) return;
        await triggerNow();
      }());
    });
  }

  /// Pemicu login / app dibuka / kembali aktif / tombol manual.
  Future<SyncRunOutcome> triggerNow() => _execute(ignorePause: false);

  /// Hentikan pemicu berjalan & tunggu sinkron yang sedang aktif selesai.
  /// Dipakai sebelum Keluar maupun sebelum pemulihan cadangan.
  Future<void> pauseAndAwaitActiveRun() async {
    _paused = true;
    _debounce?.cancel();
    await awaitActiveRun();
  }

  Future<void> prepareForLogout() => pauseAndAwaitActiveRun();

  /// Segarkan ringkasan status dari settings & store (mis. setelah pemulihan).
  Future<void> refreshStatus() => _refreshStatus();

  /// Dipanggil saat POST /auth/profile berjalan di luar engine sinkron.
  /// Selama pengiriman, status tampil "Menyinkronkan..." (bukan "Gagal" lama).
  void setProfileSyncing(bool sending) {
    if (!mounted) return;
    if (sending) {
      state = state.copyWith(isSyncing: true);
    } else if (_activeRun == null) {
      state = state.copyWith(isSyncing: false);
    }
  }

  /// Setelah profil selesai dikirim: segarkan status lalu jalankan satu siklus
  /// sinkron agar status akhir benar-benar mencerminkan data di server.
  Future<void> onProfileSyncFinished() async {
    if (_activeRun == null) await _refreshStatus();
    await triggerNow();
  }

  /// Dipanggil setelah signOut berhasil: aktifkan pemicu lagi dan kosongkan
  /// status tampilan agar login ulang tanpa restart langsung bisa sinkron.
  void resetAfterSignOut() {
    _paused = false;
    _debounce?.cancel();
    if (mounted) state = const SyncUiState();
  }

  Future<void> awaitActiveRun() async {
    final active = _activeRun;
    if (active == null) return;
    try {
      await active;
    } catch (_) {
      // _execute sudah menangani error; ini hanya untuk menunggu.
    }
  }

  /// Sinkron terakhir saat Keluar. Pemicu tetap dihentikan; hanya satu run ini
  /// yang boleh berjalan setelah run aktif selesai.
  Future<SyncRunOutcome> runFinalSync() => _execute(ignorePause: true);

  /// Dipanggil bila pengguna membatalkan Keluar.
  void resumeTriggers() => _paused = false;

  Future<SyncRunOutcome> _execute({required bool ignorePause}) async {
    if (!ignorePause && (_paused || !isOwnerAllowed())) {
      return const SyncRunOutcome(
        ok: false,
        hasUnsent: false,
        pendingCount: 0,
        blockedCount: 0,
        errorCode: 'paused',
      );
    }
    final active = _activeRun;
    if (active != null) return active;

    if (mounted) state = state.copyWith(isSyncing: true);
    final future = _runAndRefresh();
    _activeRun = future;
    try {
      return await future;
    } finally {
      _activeRun = null;
      // Termasuk bila _runAndRefresh / _refreshStatus melempar error.
      if (mounted) state = state.copyWith(isSyncing: false);
    }
  }

  Future<SyncRunOutcome> _runAndRefresh() async {
    SyncRunOutcome outcome;
    try {
      outcome = await engine.run();
    } catch (e) {
      outcome = SyncRunOutcome(
        ok: false,
        hasUnsent: true,
        pendingCount: await store.countUnsent(),
        blockedCount: (await store.getBlockedRows()).length,
        errorCode: 'unexpected',
        errorMessage: 'Tidak bisa terhubung ke server.',
      );
    }
    await _refreshStatus();
    if (outcome.ok && !_paused && await store.hasPendingPush()) {
      // Masih ada perubahan baru yang masuk saat sinkron berjalan.
      scheduleOnDataChange();
    }
    return outcome;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

/// Pastikan profil akun yang sedang login ada di server sebelum sinkron.
/// Menunggu proses register bila sedang berjalan agar pending & displayName
/// tersimpan lebih dulu; sukses hanya bila profileSyncUid sama dengan uid login.
Future<bool> ensureCurrentUserProfile({
  required AuthApi auth,
  required ProfileSyncService profileSync,
  required SettingsRepository settings,
  Future<bool>? registrationInFlight,
}) async {
  try {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return false;
    if (registrationInFlight != null && !await registrationInFlight) {
      return false;
    }
    await profileSync.syncIfNeeded();
    final current = await settings.get();
    return current.profileSyncUid == uid;
  } catch (_) {
    return false;
  }
}

final syncStoreProvider = Provider<SyncStore>((ref) {
  return DriftSyncStore(
    ref.watch(databaseProvider),
    ref.watch(settingsRepositoryProvider),
  );
});

final syncApiProvider = Provider<SyncApi>((ref) => HttpSyncApi());

final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    store: ref.watch(syncStoreProvider),
    api: ref.watch(syncApiProvider),
    getIdToken: () => ref.read(authApiProvider).getIdToken(),
    ensureProfile: () => ensureCurrentUserProfile(
      auth: ref.read(authApiProvider),
      profileSync: ref.read(profileSyncServiceProvider),
      settings: ref.read(settingsRepositoryProvider),
      registrationInFlight:
          ref.read(authControllerProvider.notifier).registrationInFlight,
    ),
    onPullApplied: () async {
      await ref.read(reminderSchedulerProvider).rescheduleAll();
      // Semua layar yang memantau perubahan tabel ikut refresh.
      ref.invalidate(databaseChangeTickProvider);
    },
  );
});

/// Gate/auth baru dibaca bila Firebase sudah siap; mencegah akses FirebaseAuth
/// saat widget test berjalan tanpa initializeApp().
bool _isOwnerAllowed(Ref ref) {
  try {
    return ref.read(authGateProvider).state.isOwnerAllowed;
  } catch (_) {
    return false;
  }
}

/// Sama seperti gate/auth: FirebaseAuth hanya dibaca bila sudah di-initialize.
ProfileSyncService? _profileSyncIfAvailable(Ref ref) {
  try {
    return ref.read(profileSyncServiceProvider);
  } catch (_) {
    return null;
  }
}

final syncControllerProvider =
    StateNotifierProvider<SyncController, SyncUiState>((ref) {
  final controller = SyncController(
    engine: ref.watch(syncEngineProvider),
    store: ref.watch(syncStoreProvider),
    settings: ref.watch(settingsRepositoryProvider),
    isOwnerAllowed: () => _isOwnerAllowed(ref),
  );
  final profileSync = _profileSyncIfAvailable(ref);
  if (profileSync != null) {
    void onSendingProfileChanged() {
      controller.setProfileSyncing(profileSync.isSendingProfile.value);
      if (!profileSync.isSendingProfile.value) {
        unawaited(controller.onProfileSyncFinished().catchError((_) {}));
      }
    }
    profileSync.isSendingProfile.addListener(onSendingProfileChanged);
    if (profileSync.isSendingProfile.value) {
      controller.setProfileSyncing(true);
    }
    ref.onDispose(
      () => profileSync.isSendingProfile.removeListener(onSendingProfileChanged),
    );
  }
  return controller;
});

/// Dipasang di root aplikasi agar pemantauan tableUpdates aktif sepanjang app.
final dataChangeSyncTriggerProvider = Provider<void>((ref) {
  ref.watch(databaseChangeTickProvider);
  if (!_isOwnerAllowed(ref)) return;
  ref.read(syncControllerProvider.notifier).scheduleOnDataChange();
});

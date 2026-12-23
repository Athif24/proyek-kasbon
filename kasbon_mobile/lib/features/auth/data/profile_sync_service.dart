import 'package:flutter/foundation.dart';

import '../../../core/settings/data/settings_repository.dart';
import '../validators/auth_validators.dart';
import 'auth_api.dart';
import 'profile_sync_api.dart';

/// Mengirim profil ke server dengan aturan:
/// - simpan pending dulu (nama+nomor_wa) sebelum mencoba kirim
/// - tidak melempar error ke UI pemanggil; gagal/offline => pending tetap ada
/// - sukses => tandai profile_sync_uid dan hapus pending
class ProfileSyncService {
  ProfileSyncService({
    required AuthApi auth,
    required SettingsRepository settings,
    required ProfileSyncApi api,
  }) : _auth = auth,
       _settings = settings,
       _api = api;

  final AuthApi _auth;
  final SettingsRepository _settings;
  final ProfileSyncApi _api;

  /// Single-flight: panggilan bersamaan menunggu satu pengiriman yang sedang
  /// berjalan, sehingga tidak ada POST profil ganda (mis. register + sinkron).
  Future<void>? _activeProfileSync;

  /// True saat POST /auth/profile sedang berjalan, agar UI sinkronisasi
  /// menampilkan "Menyinkronkan..." alih-alih error lama "Gagal".
  final ValueNotifier<bool> isSendingProfile = ValueNotifier<bool>(false);

  /// Simpan pending profil saja (tanpa mengirim). Dipakai agar data aman
  /// tersimpan sebelum langkah yang bisa gagal (mis. updateDisplayName).
  Future<void> savePendingProfile({required String nama, String? nomorWa}) async {
    final normalizedWa = AuthValidators.normalizeOptionalNomorWa(nomorWa);
    final safeNama = AuthValidators.namaUntukProfil(displayName: nama, email: null);
    await _settings.setPendingProfile(nama: safeNama, nomorWa: normalizedWa);
  }

  Future<void> syncCurrentUserProfile({
    String? namaOverride,
    String? nomorWa,
  }) {
    final active = _activeProfileSync;
    if (active != null) return active;
    final run = _sendCurrentUserProfile(
      namaOverride: namaOverride,
      nomorWa: nomorWa,
    );
    _activeProfileSync = run;
    return run.whenComplete(() {
      if (identical(_activeProfileSync, run)) _activeProfileSync = null;
    });
  }

  Future<void> _sendCurrentUserProfile({
    String? namaOverride,
    String? nomorWa,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final nama = AuthValidators.namaUntukProfil(
      displayName: namaOverride ?? user.displayName,
      email: user.email,
    );
    final normalizedWa = AuthValidators.normalizeOptionalNomorWa(nomorWa);

    // Simpan pending SEBELUM mencoba kirim.
    await _settings.setPendingProfile(nama: nama, nomorWa: normalizedWa);

    final token = await _auth.getIdToken();
    if (token == null || token.isEmpty) return;

    isSendingProfile.value = true;
    try {
      final result = await _api.syncProfile(
        idToken: token,
        nama: nama,
        nomorWa: normalizedWa,
      );
      if (result.ok) {
        await _settings.setProfileSyncUid(user.uid);
        await _settings.clearPendingProfile();
        // Profil sudah ada di server: hapus error lama yang disebabkan oleh
        // BELUM_ADA_PROFIL agar status tidak lagi tertinggal di "Gagal".
        // Error lain tidak dihapus; status final ditentukan siklus sinkron.
        final current = await _settings.get();
        if (current.syncLastErrorCode == 'BELUM_ADA_PROFIL') {
          await _settings.setSyncError();
        }
      }
      // gagal/offline: pending tetap tersimpan, coba lagi nanti.
    } finally {
      isSendingProfile.value = false;
    }
  }

  /// Dipakai saat app dibuka / setelah login: kirim kalau belum tercatat sukses
  /// untuk uid ini atau ada pending.
  Future<void> syncIfNeeded() async {
    final user = _auth.currentUser;
    if (user == null) return;
    final settings = await _settings.get();
    final needsSync =
        settings.profileSyncUid != user.uid ||
        settings.pendingProfileNama != null ||
        (settings.pendingProfileNomorWa != null &&
            settings.pendingProfileNomorWa!.isNotEmpty);
    if (!needsSync) return;

    final nama =
        settings.pendingProfileNama ??
        AuthValidators.namaUntukProfil(
          displayName: user.displayName,
          email: user.email,
        );
    final nomorWa = settings.pendingProfileNomorWa;
    await syncCurrentUserProfile(namaOverride: nama, nomorWa: nomorWa);
  }
}

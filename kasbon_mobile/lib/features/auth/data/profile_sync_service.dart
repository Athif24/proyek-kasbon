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

    final result = await _api.syncProfile(
      idToken: token,
      nama: nama,
      nomorWa: normalizedWa,
    );
    if (result.ok) {
      await _settings.setProfileSyncUid(user.uid);
      await _settings.clearPendingProfile();
    }
    // gagal/offline: pending tetap tersimpan, coba lagi nanti.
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

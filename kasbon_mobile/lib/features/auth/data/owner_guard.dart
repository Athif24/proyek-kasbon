import '../../../core/settings/data/settings_repository.dart';
import 'auth_api.dart';

enum OwnerCheckResult { ok, claimed, mismatch }

class OwnerGuardResult {
  const OwnerGuardResult(this.result, {this.ownerUid});
  final OwnerCheckResult result;
  final String? ownerUid;
}

class OwnerGuard {
  OwnerGuard(this._settings);
  final SettingsRepository _settings;

  /// Cek kepemilikan data lokal. Tidak menghapus data.
  /// - belum ada owner -> klaim uid ini (login pertama) => claimed
  /// - sama => ok
  /// - beda => mismatch
  Future<OwnerGuardResult> checkAndClaim({
    required String uid,
    String? email,
  }) async {
    final current = await _settings.get();
    final ownerUid = current.ownerUid;
    if (ownerUid == null || ownerUid.isEmpty) {
      await _settings.setOwnerUid(uid);
      await _settings.setOwnerEmail(email);
      return OwnerGuardResult(OwnerCheckResult.claimed, ownerUid: uid);
    }
    if (ownerUid == uid) {
      // sinkronkan email cache lokal jika berubah (bukan data profil server)
      await _settings.setOwnerEmail(email);
      return OwnerGuardResult(OwnerCheckResult.ok, ownerUid: ownerUid);
    }
    return OwnerGuardResult(OwnerCheckResult.mismatch, ownerUid: ownerUid);
  }

  Future<String?> currentOwnerUid() async {
    final current = await _settings.get();
    return current.ownerUid;
  }
}

class SessionGate {
  SessionGate({required AuthApi auth, required OwnerGuard ownerGuard})
    : _auth = auth,
      _ownerGuard = ownerGuard;

  final AuthApi _auth;
  final OwnerGuard _ownerGuard;

  /// Dipanggil setelah sign-in/register BERHASIL di Firebase.
  /// Mengembalikan null jika boleh masuk; atau pesan error jika uid beda
  /// (dan sudah signOut).
  Future<String?> ensureOwnerOrSignOut() async {
    final user = _auth.currentUser;
    if (user == null) return 'Sesi login tidak ditemukan.';
    final res = await _ownerGuard.checkAndClaim(
      uid: user.uid,
      email: user.email,
    );
    if (res.result == OwnerCheckResult.mismatch) {
      await _auth.signOut();
      return 'Data di HP ini milik akun lain. Masuk dengan akun sebelumnya.';
    }
    return null;
  }

  /// Untuk cek saat app dibuka ulang: user Firebase ada tapi owner beda.
  Future<bool> isCurrentUserAllowed() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final owner = await _ownerGuard.currentOwnerUid();
    if (owner == null || owner.isEmpty) {
      // Belum ada owner tercatat tapi ada user firebase (kasus edge) -> klaim.
      await _ownerGuard.checkAndClaim(uid: user.uid, email: user.email);
      return true;
    }
    return owner == user.uid;
  }

  Future<void> signOutIfMismatch() async {
    final allowed = await isCurrentUserAllowed();
    if (!allowed && _auth.currentUser != null) {
      await _auth.signOut();
    }
  }
}

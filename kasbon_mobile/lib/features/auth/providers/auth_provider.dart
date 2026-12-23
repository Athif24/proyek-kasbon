import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/service_providers.dart';
import '../data/auth_api.dart';
import '../data/auth_error_mapper.dart';
import '../data/owner_guard.dart';
import '../data/profile_sync_api.dart';
import '../data/profile_sync_service.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authApiProvider = Provider<AuthApi>((ref) {
  return FirebaseAuthApi(ref.watch(firebaseAuthProvider));
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authApiProvider).authStateChanges();
});

final ownerGuardProvider = Provider<OwnerGuard>((ref) {
  return OwnerGuard(ref.watch(settingsRepositoryProvider));
});

final sessionGateProvider = Provider<SessionGate>((ref) {
  return SessionGate(
    auth: ref.watch(authApiProvider),
    ownerGuard: ref.watch(ownerGuardProvider),
  );
});

final profileSyncApiProvider = Provider<ProfileSyncApi>((ref) {
  return ProfileSyncApi();
});

final profileSyncServiceProvider = Provider<ProfileSyncService>((ref) {
  return ProfileSyncService(
    auth: ref.watch(authApiProvider),
    settings: ref.watch(settingsRepositoryProvider),
    api: ref.watch(profileSyncApiProvider),
  );
});

/// null = belum ada error. String = pesan untuk ditampilkan.
class AuthActionState {
  const AuthActionState({this.loading = false, this.error, this.info});
  final bool loading;
  final String? error;
  final String? info;
  AuthActionState copyWith({bool? loading, String? error, String? info}) =>
      AuthActionState(
        loading: loading ?? this.loading,
        error: error,
        info: info,
      );
}

class AuthController extends StateNotifier<AuthActionState> {
  AuthController(this.ref) : super(const AuthActionState());
  final Ref ref;

  /// Proses register yang sedang berjalan, agar sinkronisasi bisa menunggu
  /// sampai pending & displayName tersimpan sebelum mengirim profil ke server.
  Future<bool>? _registrationInFlight;
  Future<bool>? get registrationInFlight => _registrationInFlight;

  Future<bool> signIn({required String email, required String password}) async {
    state = const AuthActionState(loading: true);
    try {
      final auth = ref.read(authApiProvider);
      await auth.signInWithEmailPassword(
        email: email.trim(),
        password: password,
      );
      final gate = ref.read(sessionGateProvider);
      final err = await gate.ensureOwnerOrSignOut();
      if (err != null) {
        state = AuthActionState(error: err);
        return false;
      }
      // Jangan blokir: sinkron profil best-effort (pending disimpan di service).
      unawaited(
        ref.read(profileSyncServiceProvider).syncIfNeeded().catchError((_) {}),
      );
      state = const AuthActionState();
      return true;
    } catch (e) {
      state = AuthActionState(error: AuthErrorMapper.message(e));
      return false;
    }
  }

  /// Register: buat akun -> simpan pending -> updateDisplayName -> (pastikan owner) -> kirim profil.
  /// Profile POST HANYA setelah updateDisplayName selesai (tidak dipicu authState).
  Future<bool> register({
    required String nama,
    required String email,
    required String password,
    String? nomorWa,
  }) async {
    final registration = _register(
      nama: nama,
      email: email,
      password: password,
      nomorWa: nomorWa,
    );
    _registrationInFlight = registration;
    try {
      return await registration;
    } finally {
      if (identical(_registrationInFlight, registration)) {
        _registrationInFlight = null;
      }
    }
  }

  Future<bool> _register({
    required String nama,
    required String email,
    required String password,
    String? nomorWa,
  }) async {
    state = const AuthActionState(loading: true);
    try {
      final auth = ref.read(authApiProvider);
      await auth.createUserWithEmailPassword(
        email: email.trim(),
        password: password,
      );
      // Simpan pending SEGERA setelah akun dibuat (sebelum updateDisplayName),
      // agar jika updateDisplayName gagal, pengiriman berikutnya tetap punya data.
      await ref
          .read(profileSyncServiceProvider)
          .savePendingProfile(nama: nama.trim(), nomorWa: nomorWa);
      // WAJIB: set displayName dulu sebelum POST profil.
      await auth.updateDisplayName(nama.trim());
      final gate = ref.read(sessionGateProvider);
      final err = await gate.ensureOwnerOrSignOut();
      if (err != null) {
        state = AuthActionState(error: err);
        return false;
      }
      // Kirim profil di latar (setelah displayName). Gagal/offline tidak blokir.
      unawaited(
        ref
            .read(profileSyncServiceProvider)
            .syncCurrentUserProfile(namaOverride: nama.trim(), nomorWa: nomorWa)
            .catchError((_) {}),
      );
      state = const AuthActionState();
      return true;
    } catch (e) {
      state = AuthActionState(error: AuthErrorMapper.message(e));
      return false;
    }
  }

  Future<bool> sendReset(String email) async {
    state = const AuthActionState(loading: true);
    try {
      await ref.read(authApiProvider).sendPasswordResetEmail(email.trim());
      state = const AuthActionState();
      return true;
    } catch (e) {
      state = AuthActionState(error: AuthErrorMapper.message(e));
      return false;
    }
  }

  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    state = const AuthActionState(loading: true);
    try {
      final auth = ref.read(authApiProvider);
      await auth.reauthenticate(oldPassword);
      await auth.updatePassword(newPassword);
      state = const AuthActionState();
      return true;
    } catch (e) {
      state = AuthActionState(error: AuthErrorMapper.message(e));
      return false;
    }
  }

  Future<void> signOut() async {
    await ref.read(authApiProvider).signOut();
    state = const AuthActionState();
  }

  void clearError() {
    if (state.error != null || state.info != null) {
      state = AuthActionState(loading: state.loading);
    }
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthActionState>((ref) {
      return AuthController(ref);
    });

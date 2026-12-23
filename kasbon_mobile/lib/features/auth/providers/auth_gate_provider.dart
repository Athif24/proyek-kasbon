import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/service_providers.dart';
import 'auth_provider.dart';

class AuthGateState {
  const AuthGateState({
    required this.initialized,
    required this.user,
    required this.ownerUid,
    this.blockedMessage,
  });

  final bool initialized;
  final User? user;
  final String? ownerUid;
  final String? blockedMessage;

  bool get isOwnerAllowed =>
      user != null && ownerUid != null && ownerUid == user!.uid;

  bool get isLoggedOut => user == null;

  AuthGateState copyWith({
    bool? initialized,
    Object? user = _sentinel,
    Object? ownerUid = _sentinel,
    Object? blockedMessage = _sentinel,
  }) {
    return AuthGateState(
      initialized: initialized ?? this.initialized,
      user: user == _sentinel ? this.user : user as User?,
      ownerUid: ownerUid == _sentinel ? this.ownerUid : ownerUid as String?,
      blockedMessage: blockedMessage == _sentinel
          ? this.blockedMessage
          : blockedMessage as String?,
    );
  }
}

const Object _sentinel = Object();

class AuthGateNotifier extends ChangeNotifier {
  AuthGateNotifier(this._ref) {
    _sub = _ref.read(authApiProvider).authStateChanges().listen(_onAuthChanged);
  }

  final Ref _ref;
  StreamSubscription<User?>? _sub;

  AuthGateState _state = const AuthGateState(
    initialized: false,
    user: null,
    ownerUid: null,
  );
  AuthGateState get state => _state;

  Future<void> initialize() async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).get();
      final user = _ref.read(authApiProvider).currentUser;
      await _resolve(user: user, ownerUid: settings.ownerUid);
    } catch (_) {
      // Jika init gagal, tetap tandai initialized agar guard tidak menggantung.
      _state = _state.copyWith(initialized: true);
      notifyListeners();
    }
  }

  Future<void> _onAuthChanged(User? user) async {
    try {
      final settings = await _ref.read(settingsRepositoryProvider).get();
      await _resolve(user: user, ownerUid: settings.ownerUid);
    } catch (_) {
      // jangan crash listener
    }
  }

  Future<void> _resolve({
    required User? user,
    required String? ownerUid,
  }) async {
    String? blocked;
    if (user == null) {
      _state = AuthGateState(
        initialized: true,
        user: null,
        ownerUid: ownerUid,
        blockedMessage: _state.blockedMessage,
      );
      notifyListeners();
      return;
    }

    // Belum ada owner tercatat -> klaim (login pertama / edge case).
    if (ownerUid == null || ownerUid.isEmpty) {
      await _ref
          .read(ownerGuardProvider)
          .checkAndClaim(uid: user.uid, email: user.email);
      _state = AuthGateState(
        initialized: true,
        user: user,
        ownerUid: user.uid,
        blockedMessage: _state.blockedMessage,
      );
      notifyListeners();
      return;
    }

    // Owner beda -> jangan dianggap masuk.
    if (ownerUid != user.uid) {
      blocked = 'Data di HP ini milik akun lain. Masuk dengan akun sebelumnya.';
      _state = AuthGateState(
        initialized: true,
        user: null,
        ownerUid: ownerUid,
        blockedMessage: blocked,
      );
      notifyListeners();
      await _ref.read(authApiProvider).signOut();
      return;
    }

    // Owner cocok: hapus blockedMessage lama (milik akun lain) jika ada.
    _state = AuthGateState(
      initialized: true,
      user: user,
      ownerUid: ownerUid,
      blockedMessage: null,
    );
    notifyListeners();
  }

  Future<void> refreshOwner() async {
    final settings = await _ref.read(settingsRepositoryProvider).get();
    final user = _ref.read(authApiProvider).currentUser;
    await _resolve(user: user, ownerUid: settings.ownerUid);
  }

  void clearBlockedMessage() {
    if (_state.blockedMessage != null) {
      _state = _state.copyWith(blockedMessage: null);
      notifyListeners();
    }
  }

  void setBlockedMessage(String message) {
    _state = _state.copyWith(blockedMessage: message);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final authGateProvider = ChangeNotifierProvider<AuthGateNotifier>((ref) {
  return AuthGateNotifier(ref);
});

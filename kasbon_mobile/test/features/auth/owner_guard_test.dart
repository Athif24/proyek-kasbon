import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/auth/data/auth_api.dart';
import 'package:kasbon_mobile/features/auth/data/owner_guard.dart';
import 'package:firebase_auth/firebase_auth.dart';

class _FakeAuthApi implements AuthApi {
  _FakeAuthApi(this._user);
  User? _user;
  bool signedOut = false;

  @override
  User? get currentUser => _user;
  @override
  Stream<User?> authStateChanges() => const Stream.empty();
  @override
  Future<UserCredential> createUserWithEmailPassword({
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async => 'token';
  @override
  Future<void> reauthenticate(String password) async {}
  @override
  Future<void> sendPasswordResetEmail(String email) async {}
  @override
  Future<UserCredential> signInWithEmailPassword({
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> signOut() async {
    signedOut = true;
    _user = null;
  }

  @override
  Future<void> updateDisplayName(String name) async {}
  @override
  Future<void> updatePassword(String newPassword) async {}
}

class _FakeUser implements User {
  _FakeUser({required this.uid, this.email});
  @override
  final String uid;
  @override
  final String? email;
  @override
  String? get displayName => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('OwnerGuard / SessionGate', () {
    late AppDatabase db;
    late SettingsRepository settings;
    late OwnerGuard guard;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      settings = SettingsRepository(db);
      guard = OwnerGuard(settings);
    });

    tearDown(() async => db.close());

    test('login pertama mengklaim owner_uid', () async {
      final res = await guard.checkAndClaim(uid: 'uid-a', email: 'a@x.com');
      expect(res.result, OwnerCheckResult.claimed);
      final data = await settings.get();
      expect(data.ownerUid, 'uid-a');
      expect(data.ownerEmail, 'a@x.com');
    });

    test('uid sama diizinkan', () async {
      await settings.setOwnerUid('uid-a');
      final res = await guard.checkAndClaim(uid: 'uid-a', email: 'a@x.com');
      expect(res.result, OwnerCheckResult.ok);
    });

    test('uid beda ditolak dan tidak menghapus data owner', () async {
      await settings.setOwnerUid('uid-a');
      final res = await guard.checkAndClaim(uid: 'uid-b', email: 'b@x.com');
      expect(res.result, OwnerCheckResult.mismatch);
      final data = await settings.get();
      expect(data.ownerUid, 'uid-a');
    });

    test('SessionGate signOut jika owner beda', () async {
      await settings.setOwnerUid('uid-a');
      final api = _FakeAuthApi(_FakeUser(uid: 'uid-b', email: 'b@x.com'));
      final gate = SessionGate(auth: api, ownerGuard: guard);
      final err = await gate.ensureOwnerOrSignOut();
      expect(
        err,
        'Data di HP ini milik akun lain. Masuk dengan akun sebelumnya.',
      );
      expect(api.signedOut, isTrue);
    });

    test('SessionGate mengizinkan owner sama', () async {
      await settings.setOwnerUid('uid-a');
      final api = _FakeAuthApi(_FakeUser(uid: 'uid-a', email: 'a@x.com'));
      final gate = SessionGate(auth: api, ownerGuard: guard);
      final err = await gate.ensureOwnerOrSignOut();
      expect(err, isNull);
      expect(api.signedOut, isFalse);
    });
  });
}

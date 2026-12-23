import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/auth/data/auth_api.dart';
import 'package:kasbon_mobile/features/auth/data/profile_sync_api.dart';
import 'package:kasbon_mobile/features/auth/data/profile_sync_service.dart';
import 'package:drift/native.dart';

class _FakeUser implements User {
  _FakeUser({required this.uid, this.email, this.displayName});
  @override
  final String uid;
  @override
  final String? email;
  @override
  String? displayName;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthApi implements AuthApi {
  _FakeAuthApi(this._user);
  _FakeUser? _user;
  String? lastUpdatedDisplayName;
  int updateDisplayNameCalls = 0;
  int getIdTokenCalls = 0;

  @override
  User? get currentUser => _user;

  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  Future<UserCredential> createUserWithEmailPassword({
    required String email,
    required String password,
  }) async {
    _user = _FakeUser(uid: 'uid-new', email: email, displayName: null);
    throw UnimplementedError();
  }

  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async {
    getIdTokenCalls++;
    return 'id-token-123';
  }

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
    _user = null;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    updateDisplayNameCalls++;
    lastUpdatedDisplayName = name;
    _user?.displayName = name;
  }

  @override
  Future<void> updatePassword(String newPassword) async {}
}

void main() {
  group('ProfileSyncService', () {
    late AppDatabase db;
    late SettingsRepository settings;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      settings = SettingsRepository(db);
    });

    tearDown(() async => db.close());

    test(
      'menyimpan pending dulu lalu mengirim profil, sukses menandai sync',
      () async {
        final auth = _FakeAuthApi(
          _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
        );
        Map<String, dynamic>? captured;
        final client = MockClient((req) async {
          captured = jsonDecode(req.body) as Map<String, dynamic>;
          // saat request dikirim, pending harus sudah tersimpan
          final s = await settings.get();
          expect(s.pendingProfileNama, 'Budi');
          expect(s.pendingProfileNomorWa, '62812');
          expect(req.headers['authorization'], 'Bearer id-token-123');
          expect(req.url.path, '/auth/profile');
          return http.Response('{"ok":true}', 200);
        });
        final service = ProfileSyncService(
          auth: auth,
          settings: settings,
          api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
        );

        await service.syncCurrentUserProfile(nomorWa: '62812');

        expect(captured, {'nama': 'Budi', 'nomor_wa': '62812'});
        final s = await settings.get();
        expect(s.profileSyncUid, 'uid-a');
        expect(s.pendingProfileNama, isNull);
        expect(s.pendingProfileNomorWa, isNull);
      },
    );

    test(
      'gagal/offline: pending tetap tersimpan dan tidak menandai sync',
      () async {
        final auth = _FakeAuthApi(
          _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
        );
        final client = MockClient((req) async => throw Exception('offline'));
        final service = ProfileSyncService(
          auth: auth,
          settings: settings,
          api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
        );

        await service.syncCurrentUserProfile(nomorWa: '62812');

        final s = await settings.get();
        expect(s.profileSyncUid, isNull);
        expect(s.pendingProfileNama, 'Budi');
        expect(s.pendingProfileNomorWa, '62812');
      },
    );

    test('nomor WA kosong tidak dikirim', () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      Map<String, dynamic>? captured;
      final client = MockClient((req) async {
        captured = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      });
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await service.syncCurrentUserProfile(nomorWa: '   ');

      expect(captured, {'nama': 'Budi'});
    });

    test(
      'syncIfNeeded mengirim saat ada pending walau profileSyncUid sudah cocok',
      () async {
        final auth = _FakeAuthApi(
          _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
        );
        await settings.setProfileSyncUid('uid-a');
        await settings.setPendingProfile(nama: 'Budi', nomorWa: '62812');
        var called = 0;
        final client = MockClient((req) async {
          called++;
          return http.Response('{}', 200);
        });
        final service = ProfileSyncService(
          auth: auth,
          settings: settings,
          api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
        );

        await service.syncIfNeeded();
        expect(called, 1);
      },
    );

    test(
      'register flow wajib: updateDisplayName selesai sebelum POST profil (urutan)',
      () async {
        final events = <String>[];
        final auth = _FakeAuthApi(
          _FakeUser(uid: 'uid-new', email: 'baru@x.com', displayName: null),
        );
        // bungkus updateDisplayName untuk catat urutan
        final wrapped = _OrderAuth(auth, events);
        final client = MockClient((req) async {
          events.add('post');
          // saat post, displayName harus sudah di-set
          expect(auth.currentUser?.displayName, 'Nama Baru');
          return http.Response('{}', 200);
        });
        final service = ProfileSyncService(
          auth: wrapped,
          settings: settings,
          api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
        );

        // simulasi register sesuai controller: updateDisplayName -> sync profile
        await wrapped.updateDisplayName('Nama Baru');
        await service.syncCurrentUserProfile(
          namaOverride: 'Nama Baru',
          nomorWa: '6281',
        );

        expect(events, ['updateDisplayName', 'post']);
      },
    );

    test(
      'register: pending disimpan SEBELUM updateDisplayName; jika updateDisplayName gagal pending tetap ada',
      () async {
        final events = <String>[];
        final auth = _FakeAuthApi(
          _FakeUser(uid: 'uid-new', email: 'baru@x.com', displayName: null),
        );
        var postCount = 0;
        final client = MockClient((req) async {
          postCount++;
          events.add('post');
          return http.Response('{}', 200);
        });
        final service = ProfileSyncService(
          auth: auth,
          settings: settings,
          api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
        );

        // Simulasi urutan controller register baru:
        // 1) savePendingProfile segera setelah akun dibuat (sebelum updateDisplayName)
        await service.savePendingProfile(nama: 'Nama Baru', nomorWa: '0812');
        events.add('pendingSaved');

        // 2) updateDisplayName gagal
        try {
          events.add('updateDisplayName');
          throw Exception('gagal update display name');
        } catch (_) {
          // controller akan mengembalikan error; tidak lanjut POST
        }

        final s = await settings.get();
        expect(s.pendingProfileNama, 'Nama Baru');
        expect(s.pendingProfileNomorWa, '0812');
        expect(s.profileSyncUid, isNull);
        expect(postCount, 0);
        expect(events, ['pendingSaved', 'updateDisplayName']);
      },
    );

    test('timeout request mengembalikan failure dan pending tetap tersimpan', () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      final client = MockClient((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return http.Response('{}', 200);
      });
      final api = ProfileSyncApi(client: client, baseUrl: 'https://example.test');
      final result = await api.syncProfile(
        idToken: 't',
        nama: 'Budi',
        nomorWa: '6281',
        timeout: const Duration(milliseconds: 1),
      );
      expect(result.ok, isFalse);
      expect(result.message, 'Permintaan ke server terlalu lama.');

      // Service: timeout -> pending tetap tersimpan, tidak menandai sync.
      final timeoutClient = MockClient((req) async {
        throw TimeoutException('timeout');
      });
      final timeoutService = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: timeoutClient, baseUrl: 'https://example.test'),
      );
      await timeoutService.syncCurrentUserProfile(nomorWa: '6281');
      final s2 = await settings.get();
      expect(s2.pendingProfileNama, 'Budi');
      expect(s2.pendingProfileNomorWa, '6281');
      expect(s2.profileSyncUid, isNull);
    });

    test('register: nama yang terkirim adalah nama dari form setelah displayName tersimpan',
        () async {
      final events = <String>[];
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-new', email: 'baru@x.com', displayName: null),
      );
      Map<String, dynamic>? captured;
      final client = MockClient((req) async {
        events.add('post');
        captured = jsonDecode(req.body) as Map<String, dynamic>;
        expect(auth.currentUser?.displayName, 'Nama Dari Form');
        return http.Response('{}', 200);
      });
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await service.savePendingProfile(
        nama: 'Nama Dari Form',
        nomorWa: '0812',
      );
      events.add('pendingSaved');
      await auth.updateDisplayName('Nama Dari Form');
      events.add('updateDisplayName');
      await service.syncCurrentUserProfile(
        namaOverride: 'Nama Dari Form',
        nomorWa: '0812',
      );

      expect(events, ['pendingSaved', 'updateDisplayName', 'post']);
      expect(captured!['nama'], 'Nama Dari Form');
      expect(captured!['nomor_wa'], '0812');
      final s = await settings.get();
      expect(s.profileSyncUid, 'uid-new');
      expect(s.pendingProfileNama, isNull);
    });

    test('pengiriman profil tidak berjalan ganda saat dipicu bersamaan', () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      await settings.setPendingProfile(nama: 'Budi');
      var postCount = 0;
      final client = MockClient((req) async {
        postCount++;
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return http.Response('{}', 200);
      });
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await Future.wait([
        service.syncCurrentUserProfile(namaOverride: 'Budi'),
        service.syncIfNeeded(),
      ]);

      expect(postCount, 1);
      final s = await settings.get();
      expect(s.profileSyncUid, 'uid-a');
    });

    test('profil gagal dibuat: pending tetap ada, POST tidak diulang otomatis',
        () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      await settings.setPendingProfile(nama: 'Budi');
      var postCount = 0;
      final client = MockClient((req) async {
        postCount++;
        return http.Response('{"code":"SERVER_ERROR"}', 500);
      });
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await service.syncIfNeeded();

      expect(postCount, 1);
      final s = await settings.get();
      expect(s.pendingProfileNama, 'Budi');
      expect(s.profileSyncUid, isNull);
    });

    test('isSendingProfile aktif saat POST, lalu error BELUM_ADA_PROFIL dibersihkan saat sukses',
        () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      await settings.setSyncError(
        code: 'BELUM_ADA_PROFIL',
        message: 'Profil belum ada di server.',
      );
      final gate = Completer<void>();
      final client = MockClient((req) async {
        await gate.future;
        return http.Response('{}', 200);
      });
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      expect(service.isSendingProfile.value, isFalse);
      final future = service.syncCurrentUserProfile(namaOverride: 'Budi');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(service.isSendingProfile.value, isTrue);
      final during = await settings.get();
      expect(during.syncLastErrorCode, 'BELUM_ADA_PROFIL');

      gate.complete();
      await future;

      expect(service.isSendingProfile.value, isFalse);
      final after = await settings.get();
      expect(after.profileSyncUid, 'uid-a');
      expect(after.syncLastErrorCode, isNull);
      expect(after.syncLastErrorMessage, isNull);
    });

    test('POST gagal: isSendingProfile kembali false dan error lama tetap ada',
        () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      await settings.setSyncError(
        code: 'BELUM_ADA_PROFIL',
        message: 'Profil belum ada di server.',
      );
      final client = MockClient(
        (req) async => http.Response('{"code":"ERR"}', 500),
      );
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await service.syncCurrentUserProfile(namaOverride: 'Budi');

      expect(service.isSendingProfile.value, isFalse);
      final after = await settings.get();
      expect(after.syncLastErrorCode, 'BELUM_ADA_PROFIL');
      expect(after.pendingProfileNama, 'Budi');
      expect(after.profileSyncUid, isNull);
    });

    test('profil sukses tidak menghapus error sinkron selain BELUM_ADA_PROFIL',
        () async {
      final auth = _FakeAuthApi(
        _FakeUser(uid: 'uid-a', email: 'a@x.com', displayName: 'Budi'),
      );
      await settings.setSyncError(code: 'network', message: 'Gangguan jaringan.');
      final client = MockClient((req) async => http.Response('{}', 200));
      final service = ProfileSyncService(
        auth: auth,
        settings: settings,
        api: ProfileSyncApi(client: client, baseUrl: 'https://example.test'),
      );

      await service.syncCurrentUserProfile(namaOverride: 'Budi');

      expect(service.isSendingProfile.value, isFalse);
      final after = await settings.get();
      expect(after.profileSyncUid, 'uid-a');
      expect(after.syncLastErrorCode, 'network');
    });
  });
}

class _OrderAuth implements AuthApi {
  _OrderAuth(this._inner, this._events);
  final _FakeAuthApi _inner;
  final List<String> _events;
  @override
  User? get currentUser => _inner.currentUser;
  @override
  Stream<User?> authStateChanges() => _inner.authStateChanges();
  @override
  Future<UserCredential> createUserWithEmailPassword({
    required String email,
    required String password,
  }) => _inner.createUserWithEmailPassword(email: email, password: password);
  @override
  Future<String?> getIdToken({bool forceRefresh = false}) =>
      _inner.getIdToken(forceRefresh: forceRefresh);
  @override
  Future<void> reauthenticate(String password) =>
      _inner.reauthenticate(password);
  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _inner.sendPasswordResetEmail(email);
  @override
  Future<UserCredential> signInWithEmailPassword({
    required String email,
    required String password,
  }) => _inner.signInWithEmailPassword(email: email, password: password);
  @override
  Future<void> signOut() => _inner.signOut();
  @override
  Future<void> updateDisplayName(String name) async {
    _events.add('updateDisplayName');
    await _inner.updateDisplayName(name);
  }

  @override
  Future<void> updatePassword(String newPassword) =>
      _inner.updatePassword(newPassword);
}

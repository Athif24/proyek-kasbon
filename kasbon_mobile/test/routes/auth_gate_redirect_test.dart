import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/database/database_provider.dart';
import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/core/services/service_providers.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';
import 'package:kasbon_mobile/features/auth/data/auth_api.dart';
import 'package:kasbon_mobile/features/auth/data/profile_sync_api.dart';
import 'package:kasbon_mobile/features/auth/providers/auth_gate_provider.dart';
import 'package:kasbon_mobile/features/auth/providers/auth_provider.dart';
import 'package:kasbon_mobile/models/reminder_jadwal.dart';
import 'package:kasbon_mobile/routes/app_router.dart';
import 'package:kasbon_mobile/routes/route_names.dart';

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

class _FakeAuthApi implements AuthApi {
  _FakeAuthApi({User? currentUser}) : _user = currentUser;
  User? _user;
  @override
  User? get currentUser => _user;
  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(_user);
  @override
  Future<UserCredential> createUserWithEmailPassword({
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async => 't';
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
  Future<void> updateDisplayName(String name) async {}
  @override
  Future<void> updatePassword(String newPassword) async {}
}

class _FakeNotificationService implements NotificationApi {
  @override
  final ValueNotifier<String?> tapPayload = ValueNotifier<String?>(null);
  @override
  Future<void> initialize() async {}
  @override
  Future<bool?> requestNotificationsPermissionOnce() async => true;
  @override
  Future<bool?> areNotificationsEnabled() async => true;
  @override
  Future<bool?> requestPermission() => requestNotificationsPermissionOnce();
  @override
  Future<void> openNotificationSettings() async {}
  @override
  Future<void> openExactAlarmSettings() async {}
  @override
  Future<void> schedule(ReminderJadwal jadwal) async {}
  @override
  Future<void> cancelDebt(String debtId) async {}
  @override
  Future<void> cancel(int notificationId) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  Future<void> ujiNotifikasi() async {}
}

SettingsRepository _settingsRepo(AppDatabase db) => SettingsRepository(db);

void main() {
  group('computeAuthRedirect (logika murni redirect)', () {
    test('tidak memindahkan /splash meski gate belum initialized', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: false,
        loggedIn: false,
        ownerAllowed: false,
        location: RoutePaths.splash,
      );
      expect(r, isNull);
    });

    test('tidak memindahkan /splash meski sudah login', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: true,
        loggedIn: true,
        ownerAllowed: true,
        location: RoutePaths.splash,
      );
      expect(r, isNull);
    });

    test('belum initialized: /home diizinkan sebagai landing sementara (cold start notifikasi)', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: false,
        loggedIn: false,
        ownerAllowed: false,
        location: RoutePaths.home,
      );
      expect(r, isNull);
    });

    test('belum initialized: rute non-splash selain home diarahkan ke /splash', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: false,
        loggedIn: false,
        ownerAllowed: false,
        location: RoutePaths.notifications,
      );
      expect(r, RoutePaths.splash);
    });

    test('belum login: rute terlindungi diarahkan ke /login', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: true,
        loggedIn: false,
        ownerAllowed: false,
        location: RoutePaths.notifications,
      );
      expect(r, RoutePaths.login);
    });

    test('belum login: rute auth tetap boleh', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: true,
        loggedIn: false,
        ownerAllowed: false,
        location: RoutePaths.login,
      );
      expect(r, isNull);
    });

    test('sudah login & owner cocok: rute auth diarahkan ke home', () {
      final r = computeAuthRedirect(
        authGuardEnabled: true,
        initialized: true,
        loggedIn: true,
        ownerAllowed: true,
        location: RoutePaths.login,
      );
      expect(r, RoutePaths.home);
    });
  });
  testWidgets('redirect ke login saat belum login (deep link diblok)', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(() async => db.close());

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(
          _FakeNotificationService(),
        ),
        authApiProvider.overrideWithValue(_FakeAuthApi(currentUser: null)),
        profileSyncApiProvider.overrideWithValue(
          ProfileSyncApi(
            client: MockClient((_) async => http.Response('{}', 200)),
            baseUrl: 'https://x.test',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final gateNotifier = container.read(authGateProvider);
    await gateNotifier.initialize();

    final router = createAppRouter(
      initialLocation: RoutePaths.notifications,
      authGateListenable: gateNotifier,
      isGateInitialized: () =>
          container.read(authGateProvider).state.initialized,
      isLoggedIn: () => container.read(authGateProvider).state.user != null,
      isOwnerAllowed: () =>
          container.read(authGateProvider).state.isOwnerAllowed,
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(router.state.uri.path, RoutePaths.login);
  });

  testWidgets(
    'uid Firebase ada tapi owner beda => tidak ke beranda, ke login',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() async => db.close());
      final settings = _settingsRepo(db);
      await settings.setOwnerUid('uid-owner');

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(
            _FakeNotificationService(),
          ),
          authApiProvider.overrideWithValue(
            _FakeAuthApi(
              currentUser: _FakeUser(uid: 'uid-lain', email: 'b@x.com'),
            ),
          ),
          profileSyncApiProvider.overrideWithValue(
            ProfileSyncApi(
              client: MockClient((_) async => http.Response('{}', 200)),
              baseUrl: 'https://x.test',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final gateNotifier = container.read(authGateProvider);
      await gateNotifier.initialize();

      final router = createAppRouter(
        initialLocation: RoutePaths.home,
        authGateListenable: gateNotifier,
        isGateInitialized: () =>
            container.read(authGateProvider).state.initialized,
        isLoggedIn: () => container.read(authGateProvider).state.user != null,
        isOwnerAllowed: () =>
            container.read(authGateProvider).state.isOwnerAllowed,
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.path, RoutePaths.login);
      final s = await settings.get();
      expect(s.ownerUid, 'uid-owner');
    },
  );
}

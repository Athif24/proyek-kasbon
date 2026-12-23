import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/services/notification_api.dart';
import 'core/services/notification_service.dart';
import 'core/services/service_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_gate_provider.dart';
import 'features/sync/providers/sync_provider.dart';
import 'routes/app_router.dart';
import 'routes/route_names.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await initializeDateFormatting('id_ID', null);

  final notifications = NotificationService();
  await notifications.initialize();
  final payloadSaatBuka = notifications.tapPayload.value;

  runApp(
    ProviderScope(
      overrides: [
        notificationServiceProvider.overrideWithValue(notifications),
      ],
      child: KasbonApp(initialNotificationPayload: payloadSaatBuka),
    ),
  );
}

class KasbonApp extends ConsumerStatefulWidget {
  const KasbonApp({super.key, this.router, this.initialNotificationPayload});

  final GoRouter? router;
  final String? initialNotificationPayload;

  @override
  ConsumerState<KasbonApp> createState() => _KasbonAppState();
}

class _KasbonAppState extends ConsumerState<KasbonApp>
    with WidgetsBindingObserver {
  GoRouter? _ownedRouter;
  bool _authGateWired = false;

  GoRouter get _router => widget.router ?? _ownedRouter!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.router == null) {
      final payload = widget.initialNotificationPayload;
      final initialLocation =
          (payload == null || payload.isEmpty) ? RoutePaths.splash : RoutePaths.home;

      bool firebaseReady = false;
      try {
        firebaseReady = Firebase.apps.isNotEmpty;
      } catch (_) {
        firebaseReady = false;
      }
      if (firebaseReady) {
        final gate = ref.read(authGateProvider);
        gate.addListener(_onGateChanged);
        _authGateWired = true;
        _ownedRouter = createAppRouter(
          initialLocation: initialLocation,
          authGateListenable: gate,
          isGateInitialized: () => ref.read(authGateProvider).state.initialized,
          isLoggedIn: () => ref.read(authGateProvider).state.user != null,
          isOwnerAllowed: () => ref.read(authGateProvider).state.isOwnerAllowed,
        );
      } else {
        _ownedRouter = createAppRouter(initialLocation: initialLocation);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapAuth();
    });
  }

  Future<void> _bootstrapAuth() async {
    if (!_authGateWired) return;
    try {
      await ref.read(authGateProvider.notifier).initialize();
      _triggerSyncIfOwnerAllowed();
    } catch (_) {
      // jangan blokir; guard akan tetap menahan rute saat belum siap.
    }
  }

  void _triggerSyncIfOwnerAllowed() {
    if (!_authGateWired || !mounted) return;
    try {
      if (!ref.read(authGateProvider).state.isOwnerAllowed) return;
      // Latar, tidak memblokir UI; controller menjaga agar tidak jalan ganda.
      unawaited(
        () async {
          try {
            await ref.read(syncControllerProvider.notifier).triggerNow();
          } catch (_) {}
        }(),
      );
    } catch (_) {}
  }

  void _onGateChanged() {
    if (!mounted) return;
    setState(() {});
    _triggerSyncIfOwnerAllowed();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _triggerSyncIfOwnerAllowed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_authGateWired) {
      try {
        ref.read(authGateProvider).removeListener(_onGateChanged);
      } catch (_) {}
    }
    _ownedRouter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Aktifkan pemantauan perubahan tabel Drift sepanjang aplikasi hidup.
    ref.watch(dataChangeSyncTriggerProvider);
    return NotificationTapListener(
      router: _router,
      initialNotificationPayload: widget.initialNotificationPayload,
      authGateWired: _authGateWired || widget.router != null,
      // Jika router di-inject (test) tanpa gate, anggap gate tidak wajib.
      requireAuthGate: _authGateWired,
      child: MaterialApp.router(
        title: 'Kasbon',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: _router,
      ),
    );
  }
}

/// Keputusan cold-start payload notifikasi. Dipisah agar bisa di-unit-test.
@visibleForTesting
enum ColdStartNotificationDecision { waitForGate, ignorePayload, openDetail }

@visibleForTesting
ColdStartNotificationDecision decideColdStartNotification({
  required bool requireAuthGate,
  required bool gateInitialized,
  required bool ownerAllowed,
}) {
  if (!requireAuthGate) return ColdStartNotificationDecision.openDetail;
  if (!gateInitialized) return ColdStartNotificationDecision.waitForGate;
  if (!ownerAllowed) return ColdStartNotificationDecision.ignorePayload;
  return ColdStartNotificationDecision.openDetail;
}

/// Mengarahkan tap notifikasi saat aplikasi sedang berjalan.
class NotificationTapListener extends ConsumerStatefulWidget {
  const NotificationTapListener({
    super.key,
    required this.router,
    required this.child,
    this.initialNotificationPayload,
    this.authGateWired = false,
    this.requireAuthGate = false,
  });

  final GoRouter router;
  final Widget child;
  final String? initialNotificationPayload;
  /// True bila app memakai auth gate (Firebase siap) dan gate perlu dicek.
  final bool authGateWired;
  /// True bila gate wajib diizinkan sebelum deep-link dibuka.
  final bool requireAuthGate;

  @override
  ConsumerState<NotificationTapListener> createState() =>
      _NotificationTapListenerState();
}

class _NotificationTapListenerState
    extends ConsumerState<NotificationTapListener> {
  late final NotificationApi _notifications;
  void Function()? _listener;
  void Function()? _gateListener;
  String? _pendingPayload;

  @override
  void initState() {
    super.initState();
    _notifications = ref.read(notificationServiceProvider);

    // Cold start lewat notifikasi: tunggu gate initialized & owner diizinkan
    // (jika gate aktif) baru push Detail di atas Beranda. Splash dilewati,
    // jadi jadwal harus disusun ulang di sini. Jika belum login, abaikan.
    final payloadSaatBuka = widget.initialNotificationPayload;
    if (payloadSaatBuka != null && payloadSaatBuka.isNotEmpty) {
      _notifications.tapPayload.value = null;
      _pendingPayload = payloadSaatBuka;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _tryHandlePendingColdStart();
      });
    }

    _listener = () {
      final payload = _notifications.tapPayload.value;
      if (payload == null || payload.isEmpty) return;
      _notifications.tapPayload.value = null;
      if (!_isGateReadyForDeepLink()) {
        // Belum login / gate belum siap: abaikan payload.
        return;
      }
      widget.router.push(RoutePaths.debtDetailPath(payload));
    };
    _notifications.tapPayload.addListener(_listener!);

    if (widget.requireAuthGate && widget.authGateWired) {
      try {
        final gate = ref.read(authGateProvider);
        _gateListener = () => _tryHandlePendingColdStart();
        gate.addListener(_gateListener!);
      } catch (_) {}
    }
  }

  bool _isGateReadyForDeepLink() {
    if (!widget.requireAuthGate) return true;
    if (!widget.authGateWired) return true;
    try {
      final gate = ref.read(authGateProvider).state;
      return gate.initialized && gate.isOwnerAllowed;
    } catch (_) {
      return false;
    }
  }

  void _tryHandlePendingColdStart() {
    final payload = _pendingPayload;
    if (payload == null) return;
    final gateRequired = widget.requireAuthGate && widget.authGateWired;
    final gate = gateRequired ? ref.read(authGateProvider).state : null;
    final decision = decideColdStartNotification(
      requireAuthGate: gateRequired,
      gateInitialized: gate?.initialized ?? false,
      ownerAllowed: gate?.isOwnerAllowed ?? false,
    );
    if (decision == ColdStartNotificationDecision.waitForGate) return;
    _pendingPayload = null;

    if (decision == ColdStartNotificationDecision.openDetail) {
      // Push detail segera setelah gate+owner valid; reschedule di latar.
      widget.router.push(RoutePaths.debtDetailPath(payload));
    }
    // ignorePayload: jangan push detail.

    // Splash dilewati saat cold start dari notifikasi: tetap susun ulang jadwal.
    // Jangan ditunggu agar navigasi tidak tertahan; error ditelan.
    unawaited(
      ref.read(reminderSchedulerProvider).rescheduleAll().catchError((_) {}),
    );
  }

  @override
  void dispose() {
    if (_listener != null) {
      _notifications.tapPayload.removeListener(_listener!);
    }
    if (_gateListener != null) {
      try {
        ref.read(authGateProvider).removeListener(_gateListener!);
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
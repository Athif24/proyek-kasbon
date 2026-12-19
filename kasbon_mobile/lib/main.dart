import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/services/notification_api.dart';
import 'core/services/notification_service.dart';
import 'core/services/service_providers.dart';
import 'core/theme/app_theme.dart';
import 'routes/app_router.dart';
import 'routes/route_names.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

class KasbonApp extends StatelessWidget {
  const KasbonApp({super.key, this.router, this.initialNotificationPayload});

  final GoRouter? router;
  final String? initialNotificationPayload;

  @override
  Widget build(BuildContext context) {
    final routerAktif = router ?? _router();
    return NotificationTapListener(
      router: routerAktif,
      initialNotificationPayload: initialNotificationPayload,
      child: MaterialApp.router(
        title: 'Kasbon',
        theme: AppTheme.light,
        routerConfig: routerAktif,
        debugShowCheckedModeBanner: false,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    );
  }

  GoRouter _router() {
    final payload = initialNotificationPayload;
    if (payload == null || payload.isEmpty) {
      return createAppRouter();
    }
    // Beranda jadi halaman dasar agar Back dari Detail kembali ke Beranda.
    return createAppRouter(initialLocation: RoutePaths.home);
  }
}

/// Mengarahkan tap notifikasi saat aplikasi sedang berjalan.
class NotificationTapListener extends ConsumerStatefulWidget {
  const NotificationTapListener({
    super.key,
    required this.router,
    required this.child,
    this.initialNotificationPayload,
  });

  final GoRouter router;
  final Widget child;
  final String? initialNotificationPayload;

  @override
  ConsumerState<NotificationTapListener> createState() =>
      _NotificationTapListenerState();
}

class _NotificationTapListenerState
    extends ConsumerState<NotificationTapListener> {
  late final NotificationApi _notifications;
  void Function()? _listener;

  @override
  void initState() {
    super.initState();
    _notifications = ref.read(notificationServiceProvider);

    // Cold start lewat notifikasi: router mulai dari Beranda, Detail
    // di-push di atasnya agar Back kembali ke Beranda. Splash dilewati,
    // jadi jadwal harus disusun ulang di sini.
    final payloadSaatBuka = widget.initialNotificationPayload;
    if (payloadSaatBuka != null && payloadSaatBuka.isNotEmpty) {
      _notifications.tapPayload.value = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.router.push(RoutePaths.debtDetailPath(payloadSaatBuka));
        ref.read(reminderSchedulerProvider).rescheduleAll();
      });
    }

    _listener = () {
      final payload = _notifications.tapPayload.value;
      if (payload == null || payload.isEmpty) return;
      _notifications.tapPayload.value = null;
      widget.router.push(RoutePaths.debtDetailPath(payload));
    };
    _notifications.tapPayload.addListener(_listener!);
  }

  @override
  void dispose() {
    if (_listener != null) {
      _notifications.tapPayload.removeListener(_listener!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

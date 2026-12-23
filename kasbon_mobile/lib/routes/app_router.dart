import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/screens/change_password_screen.dart';
import '../features/auth/screens/check_email_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/backup/screens/backup_export_screen.dart';
import '../features/debts/screens/contact_picker_screen.dart';
import '../features/debts/screens/debt_detail_screen.dart';
import '../features/debts/screens/debt_form_screen.dart';
import '../features/debts/screens/debt_list_screen.dart';
import '../features/debts/screens/debt_search_screen.dart';
import '../features/home/screens/home_screen.dart';
import '../features/notifications/screens/notification_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/wa_template_editor_screen.dart';
import '../features/splash/screens/splash_screen.dart';
import '../features/stats/screens/stats_screen.dart';
import '../widgets/app_shell.dart';
import 'route_names.dart';

bool _isAuthRoute(String location) {
  return location == RoutePaths.login ||
      location == RoutePaths.register ||
      location == RoutePaths.forgotPassword ||
      location == RoutePaths.checkEmail;
}

/// Keputusan redirect auth. Dipisah agar bisa di-unit-test tanpa widget.
@visibleForTesting
String? computeAuthRedirect({
  required bool authGuardEnabled,
  required bool initialized,
  required bool loggedIn,
  required bool ownerAllowed,
  required String location,
}) {
  if (!authGuardEnabled) return null;
  final onAuthRoute = _isAuthRoute(location);
  final onSplash = location == RoutePaths.splash;

  // Splash menentukan tujuan sendiri setelah pekerjaannya selesai.
  if (onSplash) return null;

  if (!initialized) {
    // Izinkan Beranda sebagai landing sementara (cold start notifikasi mulai di
    // Beranda agar Detail bisa di-push di atasnya). Deep link lain tetap ditahan.
    if (location == RoutePaths.home) return null;
    return RoutePaths.splash;
  }

  // Belum login / bukan owner yang diizinkan => wajib ke login (kecuali rute auth).
  if (!loggedIn || !ownerAllowed) {
    if (onAuthRoute) return null;
    return RoutePaths.login;
  }

  // Sudah login & owner cocok: jangan kembali ke rute auth.
  if (onAuthRoute) return RoutePaths.home;
  return null;
}

GoRouter createAppRouter({
  String initialLocation = RoutePaths.splash,
  Listenable? authGateListenable,
  bool Function()? isLoggedIn,
  bool Function()? isOwnerAllowed,
  bool Function()? isGateInitialized,
}) {
  final authGuardEnabled = isGateInitialized != null;
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: authGateListenable,
    redirect: (context, state) {
      return computeAuthRedirect(
        authGuardEnabled: authGuardEnabled,
        initialized: authGuardEnabled ? isGateInitialized.call() : false,
        loggedIn: isLoggedIn?.call() ?? false,
        ownerAllowed: isOwnerAllowed?.call() ?? false,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      // Rute auth (TAHAP 6A).
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.checkEmail,
        name: RouteNames.checkEmail,
        builder: (context, state) => CheckEmailScreen(
          email: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: RoutePaths.changePassword,
        name: RouteNames.changePassword,
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.home,
                name: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.debts,
                name: RouteNames.debts,
                builder: (context, state) => const DebtListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.stats,
                name: RouteNames.stats,
                builder: (context, state) => const StatsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                name: RouteNames.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      // Layar push (tanpa bottom nav, di atas shell) — struktur asli dipertahankan.
      GoRoute(
        path: RoutePaths.debtForm,
        name: RouteNames.debtForm,
        builder: (context, state) {
          final debtId = state.uri.queryParameters['id'];
          return DebtFormScreen(debtId: debtId);
        },
      ),
      GoRoute(
        path: RoutePaths.debtSearch,
        name: RouteNames.debtSearch,
        builder: (context, state) => const DebtSearchScreen(),
      ),
      GoRoute(
        path: RoutePaths.contactPicker,
        name: RouteNames.contactPicker,
        builder: (context, state) => const ContactPickerScreen(),
      ),
      GoRoute(
        path: RoutePaths.debtDetail,
        name: RouteNames.debtDetail,
        builder: (context, state) {
          final debtId = state.pathParameters['id'] ?? '';
          return DebtDetailScreen(debtId: debtId);
        },
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        builder: (context, state) => const NotificationScreen(),
      ),
      GoRoute(
        path: RoutePaths.waTemplateEditor,
        name: RouteNames.waTemplateEditor,
        builder: (context, state) => const WaTemplateEditorScreen(),
      ),
      GoRoute(
        path: RoutePaths.backupExport,
        name: RouteNames.backupExport,
        builder: (context, state) => const BackupExportScreen(),
      ),
    ],
  );
}

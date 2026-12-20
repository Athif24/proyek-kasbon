import 'package:go_router/go_router.dart';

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

GoRouter createAppRouter({String initialLocation = RoutePaths.splash}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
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
      // Layar push (tanpa bottom nav, di atas shell).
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
        path: RoutePaths.contactPicker,
        name: RouteNames.contactPicker,
        builder: (context, state) => const ContactPickerScreen(),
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

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_tokens.dart';
import '../routes/route_names.dart';
import 'pill_nav_bar.dart';

/// Shell utama untuk 4 tab (Beranda, Daftar, Statistik, Profil).
/// Navigasi bawah melayang berbentuk pil + tombol tambah, bukan BottomAppBar.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: navigationShell),
            Positioned(
              left: AppDimens.navSide,
              right: AppDimens.navSide,
              bottom: AppDimens.navBottom,
              child: PillNavBar(
                currentIndex: navigationShell.currentIndex,
                onTap: _onTap,
                onAdd: () => context.push(RoutePaths.debtForm),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

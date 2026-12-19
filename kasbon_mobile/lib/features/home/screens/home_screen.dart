import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/section_title.dart';
import '../providers/home_provider.dart';
import '../widgets/net_balance_card.dart';
import '../widgets/upcoming_due_list.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ringkasan = ref.watch(homeSummaryProvider);
    final jatuhTempo = ref.watch(upcomingDueProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              AssetPaths.iconK,
              width: 44,
              height: 44,
              errorBuilder: (_, _, _) => const Icon(
                Icons.account_balance_wallet,
                size: 44,
                color: AppColors.emas,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text('Kasbon', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('home-notifications'),
            tooltip: 'Notifikasi',
            onPressed: () => context.pushNamed(RouteNames.notifications),
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            ringkasan.when(
              data: (summary) => NetBalanceCard(summary: summary),
              loading: () => const LoadingIndicator(message: 'Memuat ringkasan'),
              error: (_, _) => const Text('Gagal memuat ringkasan'),
            ),
            const SizedBox(height: 24),
            const SectionTitle(title: 'Jatuh tempo terdekat'),
            const SizedBox(height: 8),
            jatuhTempo.when(
              data: (items) => UpcomingDueList(items: items),
              loading: () => const LoadingIndicator(),
              error: (_, _) => const Text('Gagal memuat daftar jatuh tempo'),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'tambah-catatan',
        onPressed: () => context.push(RoutePaths.debtForm),
        backgroundColor: AppColors.emas,
        foregroundColor: AppColors.arang,
        child: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              const _NavItem(
                icon: Icons.home_outlined,
                label: 'Beranda',
                selected: true,
              ),
              _NavItem(
                icon: Icons.list_alt_outlined,
                label: 'Daftar',
                onTap: () => context.go(RoutePaths.debts),
              ),
              const SizedBox(width: 64),
              _NavItem(
                icon: Icons.bar_chart_outlined,
                label: 'Statistik',
                onTap: () => context.go(RoutePaths.stats),
              ),
              _NavItem(
                icon: Icons.person_outline,
                label: 'Profil',
                onTap: () => context.go(RoutePaths.profile),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final warna = selected ? AppColors.arang : AppColors.abuTeks;
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: warna),
              const SizedBox(height: 2),
              Text(
                label,
                style: AppTextStyles.caption.copyWith(color: warna),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

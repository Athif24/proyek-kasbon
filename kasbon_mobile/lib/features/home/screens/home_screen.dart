import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_round_button.dart';
import '../providers/home_provider.dart';
import '../widgets/net_balance_card.dart';
import '../widgets/upcoming_due_list.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ringkasan = ref.watch(homeSummaryProvider);
    final jatuhTempo = ref.watch(upcomingDueProvider);
    final refreshLatar = (ringkasan.isLoading && ringkasan.hasValue) ||
        (jatuhTempo.isLoading && jatuhTempo.hasValue);

    return Scaffold(
      body: SafeArea(
        child: RefreshOverlay(
          refreshing: refreshLatar,
          child: Column(
            children: [
              ScreenHeader(
                title: 'Kasbon',
                titleStyle: AppTypography.brand,
                action: UiRoundButton(
                  key: const Key('home-notifications'),
                  icon: Icons.notifications_none,
                  semanticLabel: 'Notifikasi',
                  onPressed: () => context.pushNamed(RouteNames.notifications),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    AppDimens.mediumGap,
                    0,
                    AppDimens.screenBottomPadding,
                  ),
                  children: [
                    ringkasan.when(
                      skipLoadingOnReload: true,
                      data: (summary) => NetBalanceCard(summary: summary),
                      loading: () =>
                          const LoadingIndicator(message: 'Memuat ringkasan'),
                      error: (_, _) => const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppDimens.screenPadding,
                        ),
                        child: Text(
                          'Gagal memuat ringkasan',
                          style: AppTypography.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimens.sectionGap),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimens.screenPadding,
                      ),
                      child: Text(
                        'Jatuh tempo terdekat',
                        style: AppTypography.sectionTitle,
                      ),
                    ),
                    const SizedBox(height: AppDimens.mediumGap),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimens.screenPadding,
                      ),
                      child: jatuhTempo.when(
                        skipLoadingOnReload: true,
                        data: (items) => UpcomingDueList(items: items),
                        loading: () => const LoadingIndicator(),
                        error: (_, _) => const Text(
                          'Gagal memuat daftar jatuh tempo',
                          style: AppTypography.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

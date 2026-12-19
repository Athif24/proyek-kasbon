import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_filter.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_indicator.dart';
import '../providers/debt_list_provider.dart';
import '../widgets/debt_filter_bar.dart';
import '../widgets/debt_list_item.dart';

class DebtListScreen extends StatelessWidget {
  const DebtListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daftar Hutang & Piutang'),
          actions: [
            IconButton(
              key: const Key('debts-search'),
              tooltip: 'Cari',
              onPressed: () => context.pushNamed(RouteNames.debtSearch),
              icon: const Icon(Icons.search),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Hutang saya'),
              Tab(text: 'Piutang'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _DebtListTab(arah: DebtDirection.hutangSaya),
            _DebtListTab(arah: DebtDirection.piutang),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          heroTag: 'tambah-dari-daftar',
          onPressed: () => context.push(RoutePaths.debtForm),
          backgroundColor: AppColors.emas,
          foregroundColor: AppColors.arang,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

class _DebtListTab extends ConsumerStatefulWidget {
  const _DebtListTab({required this.arah});

  final DebtDirection arah;

  @override
  ConsumerState<_DebtListTab> createState() => _DebtListTabState();
}

class _DebtListTabState extends ConsumerState<_DebtListTab> {
  DebtFilter _filter = DebtFilter.belumLunas;

  @override
  Widget build(BuildContext context) {
    final query = DebtListQuery(arah: widget.arah, filter: _filter);
    final daftar = ref.watch(debtListProvider(query));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: DebtFilterBar(
            selected: _filter,
            onChanged: (filter) => setState(() => _filter = filter),
          ),
        ),
        Expanded(
          child: daftar.when(
            data: (items) {
              if (items.isEmpty) {
                return EmptyState(
                  message: 'Belum ada catatan',
                  action: AppButton(
                    label: 'Tambah catatan',
                    fullWidth: false,
                    onPressed: () => context.push(RoutePaths.debtForm),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () => ref.read(debtListProvider(query).notifier).refresh(),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      DebtListItem(item: items[index]),
                ),
              );
            },
            loading: () => const LoadingIndicator(message: 'Memuat catatan'),
            error: (_, _) => Center(
              child: AppButton(
                label: 'Coba lagi',
                fullWidth: false,
                onPressed: () =>
                    ref.read(debtListProvider(query).notifier).refresh(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_filter.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_empty_state.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_round_button.dart';
import '../../../widgets/ui_segmented_control.dart';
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
        body: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: 'Daftar Hutang',
                overflow: TextOverflow.ellipsis,
                action: UiRoundButton(
                  key: const Key('debts-search'),
                  icon: Icons.search,
                  semanticLabel: 'Cari catatan',
                  onPressed: () => context.pushNamed(RouteNames.debtSearch),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppDimens.screenPadding,
                ),
                child: _TabSelector(),
              ),
              const SizedBox(height: AppDimens.mediumGap),
              const Expanded(
                child: TabBarView(
                  children: [
                    _DebtListTab(arah: DebtDirection.hutangSaya),
                    _DebtListTab(arah: DebtDirection.piutang),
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

class _TabSelector extends StatefulWidget {
  const _TabSelector();

  @override
  State<_TabSelector> createState() => _TabSelectorState();
}

class _TabSelectorState extends State<_TabSelector> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (identical(_controller, controller)) return;
    _controller?.removeListener(_onChanged);
    _controller = controller;
    _controller?.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller?.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return UiSegmentedControl(
      labels: const ['Hutang saya', 'Piutang'],
      selectedIndex: _controller?.index ?? 0,
      onChanged: (index) => _controller?.animateTo(index),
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

    return RefreshOverlay(
      refreshing: daftar.isLoading && daftar.hasValue,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimens.screenPadding,
            ),
            child: DebtFilterBar(
              selected: _filter,
              onChanged: (filter) => setState(() => _filter = filter),
            ),
          ),
          const SizedBox(height: AppDimens.mediumGap),
          Expanded(
            child: daftar.when(
              skipLoadingOnReload: true,
              data: (items) {
                if (items.isEmpty) {
                  return UiEmptyState(
                    title: 'Belum ada catatan',
                    description: 'Tambah catatan pertama untuk mulai mencatat.',
                    action: UiButton(
                      label: 'Tambah catatan',
                      fullWidth: false,
                      onPressed: () => context.push(RoutePaths.debtForm),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(debtListProvider(query).notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenPadding,
                      AppDimens.mediumGap,
                      AppDimens.screenPadding,
                      AppDimens.screenBottomPadding,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppDimens.rowSpacing),
                    itemBuilder: (context, index) =>
                        DebtListItem(item: items[index]),
                  ),
                );
              },
              loading: () =>
                  const LoadingIndicator(message: 'Memuat catatan'),
              error: (_, _) => Center(
                child: UiButton(
                  label: 'Coba lagi',
                  fullWidth: false,
                  onPressed: () =>
                      ref.read(debtListProvider(query).notifier).refresh(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

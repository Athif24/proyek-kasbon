import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/debt_search_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_empty_state.dart';
import '../../../widgets/ui_field.dart';
import '../../../widgets/ui_filter_chip.dart';
import '../../../widgets/ui_round_button.dart';
import '../providers/debt_list_provider.dart';
import '../widgets/debt_list_item.dart';

class DebtSearchScreen extends ConsumerStatefulWidget {
  const DebtSearchScreen({super.key});

  @override
  ConsumerState<DebtSearchScreen> createState() => _DebtSearchScreenState();
}

class _DebtSearchScreenState extends ConsumerState<DebtSearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';
  _SearchFilter _filter = _SearchFilter.semua;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncHutang =
        ref.watch(allDebtsByDirectionProvider(DebtDirection.hutangSaya));
    final asyncPiutang =
        ref.watch(allDebtsByDirectionProvider(DebtDirection.piutang));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenPadding,
                AppDimens.headerTop,
                AppDimens.screenPadding,
                AppDimens.mediumGap,
              ),
              child: Row(
                children: [
                  UiRoundButton(
                    key: const Key('debt-search-back'),
                    icon: Icons.arrow_back,
                    semanticLabel: 'Kembali',
                    onPressed: () => context.pop(),
                  ),
                  const SizedBox(width: AppDimens.mediumGap),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(AppDimens.inputRadius),
                        boxShadow: AppShadows.card,
                      ),
                      child: UiField(
                        key: const Key('debt-search-field'),
                        controller: _controller,
                        focusNode: _focusNode,
                        hint: 'Cari nama, nomor WA, atau catatan',
                        onChanged: (v) => setState(() => _query = v),
                        suffixIcon: _query.isEmpty
                            ? null
                            : UiRoundButton(
                                key: const Key('debt-search-clear'),
                                icon: Icons.close,
                                semanticLabel: 'Hapus teks',
                                onPressed: () {
                                  _controller.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.screenPadding,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final filters = _SearchFilter.values;
                  final jumlah = filters.length;
                  final lebarMaks = (constraints.maxWidth -
                          AppDimens.mediumGap * (jumlah - 1)) /
                      jumlah;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final entry in filters.asMap().entries) ...[
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: lebarMaks),
                          child: UiFilterChip(
                            key: Key('search-filter-${entry.value.name}'),
                            label: entry.value.label,
                            selected: _filter == entry.value,
                            onSelected: (_) =>
                                setState(() => _filter = entry.value),
                          ),
                        ),
                        if (entry.key < jumlah - 1)
                          const SizedBox(width: AppDimens.mediumGap),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: AppDimens.mediumGap),
            Expanded(
              child: RefreshOverlay(
                refreshing: (asyncHutang.isLoading && asyncHutang.hasValue) ||
                    (asyncPiutang.isLoading && asyncPiutang.hasValue),
                child: _buildBody(asyncHutang, asyncPiutang),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<List<DebtWithPayments>> asyncHutang,
    AsyncValue<List<DebtWithPayments>> asyncPiutang,
  ) {
    final pemuatanPertama =
        (asyncHutang.isLoading && !asyncHutang.hasValue) ||
            (asyncPiutang.isLoading && !asyncPiutang.hasValue);
    if (pemuatanPertama) {
      return const LoadingIndicator(message: 'Memuat catatan');
    }
    if (asyncHutang.hasError || asyncPiutang.hasError) {
      return const Center(child: Text('Gagal memuat catatan'));
    }
    final all = <DebtWithPayments>[...?asyncHutang.value, ...?asyncPiutang.value];
    final byFilter = switch (_filter) {
      _SearchFilter.semua => all,
      _SearchFilter.hutangSaya =>
        all.where((e) => e.debt.arah == DebtDirection.hutangSaya).toList(),
      _SearchFilter.piutang =>
        all.where((e) => e.debt.arah == DebtDirection.piutang).toList(),
    };
    final results = DebtSearchUtils.filter<DebtWithPayments>(
      items: byFilter,
      query: _query,
      nama: (e) => e.debt.nama,
      nomorWa: (e) => e.debt.nomorWa,
      catatan: (e) => e.debt.catatan,
      isDeleted: (e) => e.debt.deletedAt != null,
    );

    final teksJumlah = _query.trim().isEmpty
        ? '${results.length} catatan'
        : '${results.length} hasil untuk "$_query"';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.screenPadding,
          ),
          child: Text(
            teksJumlah,
            key: const Key('search-result-count'),
            style: AppTypography.secondary,
          ),
        ),
        const SizedBox(height: AppDimens.mediumGap),
        Expanded(
          child: results.isEmpty
              ? const UiEmptyState(title: 'Tidak ada hasil')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimens.screenPadding,
                    0,
                    AppDimens.screenPadding,
                    AppDimens.screenBottomPadding,
                  ),
                  itemCount: results.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppDimens.rowSpacing),
                  itemBuilder: (context, index) =>
                      DebtListItem(item: results[index]),
                ),
        ),
      ],
    );
  }
}

enum _SearchFilter {
  semua('Semua'),
  hutangSaya('Hutang saya'),
  piutang('Piutang');

  const _SearchFilter(this.label);
  final String label;
}

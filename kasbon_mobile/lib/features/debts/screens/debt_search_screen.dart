import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/debt_search_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_indicator.dart';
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
    final asyncHutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.hutangSaya));
    final asyncPiutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.piutang));

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('debt-search-field'),
          controller: _controller,
          focusNode: _focusNode,
          decoration: const InputDecoration(
            hintText: 'Cari nama, nomor WA, atau catatan',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final f in _SearchFilter.values)
                  ChoiceChip(
                    key: Key('search-filter-${f.name}'),
                    label: Text(f.label),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _buildBody(asyncHutang, asyncPiutang),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<List<DebtWithPayments>> asyncHutang,
    AsyncValue<List<DebtWithPayments>> asyncPiutang,
  ) {
    if (asyncHutang.isLoading || asyncPiutang.isLoading) {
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

    if (results.isEmpty) {
      return const EmptyState(
        message: 'Tidak ada hasil',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            '${results.length} hasil',
            key: const Key('search-result-count'),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: results.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => DebtListItem(item: results[index]),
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

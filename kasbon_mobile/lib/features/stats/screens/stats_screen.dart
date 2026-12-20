import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/stats_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/empty_state.dart';
import '../providers/stats_provider.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(statsPeriodProvider);
    final async = ref.watch(statsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: _PeriodeSelector(
              selected: period,
              onChanged: (value) =>
                  ref.read(statsPeriodProvider.notifier).state = value,
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const Center(
                child: Text('Gagal memuat statistik', style: AppTextStyles.body),
              ),
              data: (data) {
                if (data.items.isEmpty) {
                  return const EmptyState(
                    key: Key('stats-empty'),
                    message: 'Belum ada catatan. Tambahkan catatan untuk melihat statistik.',
                  );
                }
                return _StatsContent(data: data);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodeSelector extends StatelessWidget {
  const _PeriodeSelector({required this.selected, required this.onChanged});

  final StatsPeriod selected;
  final ValueChanged<StatsPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final period in StatsPeriod.values)
          ChoiceChip(
            key: Key('stats-period-${period.name}'),
            label: Text(_label(period)),
            selected: selected == period,
            onSelected: (_) => onChanged(period),
          ),
      ],
    );
  }

  String _label(StatsPeriod period) => switch (period) {
        StatsPeriod.minggu => 'Minggu',
        StatsPeriod.bulan => 'Bulan',
        StatsPeriod.tahun => 'Tahun',
      };
}

class _StatsContent extends StatelessWidget {
  const _StatsContent({required this.data});

  final StatsData data;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _DuaAngkaCard(
          diterima: data.pembayaran.diterima,
          dibayar: data.pembayaran.dibayar,
        ),
        const SizedBox(height: 12),
        _SisaCard(sisa: data.sisa),
        const SizedBox(height: 12),
        _TepatWaktuCard(summary: data.tepatWaktu),
        const SizedBox(height: 12),
        _PalingLamaCard(items: data.palingLama),
      ],
    );
  }
}

class _DuaAngkaCard extends StatelessWidget {
  const _DuaAngkaCard({required this.diterima, required this.dibayar});

  final int diterima;
  final int dibayar;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pembayaran periode ini', style: AppTextStyles.label),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Angka(
                  label: 'Diterima',
                  nominal: diterima,
                  color: AppColors.piutang,
                  keyName: 'stats-diterima',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Angka(
                  label: 'Dibayar',
                  nominal: dibayar,
                  color: AppColors.hutang,
                  keyName: 'stats-dibayar',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Angka extends StatelessWidget {
  const _Angka({
    required this.label,
    required this.nominal,
    required this.color,
    required this.keyName,
  });

  final String label;
  final int nominal;
  final Color color;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 4),
        Text(
          MoneyUtils.formatRupiah(nominal),
          key: Key(keyName),
          style: AppTextStyles.displayAmountSmall.copyWith(
            fontSize: 20,
            color: color,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
      ],
    );
  }
}

class _SisaCard extends StatelessWidget {
  const _SisaCard({required this.sisa});

  final OutstandingTotals sisa;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Piutang vs hutang saya', style: AppTextStyles.label),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Angka(
                  label: 'Sisa piutang',
                  nominal: sisa.piutang,
                  color: AppColors.piutang,
                  keyName: 'stats-sisa-piutang',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Angka(
                  label: 'Sisa hutang',
                  nominal: sisa.hutang,
                  color: AppColors.hutang,
                  keyName: 'stats-sisa-hutang',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Bar(
            key: const Key('stats-sisa-bar'),
            left: sisa.piutang,
            right: sisa.hutang,
          ),
        ],
      ),
    );
  }
}

class _TepatWaktuCard extends StatelessWidget {
  const _TepatWaktuCard({required this.summary});

  final TepatWaktuSummary summary;

  @override
  Widget build(BuildContext context) {
    final total = summary.totalLunas;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pembayaran tepat waktu', style: AppTextStyles.label),
          const SizedBox(height: 8),
          if (total == 0)
            const Text(
              key: Key('stats-tepat-waktu-kosong'),
              'Belum ada catatan lunas pada periode ini.',
              style: AppTextStyles.body,
            )
          else ...[
            Text(
              key: const Key('stats-tepat-waktu'),
              '${summary.tepatWaktu} dari $total catatan lunas',
              style: AppTextStyles.title,
            ),
            const SizedBox(height: 10),
            _Bar(
              key: const Key('stats-tepat-waktu-bar'),
              left: summary.tepatWaktu,
              right: total - summary.tepatWaktu,
            ),
          ],
        ],
      ),
    );
  }
}

class _PalingLamaCard extends StatelessWidget {
  const _PalingLamaCard({required this.items});

  final List<DebtWithPayments> items;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paling lama belum lunas', style: AppTextStyles.label),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Text(
              key: Key('stats-paling-lama-kosong'),
              'Semua catatan sudah lunas.',
              style: AppTextStyles.body,
            )
          else
            for (final item in items)
              ListTile(
                key: Key('stats-paling-lama-${item.debt.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  item.debt.nama,
                  style: AppTextStyles.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  'Pinjam ${DateUtilsApp.formatIsoDateDisplay(item.debt.tanggalPinjam)} · sisa ${MoneyUtils.formatRupiah(item.sisa)}',
                  style: AppTextStyles.caption,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.pushNamed(
                  RouteNames.debtDetail,
                  pathParameters: {'id': item.debt.id},
                ),
              ),
        ],
      ),
    );
  }
}

/// Bar proporsional sederhana (bukan paket grafik).
class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.left, required this.right});

  final int left;
  final int right;

  @override
  Widget build(BuildContext context) {
    final total = left + right;
    final leftFlex = total == 0 ? 1 : left;
    final rightFlex = total == 0 ? 1 : right;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            Expanded(
              flex: leftFlex,
              child: Container(color: AppColors.piutang),
            ),
            Expanded(
              flex: rightFlex,
              child: Container(color: AppColors.hutang),
            ),
          ],
        ),
      ),
    );
  }
}

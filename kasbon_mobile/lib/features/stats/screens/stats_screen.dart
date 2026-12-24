import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/utils/stats_utils.dart';
import '../../../models/debt_with_payments.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_empty_state.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_progress_bar.dart';
import '../../../widgets/ui_segmented_control.dart';
import '../providers/stats_provider.dart';
import '../../debts/widgets/debt_list_item.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(statsPeriodProvider);
    final async = ref.watch(statsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshOverlay(
          refreshing: async.isLoading && async.hasValue,
          child: Column(
            children: [
              const ScreenHeader(title: 'Statistik'),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.screenPadding,
                ),
                child: UiSegmentedControl(
                  labels: const ['Minggu', 'Bulan', 'Tahun'],
                  selectedIndex: StatsPeriod.values.indexOf(period),
                  itemKeys: const [
                    Key('stats-period-minggu'),
                    Key('stats-period-bulan'),
                    Key('stats-period-tahun'),
                  ],
                  onChanged: (index) =>
                      ref.read(statsPeriodProvider.notifier).state =
                          StatsPeriod.values[index],
                ),
              ),
              const SizedBox(height: AppDimens.mediumGap),
              Expanded(
                child: async.when(
                  skipLoadingOnReload: true,
                  loading: () =>
                      const LoadingIndicator(message: 'Memuat statistik'),
                  error: (_, _) => const Center(
                    child: Text(
                      'Gagal memuat statistik',
                      style: AppTypography.secondary,
                    ),
                  ),
                  data: (data) {
                    if (data.items.isEmpty) {
                      return const UiEmptyState(
                        key: Key('stats-empty'),
                        title: 'Belum ada catatan',
                        description: 'Tambahkan catatan untuk melihat statistik.',
                      );
                    }
                    return _StatsContent(data: data);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsContent extends StatelessWidget {
  const _StatsContent({required this.data});

  final StatsData data;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenPadding,
        AppDimens.mediumGap,
        AppDimens.screenPadding,
        AppDimens.screenBottomPadding,
      ),
      children: [
        _DuaAngkaCard(
          diterima: data.pembayaran.diterima,
          dibayar: data.pembayaran.dibayar,
        ),
        const SizedBox(height: AppDimens.cardGap),
        _SisaCard(sisa: data.sisa),
        const SizedBox(height: AppDimens.cardGap),
        _TepatWaktuCard(summary: data.tepatWaktu),
        const SizedBox(height: AppDimens.cardGap),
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
    return Row(
      children: [
        Expanded(
          child: UiCard(
            child: _Angka(
              label: 'Diterima',
              nominal: diterima,
              color: AppColors.piutang,
              keyName: 'stats-diterima',
            ),
          ),
        ),
        const SizedBox(width: AppDimens.heroGap),
        Expanded(
          child: UiCard(
            child: _Angka(
              label: 'Dibayar',
              nominal: dibayar,
              color: AppColors.hutang,
              keyName: 'stats-dibayar',
            ),
          ),
        ),
      ],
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTypography.secondary),
        const SizedBox(height: AppDimens.tinyGap),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            MoneyUtils.formatRupiah(nominal),
            key: Key(keyName),
            style: AppTypography.listAmount.copyWith(
              fontSize: 18,
              color: color,
            ),
            maxLines: 1,
          ),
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
    final terbesar = sisa.piutang > sisa.hutang ? sisa.piutang : sisa.hutang;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Piutang vs hutang saya',
            style: AppTypography.listName,
          ),
          const SizedBox(height: AppDimens.heroGap),
          Column(
            key: const Key('stats-sisa-bar'),
            children: [
              _SisaBaris(
                label: 'Sisa piutang',
                nominal: sisa.piutang,
                color: AppColors.piutang,
                keyName: 'stats-sisa-piutang',
                value: terbesar == 0 ? 0 : sisa.piutang / terbesar,
              ),
              const SizedBox(height: AppDimens.cardPadding),
              _SisaBaris(
                label: 'Sisa hutang',
                nominal: sisa.hutang,
                color: AppColors.hutang,
                keyName: 'stats-sisa-hutang',
                value: terbesar == 0 ? 0 : sisa.hutang / terbesar,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SisaBaris extends StatelessWidget {
  const _SisaBaris({
    required this.label,
    required this.nominal,
    required this.color,
    required this.keyName,
    required this.value,
  });

  final String label;
  final int nominal;
  final Color color;
  final String keyName;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: AppTypography.secondary),
            const Spacer(),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  MoneyUtils.formatRupiah(nominal),
                  key: Key(keyName),
                  style: AppTypography.fieldContent.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimens.mediumGap),
        UiProgressBar(
          value: value,
          color: color,
          semanticLabel: label,
        ),
      ],
    );
  }
}

class _TepatWaktuCard extends StatelessWidget {
  const _TepatWaktuCard({required this.summary});

  final TepatWaktuSummary summary;

  @override
  Widget build(BuildContext context) {
    final total = summary.totalLunas;
    return UiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembayaran tepat waktu',
            style: AppTypography.listName,
          ),
          const SizedBox(height: AppDimens.mediumGap),
          if (total == 0)
            const Text(
              key: Key('stats-tepat-waktu-kosong'),
              'Belum ada catatan lunas pada periode ini.',
              style: AppTypography.secondary,
            )
          else ...[
            Text(
              key: const Key('stats-tepat-waktu'),
              '${summary.tepatWaktu} dari $total catatan lunas',
              style: AppTypography.secondary,
            ),
            const SizedBox(height: AppDimens.mediumGap),
            UiProgressBar(
              key: const Key('stats-tepat-waktu-bar'),
              value: summary.tepatWaktu / total,
              color: AppColors.piutang,
              semanticLabel: 'Pembayaran tepat waktu',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Paling lama belum lunas', style: AppTypography.sectionTitle),
        const SizedBox(height: AppDimens.mediumGap),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppDimens.mediumGap),
            child: Text(
              key: Key('stats-paling-lama-kosong'),
              'Semua catatan sudah lunas.',
              style: AppTypography.secondary,
            ),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimens.rowSpacing),
              child: DebtListItem(
                key: Key('stats-paling-lama-${item.debt.id}'),
                item: item,
              ),
            ),
      ],
    );
  }
}

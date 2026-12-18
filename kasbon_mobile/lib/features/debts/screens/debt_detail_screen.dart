import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/section_title.dart';
import '../providers/debt_detail_provider.dart';
import '../providers/payment_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/debt_progress_card.dart';
import '../widgets/payment_form_sheet.dart';
import '../widgets/payment_history_list.dart';

class DebtDetailScreen extends ConsumerWidget {
  const DebtDetailScreen({super.key, required this.debtId});

  final String debtId;

  Future<void> _aksiMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    if (value == 'edit') {
      context.goNamed(
        RouteNames.debtForm,
        queryParameters: {'id': debtId},
      );
      return;
    }

    if (value == 'lunas') {
      final ok = await showConfirmDialog(
        context: context,
        title: 'Tandai lunas',
        message: 'Buat pembayaran sebesar sisa pada tanggal hari ini?',
        confirmLabel: 'Tandai lunas',
      );
      if (ok == true && context.mounted) {
        await ref.read(paymentActionProvider.notifier).tandaiLunas(debtId);
      }
      return;
    }

    if (value == 'hapus') {
      final ok = await showConfirmDialog(
        context: context,
        title: 'Hapus catatan',
        message: 'Catatan dan seluruh pembayarannya akan dihapus. Lanjutkan?',
        confirmLabel: 'Hapus',
      );
      if (ok == true && context.mounted) {
        await ref.read(debtDetailProvider(debtId).notifier).hapus();
        if (context.mounted) context.go(RoutePaths.debts);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(debtDetailProvider(debtId));
    final riwayat = ref.watch(paymentHistoryProvider(debtId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail catatan'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) => _aksiMenu(context, ref, value),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'lunas', child: Text('Tandai lunas')),
              PopupMenuItem(value: 'hapus', child: Text('Hapus')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: detail.when(
          data: (item) {
            if (item == null) {
              return const Center(child: Text('Catatan tidak ditemukan'));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                DebtProgressCard(item: item),
                const SizedBox(height: 24),
                const SectionTitle(title: 'Riwayat pembayaran'),
                const SizedBox(height: 8),
                riwayat.when(
                  data: (payments) =>
                      PaymentHistoryList(payments: payments),
                  loading: () => const LoadingIndicator(),
                  error: (_, _) =>
                      const Text('Gagal memuat riwayat pembayaran'),
                ),
              ],
            );
          },
          loading: () => const LoadingIndicator(message: 'Memuat detail'),
          error: (_, _) => const Center(child: Text('Gagal memuat detail')),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: detail.when(
            data: (item) => AppButton(
              label: 'Catat pembayaran',
              onPressed: item == null || item.sisa <= 0
                  ? null
                  : () => showPaymentFormSheet(
                        context: context,
                        debtId: debtId,
                        sisa: item.sisa,
                      ),
            ),
            loading: () => const SizedBox(height: 44),
            error: (_, _) => const SizedBox(height: 44),
          ),
        ),
      ),
    );
  }
}

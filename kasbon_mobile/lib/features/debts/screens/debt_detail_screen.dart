import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/service_providers.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/whatsapp_api.dart';
import '../../../models/enums/debt_direction.dart';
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
      context.pushNamed(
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
        if (context.mounted) context.pop();
      }
    }
  }

  Future<void> _bukaWhatsapp(
    BuildContext context,
    WidgetRef ref,
    String nomor, {
    String? pesan,
  }) async {
    final berhasil = await ref
        .read(whatsappServiceProvider)
        .buka(nomor, pesan: pesan);
    if (!berhasil && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp tidak dapat dibuka')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(debtDetailProvider(debtId));
    final riwayat = ref.watch(paymentHistoryProvider(debtId));
    final settings = ref.watch(appSettingsProvider).valueOrNull;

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
                const SizedBox(height: 16),
                _TombolWhatsapp(
                  arah: item.debt.arah,
                  onTekan: item.debt.nomorWa == null ||
                          item.debt.nomorWa!.trim().isEmpty
                      ? null
                      : () {
                          final template = item.debt.arah == DebtDirection.piutang
                              ? settings?.waTemplatePiutang
                              : settings?.waTemplateHutang;
                          final pesan = WhatsappUtils.buildPesan(
                            item,
                            template: template,
                          );
                          _bukaWhatsapp(
                            context,
                            ref,
                            item.debt.nomorWa!,
                            pesan: pesan,
                          );
                        },
                ),
                if (item.debt.nomorWa == null ||
                    item.debt.nomorWa!.trim().isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Nomor WhatsApp belum diisi.',
                      style: AppTextStyles.caption,
                    ),
                  ),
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

class _TombolWhatsapp extends StatelessWidget {
  const _TombolWhatsapp({
    required this.arah,
    required this.onTekan,
  });

  final DebtDirection arah;
  final VoidCallback? onTekan;

  @override
  Widget build(BuildContext context) {
    final label = arah == DebtDirection.piutang
        ? 'Kirim pengingat via WhatsApp'
        : 'Hubungi via WhatsApp';
    return AppButton(
      key: const Key('detail-whatsapp'),
      label: label,
      isOutlined: true,
      onPressed: onTekan,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/service_providers.dart';
import '../../../core/services/whatsapp_api.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../models/enums/debt_status.dart';
import '../../../models/debt_with_payments.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/section_title.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_progress_bar.dart';
import '../../../widgets/ui_round_button.dart';
import '../providers/debt_detail_provider.dart';
import '../providers/payment_provider.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/payment_form_sheet.dart';




class DebtDetailScreen extends ConsumerWidget {
  const DebtDetailScreen({super.key, required this.debtId});

  final String debtId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDetail = ref.watch(debtDetailProvider(debtId));

    return Scaffold(
      backgroundColor: AppColors.krem,
      body: SafeArea(
        child: RefreshOverlay(
          refreshing: asyncDetail.isLoading && asyncDetail.hasValue,
          child: asyncDetail.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingIndicator(),
            error: (e, _) => Center(child: Text('Gagal memuat detail: $e')),
            data: (item) {
              if (item == null) {
                return const Center(child: Text('Catatan tidak ditemukan'));
              }
              return _DetailBody(item: item, debtId: debtId);
            },
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.item, required this.debtId});

  final DebtWithPayments item;
  final String debtId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debt = item.debt;
    final isPiutang = debt.arah == DebtDirection.piutang;
    final adaNomor = (debt.nomorWa ?? '').isNotEmpty;
    final labelWa =
        isPiutang ? 'Kirim pengingat via WhatsApp' : 'Hubungi via WhatsApp';
    final isLunas = item.status == DebtStatus.lunas;

    return Column(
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
                icon: Icons.arrow_back,
                semanticLabel: 'Kembali',
                onPressed: () => context.pop(),
              ),
              const Spacer(),
              UiRoundButton(
                icon: Icons.more_horiz,
                semanticLabel: 'Menu',
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  useRootNavigator: true,
                  useSafeArea: true,
                  backgroundColor: Colors.transparent,
                  isScrollControlled: true,
                  builder: (_) => _DetailMenuSheet(debtId: debtId, item: item),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenPadding,
              0,
              AppDimens.screenPadding,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeroDetail(item: item),
                const SizedBox(height: AppDimens.sectionGap),
                const SectionTitle(title: 'Riwayat pembayaran'),
                const SizedBox(height: 10),
                _RiwayatPembayaran(item: item),
                const SizedBox(height: AppDimens.sectionGap),
                const SectionTitle(title: 'Info catatan'),
                const SizedBox(height: 10),
                _InfoCard(item: item),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenPadding,
              8,
              AppDimens.screenPadding,
              12,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isLunas)
                  UiButton(
                    label: 'Catat pembayaran',
                    onPressed: () => showPaymentFormSheet(
                      context: context,
                      debtId: debtId,
                      tanggalPinjam: debt.tanggalPinjam,
                      sisa: item.sisa,
                    ),
                  ),
                if (!isLunas) const SizedBox(height: 10),
                UiButton(
                  key: const Key('detail-whatsapp'),
                  label: labelWa,
                  variant: UiButtonVariant.secondary,
                  onPressed: adaNomor
                      ? () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final settings =
                              await ref.read(appSettingsProvider.future);
                          final template = debt.arah == DebtDirection.piutang
                              ? settings.waTemplatePiutang
                              : settings.waTemplateHutang;
                          final pesan = WhatsappUtils.buildPesan(
                            item,
                            template: template,
                          );
                          final ok =
                              await ref.read(whatsappServiceProvider).buka(
                                    debt.nomorWa!,
                                    pesan: pesan,
                                  );
                          if (!ok) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('WhatsApp tidak tersedia'),
                              ),
                            );
                          }
                        }
                      : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroDetail extends StatelessWidget {
  const _HeroDetail({required this.item});
  final DebtWithPayments item;

  String get _statusText {
    final debt = item.debt;
    final arahLabel =
        debt.arah == DebtDirection.piutang ? 'Piutang' : 'Hutang saya';
    if (item.status == DebtStatus.lunas) return '$arahLabel · lunas';
    final today = DateUtilsApp.todayJakarta();
    final due = DateUtilsApp.parseIsoDate(debt.jatuhTempo);
    final diff = due.difference(today).inDays;
    if (diff < 0) return '$arahLabel · terlambat ${diff.abs()} hari';
    if (diff == 0) return '$arahLabel · jatuh tempo hari ini';
    return '$arahLabel · jatuh tempo $diff hari lagi';
  }

  String get _inisial {
    final parts = item.debt.nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first.characters.first.toUpperCase();
    final last =
        parts.length > 1 ? parts.last.characters.first.toUpperCase() : '';
    return '$first$last';
  }

  @override
  Widget build(BuildContext context) {
    final debt = item.debt;
    final labelSisa = debt.arah == DebtDirection.hutangSaya
        ? 'Sisa yang harus Anda bayar'
        : 'Sisa yang harus dibayar';
    final progress = debt.nominalTotal <= 0
        ? 0.0
        : (item.totalBayar / debt.nominalTotal).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimens.heroPadding),
      decoration: BoxDecoration(
        color: AppColors.arang,
        borderRadius: BorderRadius.circular(AppDimens.heroRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: AppDimens.avatarSize,
                height: AppDimens.avatarSize,
                decoration: const BoxDecoration(
                  color: AppColors.avatar1Bg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  _inisial,
                  style: AppTypography.pill.copyWith(
                    fontSize: AppDimens.avatarFontSize,
                    color: AppColors.avatar1Teks,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.nama,
                      style: AppTypography.listName.copyWith(
                        fontSize: 17,
                        color: AppColors.putih,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _statusText,
                      style: AppTypography.secondary.copyWith(
                        color: AppColors.teksAtasGelapSekunder,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            labelSisa,
            style: AppTypography.secondary.copyWith(
              fontSize: 13,
              color: AppColors.teksAtasGelapSekunder,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              MoneyUtils.formatRupiah(item.sisa),
              style: AppTypography.heroAmount.copyWith(fontSize: 34),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 14),
          UiProgressBar(
            value: progress,
            color: AppColors.emas,
            trackColor: AppColors.putih.withValues(alpha: 0.15),
            semanticLabel: 'Progres pembayaran',
          ),
          const SizedBox(height: 8),
          Text(
            'Terbayar ${MoneyUtils.formatRupiah(item.totalBayar)} dari ${MoneyUtils.formatRupiah(debt.nominalTotal)}',
            style: AppTypography.secondary.copyWith(
              fontSize: 13,
              color: AppColors.teksAtasGelapSekunder,
            ),
          ),
        ],
      ),
    );
  }
}

class _RiwayatPembayaran extends StatelessWidget {
  const _RiwayatPembayaran({required this.item});
  final DebtWithPayments item;

  @override
  Widget build(BuildContext context) {
    if (item.payments.isEmpty) {
      return UiCard(
        child: Text(
          'Belum ada pembayaran',
          style: AppTypography.secondary.copyWith(fontSize: 13),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < item.payments.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _PaymentRow(
            index: item.payments.length - i,
            tanggal: item.payments[i].tanggal,
            nominal: item.payments[i].nominal,
          ),
        ],
      ],
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({
    required this.index,
    required this.tanggal,
    required this.nominal,
  });

  final int index;
  final String tanggal;
  final int nominal;

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cicilan $index',
                  style: AppTypography.listName.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  DateUtilsApp.formatIsoDateDisplay(tanggal),
                  style: AppTypography.secondary.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            MoneyUtils.formatRupiah(nominal),
            style: AppTypography.listAmount.copyWith(
              fontSize: 15,
              color: AppColors.piutang,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.item});
  final DebtWithPayments item;

  @override
  Widget build(BuildContext context) {
    final debt = item.debt;
    final rows = <_InfoRowData>[
      _InfoRowData(
        'Tanggal pinjam',
        DateUtilsApp.formatIsoDateDisplay(debt.tanggalPinjam),
      ),
      _InfoRowData(
        'Jatuh tempo',
        DateUtilsApp.formatIsoDateDisplay(debt.jatuhTempo),
      ),
      if ((debt.catatan ?? '').trim().isNotEmpty)
        _InfoRowData('Catatan', debt.catatan!.trim()),
      if ((debt.nomorWa ?? '').trim().isNotEmpty)
        _InfoRowData('Nomor WhatsApp', debt.nomorWa!.trim()),
    ];

    return UiCard(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 4,
                  child: Text(rows[i].label, style: AppTypography.secondary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 6,
                  child: Text(
                    rows[i].value,
                    style: AppTypography.fieldContent.copyWith(fontSize: 14),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            if (i != rows.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1, color: AppColors.garis),
              ),
          ],
        ],
      ),
    );
  }
}

class _InfoRowData {
  const _InfoRowData(this.label, this.value);
  final String label;
  final String value;
}

class _DetailMenuSheet extends ConsumerStatefulWidget {
  const _DetailMenuSheet({required this.debtId, required this.item});
  final String debtId;
  final DebtWithPayments item;

  @override
  ConsumerState<_DetailMenuSheet> createState() => _DetailMenuSheetState();
}

class _DetailMenuSheetState extends ConsumerState<_DetailMenuSheet> {
  bool _markingLunas = false;

  Future<void> _tandaiLunas() async {
    if (_markingLunas) return;
    setState(() => _markingLunas = true);
    final ok = await ref
        .read(paymentActionProvider.notifier)
        .tandaiLunas(widget.debtId);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _markingLunas = false);
      final pesan = ref.read(paymentActionProvider).error;
      if (pesan != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(pesan)));
      }
    }
  }

  Future<void> _hapus() async {
    final nama = widget.item.debt.nama;
    final nominal = MoneyUtils.formatRupiah(widget.item.debt.nominalTotal);
    final ok = await showConfirmDialog(
      context: context,
      title: 'Hapus catatan?',
      message:
          'Catatan "$nama" senilai $nominal akan dihapus. Tindakan ini tidak bisa dibatalkan.',
      confirmLabel: 'Hapus',
      onConfirm: () async {
        await ref.read(debtDetailProvider(widget.debtId).notifier).hapus();
      },
    );
    if (!mounted) return;
    if (ok == true) {
      Navigator.of(context).pop();
      if (mounted) context.go(RoutePaths.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLunas = widget.item.status == DebtStatus.lunas;
    final disabled = _markingLunas;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.putih,
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.garis,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _MenuRow(
                icon: Icons.edit_outlined,
                label: 'Edit catatan',
                onTap: disabled
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        context.pushNamed(RouteNames.debtForm,
                            queryParameters: {'id': widget.debtId});
                      },
              ),
              _MenuRow(
                icon: Icons.check_circle_outline,
                label: 'Tandai lunas',
                trailing: _markingLunas
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.arang,
                        ),
                      )
                    : null,
                onTap: (disabled || isLunas) ? null : _tandaiLunas,
              ),
              _MenuRow(
                icon: Icons.delete_outline,
                label: 'Hapus catatan',
                color: AppColors.hutang,
                onTap: disabled ? null : _hapus,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        onTap == null ? AppColors.abuTeks : (color ?? AppColors.teksUtama);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              Icon(icon, size: 22, color: effectiveColor),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.listName.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: effectiveColor,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

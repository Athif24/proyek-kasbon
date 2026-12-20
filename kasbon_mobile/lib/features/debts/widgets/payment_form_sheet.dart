import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/money_utils.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_field.dart';
import '../providers/payment_provider.dart';

Future<void> showPaymentFormSheet({
  required BuildContext context,
  required String debtId,
  required int sisa,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _PaymentFormSheet(debtId: debtId, sisa: sisa),
  );
}

class _PaymentFormSheet extends ConsumerStatefulWidget {
  const _PaymentFormSheet({required this.debtId, required this.sisa});

  final String debtId;
  final int sisa;

  @override
  ConsumerState<_PaymentFormSheet> createState() => _PaymentFormSheetState();
}

class _PaymentFormSheetState extends ConsumerState<_PaymentFormSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    final error = PaymentActionNotifier.validasiNominal(_controller.text, widget.sisa);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final nominal = MoneyUtils.parseRupiah(_controller.text);
    final ok = await ref.read(paymentActionProvider.notifier).catatPembayaran(
          widget.debtId,
          nominal,
        );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      final pesan = ref.read(paymentActionProvider).error;
      if (pesan != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(paymentActionProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.putih,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                Text(
                  'Catat pembayaran',
                  style: AppTypography.sectionTitle.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Sisa: ${MoneyUtils.formatRupiah(widget.sisa)}',
                  style: AppTypography.secondary.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 16),
                UiField(
                  key: const Key('payment-nominal'),
                  label: 'Nominal',
                  hint: 'Rp 0',
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      _error!,
                      style: AppTypography.secondary.copyWith(color: AppColors.hutang, fontSize: 12),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Tanggal pembayaran mengikuti hari ini (perilaku existing) - ditampilkan informatif.
                Text('Tanggal', style: AppTypography.fieldLabel),
                const SizedBox(height: 6),
                Container(
                  height: AppDimens.fieldHeight,
                  padding: const EdgeInsets.symmetric(horizontal: AppDimens.fieldPaddingHorizontal),
                  decoration: BoxDecoration(
                    color: AppColors.krem,
                    borderRadius: BorderRadius.circular(AppDimens.inputRadius),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _tanggalHariIniLabel(),
                    style: AppTypography.fieldContent,
                  ),
                ),
                const SizedBox(height: 20),
                UiButton(
                  label: 'Simpan pembayaran',
                  isLoading: actionState.isSaving,
                  onPressed: actionState.isSaving ? null : _simpan,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _tanggalHariIniLabel() {
    final now = DateTime.now();
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${now.day} ${bulan[now.month - 1]} ${now.year}';
  }
}

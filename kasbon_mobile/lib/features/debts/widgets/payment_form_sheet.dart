import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_utils.dart';
import '../../../widgets/app_button.dart';
import '../providers/payment_provider.dart';

Future<void> showPaymentFormSheet({
  required BuildContext context,
  required String debtId,
  required int sisa,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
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

    final berhasil = await ref.read(paymentActionProvider.notifier).catatPembayaran(
          widget.debtId,
          MoneyUtils.parseRupiah(_controller.text),
        );
    if (berhasil && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(paymentActionProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Catat pembayaran', style: AppTextStyles.title),
          const SizedBox(height: 4),
          Text(
            'Sisa ${MoneyUtils.formatRupiah(widget.sisa)}',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('payment-nominal'),
            controller: _controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Nominal pembayaran',
              prefixText: 'Rp ',
              errorText: _error ?? actionState.error,
            ),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Simpan pembayaran',
            isLoading: actionState.isSaving,
            onPressed: actionState.isSaving ? null : _simpan,
          ),
        ],
      ),
    );
  }
}

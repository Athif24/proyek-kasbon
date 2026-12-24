import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../widgets/ui_button.dart';

/// Dialog konfirmasi kustom (sesuai desain).
/// [onConfirm] dijalankan saat tombol konfirmasi ditekan; dialog menutup
/// setelah selesai. Saat proses berjalan, tombol menampilkan loading dan
/// kedua tombol nonaktif.
Future<bool?> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  Future<void> Function()? onConfirm,
  UiButtonVariant confirmVariant = UiButtonVariant.danger,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      return _ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        onConfirm: onConfirm,
        confirmVariant: confirmVariant,
      );
    },
  );
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.onConfirm,
    this.confirmVariant = UiButtonVariant.danger,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Future<void> Function()? onConfirm;
  final UiButtonVariant confirmVariant;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  bool _loading = false;

  Future<void> _handleConfirm() async {
    if (_loading) return;
    if (widget.onConfirm == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _loading = true);
    try {
      await widget.onConfirm!();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        Navigator.of(context).pop(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.putih,
          borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: AppTypography.sectionTitle.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              widget.message,
              style: AppTypography.secondary.copyWith(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final tombol = UiButton(
                  label: 'Batal',
                  variant: UiButtonVariant.secondary,
                  onPressed: _loading ? null : () => Navigator.of(context).pop(false),
                );
                final konfirmasi = UiButton(
                  label: widget.confirmLabel,
                  variant: widget.confirmVariant,
                  isLoading: _loading,
                  onPressed: _loading ? null : _handleConfirm,
                );
                if (constraints.maxWidth < 260) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      tombol,
                      const SizedBox(height: 12),
                      konfirmasi,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: tombol),
                    const SizedBox(width: 12),
                    Expanded(child: konfirmasi),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

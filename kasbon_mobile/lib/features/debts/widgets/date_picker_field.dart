import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_utils.dart';

/// Field tanggal kustom (label di atas, box 48) yang memakai showDatePicker bawaan.
class DatePickerField extends StatelessWidget {
  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? errorText;

  Future<void> _pilih(BuildContext context) async {
    final now = DateUtilsApp.todayJakarta();
    final hasil = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
      helpText: 'Pilih tanggal',
      cancelText: 'Batal',
      confirmText: 'Simpan',
    );
    if (hasil != null) {
      onChanged(DateTime(hasil.year, hasil.month, hasil.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTypography.fieldLabel),
        const SizedBox(height: 6),
        Semantics(
          button: true,
          label: label,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppDimens.inputRadius),
            onTap: () => _pilih(context),
            child: Container(
              height: AppDimens.fieldHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.fieldPaddingHorizontal,
              ),
              decoration: BoxDecoration(
                color: AppColors.krem,
                borderRadius: BorderRadius.circular(AppDimens.inputRadius),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      DateUtilsApp.formatDisplayDate(value),
                      style: AppTypography.fieldContent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppColors.teksSekunder,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              errorText!,
              style: AppTypography.secondary.copyWith(
                color: AppColors.hutang,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/utils/date_utils.dart';

/// Field tanggal yang memakai showDatePicker bawaan (lokal Indonesia via MaterialApp).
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
    return SizedBox(
      height: 56,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: InkWell(
          key: key == null ? null : Key('${key!.toString()}-tap'),
          onTap: () => _pilih(context),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              DateUtilsApp.formatDisplayDate(value),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';

const List<String> _namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Date picker sederhana berbahasa Indonesia tanpa paket tambahan.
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
    final hasil = await showDialog<DateTime>(
      context: context,
      builder: (context) => _DialogTanggal(initial: value),
    );
    if (hasil != null) onChanged(hasil);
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
          onTap: () => _pilih(context),
          child: Text(
            DateUtilsApp.formatDisplayDate(value),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ),
    );
  }
}

class _DialogTanggal extends StatefulWidget {
  const _DialogTanggal({required this.initial});

  final DateTime initial;

  @override
  State<_DialogTanggal> createState() => _DialogTanggalState();
}

class _DialogTanggalState extends State<_DialogTanggal> {
  late int _tahun;
  late int _bulan;
  late int _hari;

  @override
  void initState() {
    super.initState();
    _tahun = widget.initial.year;
    _bulan = widget.initial.month;
    _hari = widget.initial.day;
  }

  List<int> get _tahunOptions {
    final sekarang = DateUtilsApp.todayJakarta().year;
    return List<int>.generate(21, (index) => sekarang - 10 + index);
  }

  int get _maksHari => DateTime(_tahun, _bulan + 1, 0).day;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pilih tanggal'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _tahun,
            decoration: const InputDecoration(labelText: 'Tahun'),
            items: [
              for (final tahun in _tahunOptions)
                DropdownMenuItem(value: tahun, child: Text('$tahun')),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _tahun = value;
                if (_hari > _maksHari) _hari = _maksHari;
              });
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _bulan,
            decoration: const InputDecoration(labelText: 'Bulan'),
            items: [
              for (var i = 1; i <= 12; i++)
                DropdownMenuItem(value: i, child: Text(_namaBulan[i - 1])),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _bulan = value;
                if (_hari > _maksHari) _hari = _maksHari;
              });
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _hari,
            decoration: const InputDecoration(labelText: 'Hari'),
            items: [
              for (var i = 1; i <= _maksHari; i++)
                DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _hari = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        SizedBox(
          height: AppTheme.minTouchTarget,
          child: ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(DateTime(_tahun, _bulan, _hari));
            },
            child: const Text('Simpan'),
          ),
        ),
      ],
    );
  }
}

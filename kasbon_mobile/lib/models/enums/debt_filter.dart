import 'debt_status.dart';

enum DebtFilter {
  belumLunas('Belum lunas'),
  terlambat('Terlambat'),
  lunas('Lunas');

  const DebtFilter(this.label);

  final String label;

  bool matches(DebtStatus status) {
    switch (this) {
      case DebtFilter.belumLunas:
        return status != DebtStatus.lunas;
      case DebtFilter.terlambat:
        return status == DebtStatus.terlambat;
      case DebtFilter.lunas:
        return status == DebtStatus.lunas;
    }
  }
}

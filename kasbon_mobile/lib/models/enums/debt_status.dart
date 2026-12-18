enum DebtStatus {
  aktif('Aktif'),
  terlambat('Terlambat'),
  lunas('Lunas');

  const DebtStatus(this.label);

  final String label;
}

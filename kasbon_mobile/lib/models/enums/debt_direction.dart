enum DebtDirection {
  hutangSaya('hutang_saya', 'Hutang saya'),
  piutang('piutang', 'Piutang');

  const DebtDirection(this.value, this.label);

  final String value;
  final String label;

  static DebtDirection fromValue(String value) {
    return DebtDirection.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DebtDirection.hutangSaya,
    );
  }
}

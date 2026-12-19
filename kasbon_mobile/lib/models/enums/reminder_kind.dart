enum ReminderKind {
  h3(3, 'H-3'),
  h1(1, 'H-1'),
  h0(0, 'Hari H');

  const ReminderKind(this.hariSebelum, this.label);

  final int hariSebelum;
  final String label;
}

class Payment {
  const Payment({
    required this.id,
    required this.debtId,
    required this.nominal,
    required this.tanggal,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.isDirty,
  });

  final String id;
  final String debtId;
  final int nominal;
  final String tanggal; // ISO date yyyy-MM-dd
  final String createdAt; // ISO datetime UTC
  final String updatedAt; // ISO datetime UTC
  final String? deletedAt;
  final bool isDirty;
}

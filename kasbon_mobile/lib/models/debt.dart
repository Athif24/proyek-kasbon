import 'enums/debt_direction.dart';

class Debt {
  const Debt({
    required this.id,
    required this.arah,
    required this.nama,
    required this.nomorWa,
    required this.nominalTotal,
    required this.tanggalPinjam,
    required this.jatuhTempo,
    required this.catatan,
    required this.pengingatH3,
    required this.pengingatH1,
    required this.pengingatH0,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.isDirty,
  });

  final String id;
  final DebtDirection arah;
  final String nama;
  final String? nomorWa;
  final int nominalTotal;
  final String tanggalPinjam; // ISO date yyyy-MM-dd
  final String jatuhTempo; // ISO date yyyy-MM-dd
  final String? catatan;
  final bool pengingatH3;
  final bool pengingatH1;
  final bool pengingatH0;
  final String createdAt; // ISO datetime UTC
  final String updatedAt; // ISO datetime UTC
  final String? deletedAt;
  final bool isDirty;
}

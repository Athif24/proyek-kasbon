import 'enums/debt_direction.dart';

/// Data input form catatan yang dikirim ke repository.
class DebtInput {
  const DebtInput({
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
  });

  final DebtDirection arah;
  final String nama;
  final String nomorWa;
  final int nominalTotal;
  final DateTime tanggalPinjam;
  final DateTime jatuhTempo;
  final String catatan;
  final bool pengingatH3;
  final bool pengingatH1;
  final bool pengingatH0;
}

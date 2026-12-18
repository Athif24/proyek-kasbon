import 'debt.dart';
import 'enums/debt_status.dart';
import 'payment.dart';

/// Gabungan catatan dengan total pembayaran, sisa, dan status yang dihitung.
class DebtWithPayments {
  const DebtWithPayments({
    required this.debt,
    required this.payments,
    required this.totalBayar,
    required this.sisa,
    required this.status,
    required this.progres,
  });

  final Debt debt;
  final List<Payment> payments;
  final int totalBayar;
  final int sisa;
  final DebtStatus status;

  /// 0.0 - 1.0. Bukan nilai uang.
  final double progres;
}

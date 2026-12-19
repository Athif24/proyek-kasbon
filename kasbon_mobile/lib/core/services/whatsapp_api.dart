import 'dart:developer' as developer;

import 'package:url_launcher/url_launcher.dart';

import '../utils/money_utils.dart';
import '../utils/date_utils.dart';
import '../utils/phone_utils.dart';
import '../../models/debt_with_payments.dart';

/// Builder murni: mudah diuji tanpa plugin.
class WhatsappUtils {
  WhatsappUtils._();

  static String buildPesanPengingat(DebtWithPayments item) {
    final nominal = MoneyUtils.formatRupiah(item.sisa);
    final tanggal = DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo);
    return 'Halo ${item.debt.nama}, mengingatkan pinjaman sebesar '
        '$nominal yang jatuh tempo pada $tanggal. Terima kasih.';
  }

  static Uri buildUri(String nomor, {String? pesan}) {
    final target = PhoneUtils.normalizeTo62(nomor);
    if (target.isEmpty) {
      throw ArgumentError.value(nomor, 'nomor', 'Nomor WhatsApp kosong');
    }
    if (pesan == null || pesan.trim().isEmpty) {
      return Uri.https('wa.me', '/$target');
    }
    return Uri.https('wa.me', '/$target', {'text': pesan});
  }
}

abstract class WhatsappApi {
  Future<bool> buka(String nomor, {String? pesan});
}

class WhatsappService implements WhatsappApi {
  @override
  Future<bool> buka(String nomor, {String? pesan}) async {
    try {
      return await launchUrl(
        WhatsappUtils.buildUri(nomor, pesan: pesan),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      developer.log('WhatsApp tidak tersedia: $error', name: 'kasbon');
      return false;
    }
  }
}

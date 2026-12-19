import 'dart:developer' as developer;

import 'package:url_launcher/url_launcher.dart';

import '../settings/app_settings.dart';
import '../utils/date_utils.dart';
import '../utils/money_utils.dart';
import '../utils/phone_utils.dart';
import '../utils/whatsapp_template_utils.dart';
import '../../models/debt_with_payments.dart';
import '../../models/enums/debt_direction.dart';

/// Builder murni: mudah diuji tanpa plugin.
class WhatsappUtils {
  WhatsappUtils._();

  /// Pesan pengingat piutang (bawaan lama) tetap tersedia untuk kompatibilitas.
  static String buildPesanPengingat(
    DebtWithPayments item, {
    String? template,
  }) {
    return buildPesan(item, template: template);
  }

  static String buildPesan(
    DebtWithPayments item, {
    String? template,
  }) {
    final nominal = MoneyUtils.formatRupiah(item.sisa);
    final tanggal = DateUtilsApp.formatIsoDateDisplay(item.debt.jatuhTempo);
    final pola = (template == null || template.trim().isEmpty)
        ? (item.debt.arah == DebtDirection.piutang
            ? AppSettingDefaults.waTemplatePiutang
            : AppSettingDefaults.waTemplateHutang)
        : template;
    return WhatsappTemplateUtils.render(
      pola,
      nama: item.debt.nama,
      nominal: nominal,
      tanggal: tanggal,
    );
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

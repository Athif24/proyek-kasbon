import 'package:flutter_contacts/flutter_contacts.dart';

import '../utils/phone_utils.dart';
import 'notification_api.dart';

/// Hasil pilihan kontak yang sudah dinormalisasi nomornya.
class ContactInfo {
  const ContactInfo({required this.nama, required this.nomor});

  final String nama;
  final String nomor;
}

abstract class ContactApi {
  /// Izin diminta dari sini, dipanggil hanya saat tombol Kontak ditekan.
  Future<bool> requestPermission();

  /// Cari berdasarkan nama atau nomor. Tidak menyimpan data kontak.
  Future<List<ContactInfo>> cari(String query);
}

class ContactService implements ContactApi {
  @override
  Future<bool> requestPermission() async {
    try {
      final status = await FlutterContacts.permissions.check(
        PermissionType.read,
      );
      if (_boleh(status)) return true;

      final hasil = await FlutterContacts.permissions.request(
        PermissionType.read,
      );
      return _boleh(hasil);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ContactInfo>> cari(String query) async {
    final kontak = await amanMemanggil<List<Contact>>(
          () => FlutterContacts.getAll(
            properties: {ContactProperty.name, ContactProperty.phone},
          ),
          fallback: const <Contact>[],
        ) ??
        const <Contact>[];

    const kosong = <ContactInfo>[];
    if (kontak.isEmpty) return kosong;

    final kata = query.trim().toLowerCase();
    final digit = query.replaceAll(RegExp(r'[^0-9]'), '');
    final hasil = <ContactInfo>[];
    final sudah = <String>{};

    for (final item in kontak) {
      final nama = item.displayName?.trim() ?? '';
      for (final phone in item.phones) {
        final nomor = PhoneUtils.normalizeTo62(phone.number);
        if (nomor.isEmpty) continue;

        final cocokNama = kata.isNotEmpty && nama.toLowerCase().contains(kata);
        final cocokNomor = digit.isNotEmpty && nomor.contains(digit);
        if (kata.isNotEmpty && !cocokNama && !cocokNomor) continue;

        final kunci = '$nama|$nomor';
        if (sudah.add(kunci)) {
          hasil.add(ContactInfo(nama: nama, nomor: nomor));
        }
      }
    }
    return hasil;
  }

  bool _boleh(PermissionStatus status) =>
      status == PermissionStatus.granted || status == PermissionStatus.limited;
}

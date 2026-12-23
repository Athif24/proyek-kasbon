import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../../models/enums/reminder_kind.dart';
import '../../models/reminder_jadwal.dart';

/// Kontrak service notifikasi agar bisa diganti dengan fake di test.
abstract class NotificationApi {
  ValueNotifier<String?> get tapPayload;

  Future<void> initialize();

  /// null = tidak ada penjelasan (misalnya plugin belum tersedia di test).
  Future<bool?> requestNotificationsPermissionOnce();

  /// Mengecek status izin notifikasi saat ini (tanpa meminta ulang).
  /// null = tidak dapat ditentukan.
  Future<bool?> areNotificationsEnabled();

  /// Alias agar sesuai pemakaian layar profil.
  Future<bool?> requestPermission() => requestNotificationsPermissionOnce();

  /// Buka pengaturan notifikasi aplikasi (best-effort, default no-op).
  Future<void> openNotificationSettings() async {}

  /// Buka pengaturan alarm tepat waktu (best-effort, default no-op).
  Future<void> openExactAlarmSettings() async {}

  Future<void> schedule(ReminderJadwal jadwal);

  Future<void> cancelDebt(String debtId);

  Future<void> cancel(int notificationId);

  Future<void> cancelAll();

  Future<void> ujiNotifikasi();
}

/// ID deterministik dari id catatan + jenis pengingat.
///
/// FNV-1a 32-bit dipakai untuk memetakan UUID ke 29 bit, lalu 2 bit terakhir
/// dipakai untuk jenis. Rentang hasil 0..2^31-1 (int Android).
/// 2 bit terakhir menjamin H-3/H-1/Hari H tidak pernah bertabrakan.
int notificationId(String debtId, ReminderKind jenis) {
  var hash = 0x811C9DC5;
  for (final unit in debtId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  final dasar = hash & 0x1FFFFFFF;
  return dasar * 4 + jenis.index;
}

/// Dipakai service nyata untuk menelan MissingPluginException di lingkungan
/// non-Android (test) tanpa menyembunyikan error log.
Future<T?> amanMemanggil<T>(Future<T> Function() aksi, {T? fallback}) async {
  try {
    return await aksi();
  } catch (error) {
    developer.log('Notifikasi tidak tersedia: $error', name: 'kasbon');
    return fallback;
  }
}

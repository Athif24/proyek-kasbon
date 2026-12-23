import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../models/enums/reminder_kind.dart';
import '../../models/reminder_jadwal.dart';
import 'notification_api.dart';

/// Service notifikasi lokal. Semua interaksi plugin ada di sini, bukan di widget.
class NotificationService implements NotificationApi {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'pengingat_kasbon';
  static const String channelName = 'Pengingat Kasbon';
  static const String channelDescription =
      'Pengingat jatuh tempo hutang dan piutang';
  static const String zonaWaktu = 'Asia/Jakarta';
  static const int idNotifikasiUjiLangsung = 900001;
  static const int idNotifikasiUjiTerjadwal = 900002;

  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialized = false;
  bool _permissionAlreadyRequested = false;

  @override
  final ValueNotifier<String?> tapPayload = ValueNotifier<String?>(null);

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(zonaWaktu));

    await amanMemanggil(
      () => _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (response) {
          if (response.payload != null && response.payload!.isNotEmpty) {
            tapPayload.value = response.payload;
          }
        },
      ),
    );

    await amanMemanggil(() async {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        final payload = launch?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) tapPayload.value = payload;
      }
    });

    _initialized = true;
  }

  @override
  Future<bool?> requestNotificationsPermissionOnce() async {
    if (_permissionAlreadyRequested) return null;
    _permissionAlreadyRequested = true;
    await initialize();
    return amanMemanggil<bool?>(
      () async => await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission(),
    );
  }

  @override
  Future<bool?> areNotificationsEnabled() async {
    await initialize();
    return amanMemanggil<bool?>(
      () async => await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.areNotificationsEnabled(),
    );
  }

  @override
  Future<bool?> requestPermission() => requestNotificationsPermissionOnce();

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openExactAlarmSettings() async {}
  NotificationDetails get _details => NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

  @override
  Future<void> schedule(ReminderJadwal jadwal) async {
    await initialize();
    await amanMemanggil(
      () => _plugin.zonedSchedule(
        id: jadwal.notificationId,
        title: jadwal.judul,
        body: jadwal.isi,
        payload: jadwal.debtId,
        scheduledDate: jadwal.waktu,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      ),
    );
  }

  @override
  Future<void> cancelDebt(String debtId) async {
    await initialize();
    for (final jenis in ReminderKind.values) {
      await amanMemanggil(
        () => _plugin.cancel(id: notificationId(debtId, jenis)),
      );
    }
  }

  @override
  Future<void> cancel(int notificationId) async {
    await initialize();
    await amanMemanggil(() => _plugin.cancel(id: notificationId));
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await amanMemanggil(() => _plugin.cancelAll());
  }

  @override
  Future<void> ujiNotifikasi() async {
    await amanMemanggil(
      () => _plugin.show(
        id: idNotifikasiUjiLangsung,
        title: 'Uji notifikasi',
        body: 'Notifikasi langsung berhasil.',
        notificationDetails: _details,
      ),
    );

    // Sengaja tidak memakai schedule(): jadwal normal membawa payload
    // debtId, sedangkan notifikasi uji tidak boleh membuka Detail palsu.
    await amanMemanggil(
      () => _plugin.zonedSchedule(
        id: idNotifikasiUjiTerjadwal,
        title: 'Uji notifikasi',
        body: 'Notifikasi terjadwal 1 menit berhasil.',
        scheduledDate: tz.TZDateTime.now(tz.getLocation(zonaWaktu))
            .add(const Duration(minutes: 1)),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      ),
    );
  }
}

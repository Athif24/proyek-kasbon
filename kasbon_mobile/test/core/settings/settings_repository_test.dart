import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/app_settings.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';

void main() {
  group('SettingsRepository', () {
    late AppDatabase db;
    late SettingsRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = SettingsRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('mengembalikan bawaan saat belum ada data', () async {
      final data = await repo.get();
      expect(data.notificationsEnabled, true);
      expect(data.reminderHour, 9);
      expect(data.reminderMinute, 0);
      expect(data.waTemplatePiutang, AppSettingDefaults.waTemplatePiutang);
      expect(data.waTemplateHutang, AppSettingDefaults.waTemplateHutang);
    });

    test('simpan dan baca kembali nilai pengaturan', () async {
      await repo.setNotificationsEnabled(false);
      await repo.setReminderTime(hour: 20, minute: 30);
      await repo.setWaTemplatePiutang('Halo {nama} piutang {nominal}');
      await repo.setWaTemplateHutang('Halo {nama} hutang {nominal}');

      final data = await repo.get();
      expect(data.notificationsEnabled, false);
      expect(data.reminderHour, 20);
      expect(data.reminderMinute, 30);
      expect(data.waTemplatePiutang, 'Halo {nama} piutang {nominal}');
      expect(data.waTemplateHutang, 'Halo {nama} hutang {nominal}');
    });

    test('reset template mengembalikan bawaan', () async {
      await repo.setWaTemplatePiutang('x');
      await repo.setWaTemplateHutang('y');
      await repo.resetWaTemplatePiutang();
      await repo.resetWaTemplateHutang();
      final data = await repo.get();
      expect(data.waTemplatePiutang, AppSettingDefaults.waTemplatePiutang);
      expect(data.waTemplateHutang, AppSettingDefaults.waTemplateHutang);
    });
  });
}

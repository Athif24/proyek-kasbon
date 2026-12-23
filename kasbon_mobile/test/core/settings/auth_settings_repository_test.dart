import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/database/app_database.dart';
import 'package:kasbon_mobile/core/settings/app_settings.dart';
import 'package:kasbon_mobile/core/settings/data/settings_repository.dart';

void main() {
  group('SettingsRepository auth/owner keys', () {
    late AppDatabase db;
    late SettingsRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = SettingsRepository(db);
    });

    tearDown(() async => db.close());

    test('owner_uid dan pending profile tersimpan & terbaca', () async {
      await repo.setOwnerUid('uid-a');
      await repo.setOwnerEmail('a@x.com');
      await repo.setPendingProfile(nama: 'Budi', nomorWa: '62812');
      final data = await repo.get();
      expect(data.ownerUid, 'uid-a');
      expect(data.ownerEmail, 'a@x.com');
      expect(data.pendingProfileNama, 'Budi');
      expect(data.pendingProfileNomorWa, '62812');
    });

    test('clear pending profile menghapus hanya pending', () async {
      await repo.setOwnerUid('uid-a');
      await repo.setPendingProfile(nama: 'Budi', nomorWa: '62812');
      await repo.clearPendingProfile();
      final data = await repo.get();
      expect(data.ownerUid, 'uid-a');
      expect(data.pendingProfileNama, isNull);
      expect(data.pendingProfileNomorWa, isNull);
    });

    test(
      'applyFromBackup TIDAK menimpa/menghapus owner_uid/profile_sync_uid/pending',
      () async {
        await repo.setOwnerUid('uid-a');
        await repo.setOwnerEmail('a@x.com');
        await repo.setProfileSyncUid('uid-a');
        await repo.setPendingProfile(nama: 'Budi', nomorWa: '62812');
        await repo.setNotificationsEnabled(false);

        await repo.applyFromBackup(
          const AppSettingsData(
            notificationsEnabled: true,
            reminderHour: 7,
            reminderMinute: 30,
            waTemplatePiutang: 'P',
            waTemplateHutang: 'H',
          ),
        );

        final data = await repo.get();
        // setting yang boleh dipulihkan
        expect(data.notificationsEnabled, true);
        expect(data.reminderHour, 7);
        // key auth TIDAK disentuh
        expect(data.ownerUid, 'uid-a');
        expect(data.ownerEmail, 'a@x.com');
        expect(data.profileSyncUid, 'uid-a');
        expect(data.pendingProfileNama, 'Budi');
        expect(data.pendingProfileNomorWa, '62812');
      },
    );
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/debts/providers/debt_list_provider.dart';
import '../database/database_provider.dart';
import '../settings/data/settings_repository.dart';
import 'contact_api.dart';
import 'notification_api.dart';
import 'notification_service.dart';
import 'reminder_scheduler.dart';
import 'share_api.dart';
import 'whatsapp_api.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final notificationServiceProvider = Provider<NotificationApi>((ref) {
  return NotificationService();
});

final reminderSchedulerProvider = Provider<ReminderSchedulerApi>((ref) {
  return ReminderScheduler(
    ref.watch(debtRepositoryProvider),
    ref.watch(notificationServiceProvider),
    ref.watch(settingsRepositoryProvider),
  );
});

final whatsappServiceProvider = Provider<WhatsappApi>((ref) {
  return WhatsappService();
});

final contactServiceProvider = Provider<ContactApi>((ref) {
  return ContactService();
});

final shareServiceProvider = Provider<ShareApi>((ref) {
  return ShareService();
});

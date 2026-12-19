import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/debts/providers/debt_list_provider.dart';
import 'contact_api.dart';
import 'notification_api.dart';
import 'notification_service.dart';
import 'reminder_scheduler.dart';
import 'whatsapp_api.dart';

final notificationServiceProvider = Provider<NotificationApi>((ref) {
  return NotificationService();
});

final reminderSchedulerProvider = Provider<ReminderSchedulerApi>((ref) {
  return ReminderScheduler(
    ref.watch(debtRepositoryProvider),
    ref.watch(notificationServiceProvider),
  );
});

final whatsappServiceProvider = Provider<WhatsappApi>((ref) {
  return WhatsappService();
});

final contactServiceProvider = Provider<ContactApi>((ref) {
  return ContactService();
});

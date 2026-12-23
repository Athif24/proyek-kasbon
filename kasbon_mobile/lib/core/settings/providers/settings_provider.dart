import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/service_providers.dart';
import '../app_settings.dart';

export '../data/settings_repository.dart' show SettingsRepository;
export '../../services/service_providers.dart' show settingsRepositoryProvider;

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettingsData>(
      AppSettingsNotifier.new,
    );

class AppSettingsNotifier extends AsyncNotifier<AppSettingsData> {
  @override
  Future<AppSettingsData> build() {
    return ref.read(settingsRepositoryProvider).get();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    await ref.read(settingsRepositoryProvider).setNotificationsEnabled(value);
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        notificationsEnabled: value,
      ),
    );
    await ref.read(reminderSchedulerProvider).rescheduleAll();
  }

  Future<void> setReminderTime({required int hour, required int minute}) async {
    await ref
        .read(settingsRepositoryProvider)
        .setReminderTime(hour: hour, minute: minute);
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        reminderHour: hour,
        reminderMinute: minute,
      ),
    );
    await ref.read(reminderSchedulerProvider).rescheduleAll();
  }

  Future<void> catatBackup(String isoUtc) async {
    await ref.read(settingsRepositoryProvider).setLastBackupAt(isoUtc);
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        lastBackupAt: isoUtc,
      ),
    );
  }

  /// Dipanggil setelah pemulihan agar provider langsung mencerminkan isi berkas.
  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(settingsRepositoryProvider).get(),
    );
  }

  Future<void> setWaTemplatePiutang(String value) async {
    await ref.read(settingsRepositoryProvider).setWaTemplatePiutang(value);
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        waTemplatePiutang: value,
      ),
    );
  }

  Future<void> setWaTemplateHutang(String value) async {
    await ref.read(settingsRepositoryProvider).setWaTemplateHutang(value);
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        waTemplateHutang: value,
      ),
    );
  }

  Future<void> resetWaTemplatePiutang() async {
    await ref.read(settingsRepositoryProvider).resetWaTemplatePiutang();
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        waTemplatePiutang: AppSettingDefaults.waTemplatePiutang,
      ),
    );
  }

  Future<void> resetWaTemplateHutang() async {
    await ref.read(settingsRepositoryProvider).resetWaTemplateHutang();
    state = AsyncData(
      (state.value ?? AppSettingsData.defaults()).copyWith(
        waTemplateHutang: AppSettingDefaults.waTemplateHutang,
      ),
    );
  }
}

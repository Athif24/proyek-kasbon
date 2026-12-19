import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/service_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_button.dart';
import '../../debts/providers/debt_list_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final hutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.hutangSaya));
    final piutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.piutang));

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Gagal memuat pengaturan')),
        data: (settings) {
          final activeCount = _countActive(hutang.valueOrNull, piutang.valueOrNull);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Akun', style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    Text('Akun lokal', style: AppTextStyles.bodyMedium),
                    const SizedBox(height: 4),
                    Text('Data tersimpan di HP ini', style: AppTextStyles.body),
                    const SizedBox(height: 4),
                    Text(
                      activeCount == null
                          ? 'Memuat jumlah catatan aktif...'
                          : '$activeCount catatan aktif',
                      key: const Key('profile-active-count'),
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pengingat', style: AppTextStyles.label),
                    const SizedBox(height: 4),
                    SwitchListTile.adaptive(
                      key: const Key('profile-reminder-switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktifkan pengingat'),
                      value: settings.notificationsEnabled,
                      onChanged: (v) => ref
                          .read(appSettingsProvider.notifier)
                          .setNotificationsEnabled(v),
                    ),
                    ListTile(
                      key: const Key('profile-reminder-time'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Waktu pengingat'),
                      subtitle: Text(settings.reminderTimeLabel),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _pickTime(context, ref, settings),
                    ),
                    ListTile(
                      key: const Key('profile-wa-template'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Template pesan WhatsApp'),
                      subtitle: const Text('Atur pesan untuk piutang dan hutang'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.pushNamed(RouteNames.waTemplateEditor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Data', style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    ListTile(
                      key: const Key('profile-export'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cadangkan & Ekspor'),
                      subtitle: const Text('Cadangkan dan ekspor data'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.pushNamed(RouteNames.backupExport),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Agar pengingat andal', style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    const _Tip(text: 'Izinkan notifikasi untuk aplikasi Kasbon.'),
                    const _Tip(text: 'Matikan penghemat baterai untuk Kasbon jika pengingat terlambat.'),
                    const _Tip(text: 'Pastikan jam dan tanggal HP sudah benar.'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                child: _NotificationPermissionStatus(),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 24),
                AppButton(
                  key: const Key('profile-uji-notifikasi'),
                  label: 'Uji notifikasi',
                  isOutlined: true,
                  onPressed: () async {
                    await ref.read(notificationServiceProvider).ujiNotifikasi();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Notifikasi uji dikirim')),
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  int? _countActive(List<dynamic>? hutang, List<dynamic>? piutang) {
    if (hutang == null || piutang == null) return null;
    int count = 0;
    for (final e in hutang) {
      final item = e;
      if (item.debt.deletedAt == null) count++;
    }
    for (final e in piutang) {
      final item = e;
      if (item.debt.deletedAt == null) count++;
    }
    return count;
  }

  Future<void> _pickTime(
    BuildContext context,
    WidgetRef ref,
    AppSettingsData settings,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: settings.reminderHour, minute: settings.reminderMinute),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
      helpText: 'Pilih waktu pengingat',
      cancelText: 'Batal',
      confirmText: 'Simpan',
    );
    if (picked != null) {
      await ref.read(appSettingsProvider.notifier).setReminderTime(
            hour: picked.hour,
            minute: picked.minute,
          );
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_outline, size: 18, color: AppColors.piutang),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.body)),
        ],
      ),
    );
  }
}

class _NotificationPermissionStatus extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notif = ref.watch(notificationServiceProvider);
    return FutureBuilder<bool?>(
      future: notif.areNotificationsEnabled(),
      builder: (context, snapshot) {
        final enabled = snapshot.data;
        String status;
        String detail;
        Color color;
        if (enabled == true) {
          status = 'Izin notifikasi: Aktif';
          detail = 'Pengingat dapat muncul sesuai jadwal.';
          color = AppColors.piutang;
        } else if (enabled == false) {
          status = 'Izin notifikasi: Ditolak';
          detail =
              'Aktifkan izin notifikasi di pengaturan HP agar pengingat bisa muncul.';
          color = AppColors.hutang;
        } else {
          status = 'Izin notifikasi: Tidak diketahui';
          detail =
              'Status izin tidak dapat diperiksa di perangkat ini. Pastikan izin notifikasi aktif.';
          color = AppColors.abuTeks;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status izin notifikasi', style: AppTextStyles.label),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status,
                    key: const Key('profile-notif-permission'),
                    style: AppTextStyles.bodyMedium.copyWith(color: color),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(detail, style: AppTextStyles.caption),
          ],
        );
      },
    );
  }
}

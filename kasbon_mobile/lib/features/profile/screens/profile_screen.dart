import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/asset_paths.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_status_pill.dart';
import '../../../widgets/ui_switch.dart';
import '../../auth/providers/auth_provider.dart';
import '../../debts/widgets/confirm_dialog.dart';
import '../../sync/providers/sync_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: settingsAsync.when(
          loading: () => const LoadingIndicator(message: 'Memuat profil'),
          error: (error, _) => _ErrorBody(message: '$error'),
          data: (settings) => _ProfileBody(settings: settings, user: user),
        ),
      ),
    );
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.settings, required this.user});

  final AppSettingsData settings;
  final User? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncControllerProvider);
    final displayName = _displayName(user);
    final email = user?.email ?? '-';
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return ListView(
      padding: const EdgeInsets.only(bottom: AppDimens.screenBottomPadding),
      children: [
        const ScreenHeader(title: 'Profil'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
          child: UiCard(
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Avatar(initial: initial),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: AppTypography.sectionTitle.copyWith(fontSize: 20),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            style: AppTypography.secondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          const Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              UiStatusPill(label: 'Akun', tone: UiPillTone.netral),
                              UiStatusPill(label: 'v1', tone: UiPillTone.netral),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.arang,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Text(
                    'Catatan tersimpan di akun Anda dan disinkronkan otomatis.',
                    style: TextStyle(fontSize: 13, color: Color(0xFFCFC6B3)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const _GroupHeader('DATA'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
          child: UiCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  key: const Key('profile-sync'),
                  icon: Icons.cloud_sync_outlined,
                  iconBg: const Color(0xFFDDEFE5),
                  iconColor: AppColors.piutang,
                  label: 'Sinkronisasi',
                  trailing: Text(
                    syncState.statusLabel,
                    style: AppTypography.secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _showSyncSheet(context),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-backup-export'),
                  icon: Icons.folder_outlined,
                  iconBg: const Color(0xFFF6E7BE),
                  iconColor: const Color(0xFF8A5A00),
                  label: 'Cadangkan & ekspor',
                  onTap: () => context.push(RoutePaths.backupExport),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-wa-template'),
                  icon: Icons.chat_bubble_outline,
                  iconBg: const Color(0xFFDDEFE5),
                  iconColor: AppColors.piutang,
                  label: 'Template pesan WhatsApp',
                  onTap: () => context.push(RoutePaths.waTemplateEditor),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-reminder'),
                  icon: Icons.notifications_none,
                  iconBg: const Color(0xFFF6E7BE),
                  iconColor: const Color(0xFF8A5A00),
                  label: 'Pengingat harian',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          settings.reminderTimeLabel,
                          style: AppTypography.secondary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      UiSwitch(
                        key: const Key('profile-reminder-switch'),
                        value: settings.notificationsEnabled,
                        onChanged: (value) => _onToggleReminder(context, ref, value),
                      ),
                    ],
                  ),
                  onTap: () => _pickReminderTime(context, ref, settings),
                ),
              ],
            ),
          ),
        ),
        const _GroupHeader('AKUN'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
          child: UiCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  key: const Key('profile-change-password'),
                  icon: Icons.lock_outline,
                  iconBg: const Color(0xFFEFEBE1),
                  iconColor: AppColors.arang,
                  label: 'Ganti password',
                  onTap: () => context.push(RoutePaths.changePassword),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-logout'),
                  icon: Icons.logout,
                  iconBg: const Color(0xFFFBDDD3),
                  iconColor: AppColors.hutang,
                  label: 'Keluar',
                  labelColor: AppColors.hutang,
                  showChevron: false,
                  onTap: () => _confirmLogout(context, ref),
                ),
              ],
            ),
          ),
        ),
        const _GroupHeader('LAINNYA'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
          child: UiCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingRow(
                  key: const Key('profile-notification-permission'),
                  icon: Icons.notifications_active_outlined,
                  iconBg: const Color(0xFFEFEBE1),
                  iconColor: AppColors.arang,
                  label: 'Izin notifikasi',
                  trailing: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Lihat status', style: AppTypography.secondary),
                      SizedBox(width: 6),
                      Icon(Icons.chevron_right, color: AppColors.abuTeks),
                    ],
                  ),
                  onTap: () => _showNotificationPermissionSheet(context),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-reminder-tips'),
                  icon: Icons.tips_and_updates_outlined,
                  iconBg: const Color(0xFFEFEBE1),
                  iconColor: AppColors.arang,
                  label: 'Agar pengingat andal',
                  trailing: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('3 tips', style: AppTypography.secondary),
                      SizedBox(width: 6),
                      Icon(Icons.chevron_right, color: AppColors.abuTeks),
                    ],
                  ),
                  onTap: () => _showReminderTipsSheet(context),
                ),
                const _Divider(),
                _SettingRow(
                  key: const Key('profile-about'),
                  icon: Icons.info_outline,
                  iconBg: const Color(0xFFEFEBE1),
                  iconColor: AppColors.arang,
                  label: 'Tentang aplikasi',
                  onTap: () => _showAboutSheet(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _displayName(User? user) {
    final name = (user?.displayName ?? '').trim();
    if (name.isNotEmpty) return name;
    final email = (user?.email ?? '').trim();
    final at = email.indexOf('@');
    if (at > 0) return email.substring(0, at);
    if (email.isNotEmpty) return email;
    return 'Pengguna';
  }

  Future<void> _onToggleReminder(BuildContext context, WidgetRef ref, bool value) async {
    if (value) {
      final granted = await ref.read(notificationServiceProvider).requestPermission();
      final allowed = granted == true;
      if (!allowed && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Izin notifikasi ditolak. Aktifkan dari Pengaturan.')),
        );
      }
    }
    await ref.read(appSettingsProvider.notifier).setNotificationsEnabled(value);
  }

  Future<void> _pickReminderTime(BuildContext context, WidgetRef ref, AppSettingsData settings) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: settings.reminderHour, minute: settings.reminderMinute),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    await ref.read(appSettingsProvider.notifier).setReminderTime(hour: picked.hour, minute: picked.minute);
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Keluar dari akun?',
      message: 'Catatan di HP ini akan dihapus dan bisa diambil lagi saat masuk.',
      confirmLabel: 'Keluar',
    );
    if (confirmed != true || !context.mounted) return;

    final controller = ref.read(syncControllerProvider.notifier);
    // Hentikan pemicu & tunggu sinkron yang sedang berjalan sebelum menghapus.
    final outcome = await _withLogoutProgress(
      context,
      () async {
        await controller.prepareForLogout();
        return controller.runFinalSync();
      },
    );
    if (!context.mounted) return;
    if (outcome.ok && !outcome.hasUnsent) {
      await _finishLogout(context, ref, controller);
      return;
    }

    final proceedAnyway = await showConfirmDialog(
      context: context,
      title: 'Catatan belum terkirim',
      message: 'Ada catatan yang belum terkirim. Jika keluar, catatan itu hilang.',
      confirmLabel: 'Tetap keluar',
    );
    if (proceedAnyway != true) {
      controller.resumeTriggers();
      return;
    }
    if (!context.mounted) return;
    await _finishLogout(context, ref, controller);
  }

  /// Dialog proses yang tidak bisa ditutup, termasuk lewat tombol Back,
  /// selama sinkron terakhir dan penghapusan data lokal berlangsung.
  Future<T> _withLogoutProgress<T>(
    BuildContext context,
    Future<T> Function() work,
  ) async {
    BuildContext? progressContext;
    final progress = showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dialogContext) {
        progressContext = dialogContext;
        return PopScope<void>(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: AppDimens.screenPadding,
            ),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.putih,
                borderRadius: BorderRadius.circular(AppDimens.cardRadius),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.emas,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Menyiapkan keluar...',
                      style: AppTypography.secondary.copyWith(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    try {
      return await work();
    } finally {
      final pc = progressContext;
      if (pc != null && pc.mounted) Navigator.of(pc).pop();
      await progress;
    }
  }

  Future<void> _finishLogout(
    BuildContext context,
    WidgetRef ref,
    SyncController controller,
  ) async {
    final cleaned = await _withLogoutProgress(
      context,
      () => _wipeAndSignOut(ref, controller),
    );
    if (!context.mounted) return;
    if (cleaned) {
      context.go(RoutePaths.login);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengakhiri sesi. Coba lagi.')),
      );
    }
  }

  /// Mengembalikan true bila penghapusan & signOut berhasil.
  Future<bool> _wipeAndSignOut(
    WidgetRef ref,
    SyncController controller,
  ) async {
    try {
      await ref.read(notificationServiceProvider).cancelAll();
      await ref.read(syncStoreProvider).wipeLocalData();
      await ref.read(appSettingsProvider.notifier).refresh();
      await ref.read(authControllerProvider.notifier).signOut();
      // Aktifkan pemicu lagi & bersihkan status agar login ulang tanpa restart
      // langsung menarik data dari server.
      controller.resetAfterSignOut();
      return true;
    } catch (_) {
      controller.resumeTriggers();
      return false;
    }
  }

  Future<void> _showSyncSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Consumer(
            builder: (context, ref, _) {
              final state = ref.watch(syncControllerProvider);
              final blockedMessage = syncBlockedMessage(state);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: AppColors.garis, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(child: Text('Sinkronisasi', style: AppTypography.sectionTitle)),
                        IconButton(onPressed: () => Navigator.of(sheetContext).pop(), icon: const Icon(Icons.close), tooltip: 'Tutup'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    UiStatusPill(
                      label: state.statusLabel,
                      tone: state.errorCode != null || state.blockedCount > 0
                          ? UiPillTone.terlambat
                          : state.isSyncing
                              ? UiPillTone.netral
                              : UiPillTone.aktif,
                    ),
                    const SizedBox(height: 16),
                    if (state.errorMessage != null) ...[
                      _TipRow(title: 'Status terakhir', body: state.errorMessage!),
                      const SizedBox(height: 12),
                    ],
                    // Tetap tampilkan penjelasan bila masih ada baris terblokir
                    // walaupun siklus terakhir tidak punya error baru.
                    if (blockedMessage != null) ...[
                      _TipRow(title: 'Catatan ditolak server', body: blockedMessage),
                      const SizedBox(height: 12),
                    ],
                    _TipRow(
                      title: 'Catatan belum terkirim',
                      body: '${state.pendingCount} catatan menunggu dikirim.',
                    ),
                    const SizedBox(height: 20),
                    UiButton(
                      label: 'Sinkronkan sekarang',
                      onPressed: state.isSyncing
                          ? null
                          : () {
                              Navigator.of(sheetContext).pop();
                              ref.read(syncControllerProvider.notifier).triggerNow();
                            },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showNotificationPermissionSheet(BuildContext context) async {
    final ref = ProviderScope.containerOf(context);
    final service = ref.read(notificationServiceProvider);
    final enabled = await service.areNotificationsEnabled();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.garis, borderRadius: BorderRadius.circular(99))),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Text('Izin notifikasi', style: AppTypography.sectionTitle)),
                    IconButton(onPressed: () => Navigator.of(sheetContext).pop(), icon: const Icon(Icons.close), tooltip: 'Tutup'),
                  ],
                ),
                const SizedBox(height: 8),
                UiStatusPill(label: (enabled ?? false) ? 'Aktif' : 'Tidak aktif', tone: (enabled ?? false) ? UiPillTone.aktif : UiPillTone.terlambat),
                const SizedBox(height: 16),
                _TipRow(title: 'Aktifkan notifikasi aplikasi', body: 'Agar pengingat jatuh tempo bisa muncul. Jika dimatikan, nyalakan dari pengaturan HP.'),
                const SizedBox(height: 12),
                _TipRow(title: 'Buka pengaturan', body: 'Anda bisa mengubah izin notifikasi dari pengaturan aplikasi di HP.'),
                const SizedBox(height: 20),
                UiButton(label: 'Buka pengaturan', variant: UiButtonVariant.secondary, onPressed: () { Navigator.of(sheetContext).pop(); service.openNotificationSettings(); }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showReminderTipsSheet(BuildContext context) async {
    final ref = ProviderScope.containerOf(context);
    final service = ref.read(notificationServiceProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.garis, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Text('Agar pengingat andal', style: AppTypography.sectionTitle)),
                    IconButton(onPressed: () => Navigator.of(sheetContext).pop(), icon: const Icon(Icons.close), tooltip: 'Tutup'),
                  ],
                ),
                const SizedBox(height: 8),
                const _TipRow(title: 'Matikan penghemat baterai untuk Kasbon', body: 'Sebagian HP menunda notifikasi saat penghemat baterai aktif. Izinkan Kasbon berjalan normal.'),
                const SizedBox(height: 12),
                const _TipRow(title: 'Izinkan alarm & pengingat', body: 'Android 12+ bisa membatasi alarm tepat waktu. Aktifkan izin Alarm & pengingat untuk Kasbon.'),
                const SizedBox(height: 12),
                const _TipRow(title: 'Izinkan berjalan di latar belakang', body: 'Pada beberapa merek HP, kunci aplikasi agar tidak ditutup otomatis saat layar mati.'),
                const SizedBox(height: 20),
                UiButton(label: 'Buka pengaturan notifikasi', variant: UiButtonVariant.secondary, onPressed: () { Navigator.of(sheetContext).pop(); service.openNotificationSettings(); }),
                const SizedBox(height: 10),
                UiButton(label: 'Buka pengaturan alarm', onPressed: () { Navigator.of(sheetContext).pop(); service.openExactAlarmSettings(); }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAboutSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.sheetTopRadius)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.garis, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 20),
                Image.asset(AssetPaths.iconK, width: 64, height: 64, semanticLabel: 'Logo Kasbon'),
                const SizedBox(height: 12),
                Text('Kasbon', style: AppTypography.sectionTitle.copyWith(fontSize: 20)),
                const SizedBox(height: 4),
                Text('Versi ${AppConstants.appVersion}', style: AppTypography.secondary),
                const SizedBox(height: 16),
                const Text(
                  'Aplikasi pencatat hutang dan piutang yang tersimpan di akun Anda dan disinkronkan otomatis.',
                  style: AppTypography.secondary,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initial});
  final String initial;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: AppColors.avatar1Bg, borderRadius: BorderRadius.circular(16)),
      alignment: Alignment.center,
      child: Text(initial, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.avatar1Teks)),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader(this.label);
  final String label;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: AppColors.teksSekunder)),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) => const Divider(height: 1, indent: 16, endIndent: 16);
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    this.trailing,
    this.onTap,
    this.labelColor,
    this.showChevron = true,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? labelColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: labelColor ?? AppColors.arang),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trailing != null)
              LayoutBuilder(
                builder: (context, constraints) => ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.45,
                  ),
                  child: trailing!,
                ),
              )
            else if (showChevron)
              const Icon(Icons.chevron_right, color: AppColors.abuTeks),
          ],
        ),
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.title, required this.body});
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.listName.copyWith(fontSize: 14)),
        const SizedBox(height: 4),
        Text(body, style: AppTypography.secondary),
      ],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) {
    return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(message, style: AppTypography.secondary)));
  }
}


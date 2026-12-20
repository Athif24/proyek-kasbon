import 'package:flutter/foundation.dart';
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
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_status_pill.dart';
import '../../../widgets/ui_switch.dart';
import '../../debts/providers/debt_list_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final hutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.hutangSaya));
    final piutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.piutang));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Profil'),
            Expanded(
              child: settingsAsync.when(
                loading: () =>
                    const LoadingIndicator(message: 'Memuat pengaturan'),
                error: (_, _) => const Center(
                  child: Text('Gagal memuat pengaturan', style: AppTypography.secondary),
                ),
                data: (settings) {
                  final activeCount = _countActive(
                    hutang.valueOrNull,
                    piutang.valueOrNull,
                  );
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenPadding,
                      0,
                      AppDimens.screenPadding,
                      AppDimens.screenBottomPadding,
                    ),
                    children: [
                      UiCard(
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: const BoxDecoration(
                                color: AppColors.avatar1Bg,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Icon(
                                  Icons.person,
                                  size: 28,
                                  color: AppColors.avatar1Teks,
                                  semanticLabel: 'Akun lokal',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppDimens.heroGap),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Akun lokal',
                                    style: AppTypography.listName.copyWith(
                                      fontSize: 17,
                                    ),
                                  ),
                                  const SizedBox(height: AppDimens.heroLabelGap),
                                  Text(
                                    'Data tersimpan di HP ini',
                                    style: AppTypography.secondary,
                                  ),
                                  const SizedBox(height: AppDimens.mediumGap),
                                  UiStatusPill(
                                    key: const Key('profile-active-count'),
                                    label: activeCount == null
                                        ? 'Memuat...'
                                        : '$activeCount aktif',
                                    tone: UiPillTone.aktif,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const _GroupTitle('PENGINGAT'),
                      UiCard(
                        child: Column(
                          children: [
                            _SettingRow(
                              key: const Key('profile-reminder-switch'),
                              icon: Icons.notifications_outlined,
                              label: 'Notifikasi pengingat',
                              switchValue: settings.notificationsEnabled,
                              onSwitch: (value) => ref
                                  .read(appSettingsProvider.notifier)
                                  .setNotificationsEnabled(value),
                            ),
                            _SettingRow(
                              key: const Key('profile-reminder-time'),
                              icon: Icons.schedule,
                              label: 'Waktu pengingat',
                              value: settings.reminderTimeLabel,
                              onTap: () => _pickTime(context, ref, settings),
                            ),
                            _SettingRow(
                              key: const Key('profile-wa-template'),
                              icon: Icons.chat_outlined,
                              label: 'Template pesan WhatsApp',
                              subtitle: 'Atur pesan untuk piutang dan hutang',
                              onTap: () =>
                                  context.pushNamed(RouteNames.waTemplateEditor),
                              divider: false,
                            ),
                          ],
                        ),
                      ),
                      const _GroupTitle('DATA'),
                      UiCard(
                        child: _SettingRow(
                          key: const Key('profile-export'),
                          icon: Icons.backup_outlined,
                          label: 'Cadangkan & Ekspor',
                          subtitle: 'Cadangkan dan ekspor data',
                          onTap: () => context.pushNamed(RouteNames.backupExport),
                          divider: false,
                        ),
                      ),
                      const _GroupTitle('LAINNYA'),
                      UiCard(
                        child: Column(
                          children: [
                            const _NotificationPermissionStatus(),
                            _SettingRow(
                              icon: Icons.lightbulb_outline,
                              label: 'Agar pengingat andal',
                              subtitle: '3 tips',
                              onTap: () => _showInfoSheet(
                                context: context,
                                child: const _TipsSheet(),
                              ),
                            ),
                            _SettingRow(
                              icon: Icons.info_outline,
                              label: 'Tentang aplikasi',
                              onTap: () => _showInfoSheet(
                                context: context,
                                child: const _AboutSheet(),
                              ),
                              divider: false,
                            ),
                          ],
                        ),
                      ),
                      if (kDebugMode) ...[
                        const SizedBox(height: AppDimens.sectionGap),
                        UiButton(
                          key: const Key('profile-uji-notifikasi'),
                          label: 'Uji notifikasi',
                          variant: UiButtonVariant.secondary,
                          fullWidth: false,
                          onPressed: () async {
                            await ref
                                .read(notificationServiceProvider)
                                .ujiNotifikasi();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Notifikasi uji dikirim'),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  int? _countActive(List<dynamic>? hutang, List<dynamic>? piutang) {
    if (hutang == null || piutang == null) return null;
    var count = 0;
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
      initialTime: TimeOfDay(
        hour: settings.reminderHour,
        minute: settings.reminderMinute,
      ),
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

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
      child: Text(
        label,
        style: AppTypography.fieldLabel.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.value,
    this.valueColor,
    this.switchValue,
    this.onSwitch,
    this.onTap,
    this.divider = true,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final bool? switchValue;
  final ValueChanged<bool>? onSwitch;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final isi = SizedBox(
      height: 52,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.pillNetral,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: AppColors.arang,
                semanticLabel: label,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.fieldContent.copyWith(fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppDimens.heroLabelGap),
                  Text(
                    subtitle!,
                    style: AppTypography.secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppDimens.mediumGap),
          if (switchValue != null)
            UiSwitch(
              value: switchValue!,
              onChanged: onSwitch!,
              label: label,
            )
          else ...[
            if (value != null)
              Flexible(
                child: Text(
                  value!,
                  style: AppTypography.secondary.copyWith(color: valueColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(width: AppDimens.tinyGap),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.teksSekunder,
              semanticLabel: 'Buka $label',
            ),
          ],
        ],
      ),
    );

    return Column(
      children: [
        if (onTap == null)
          isi
        else
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: isi,
            ),
          ),
        if (divider)
          const Divider(
            height: AppDimens.dividerHeight,
            thickness: AppDimens.dividerHeight,
            color: AppColors.pillNetral,
          ),
      ],
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.text, this.terakhir = false});

  final String text;
  final bool terakhir;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: terakhir ? 0 : AppDimens.mediumGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.check_circle_outline,
              size: 18,
              color: AppColors.piutang,
              semanticLabel: 'Tips',
            ),
          ),
          const SizedBox(width: AppDimens.mediumGap),
          Expanded(child: Text(text, style: AppTypography.secondary)),
        ],
      ),
    );
  }
}

class _NotifInfo {
  const _NotifInfo({
    required this.status,
    required this.statusLengkap,
    required this.detail,
    required this.warna,
  });

  final String status;
  final String statusLengkap;
  final String detail;
  final Color warna;
}

_NotifInfo _notifInfo(bool? enabled) {
  if (enabled == true) {
    return const _NotifInfo(
      status: 'Aktif',
      statusLengkap: 'Izin notifikasi: Aktif',
      detail: 'Pengingat dapat muncul sesuai jadwal.',
      warna: AppColors.piutang,
    );
  }
  if (enabled == false) {
    return const _NotifInfo(
      status: 'Ditolak',
      statusLengkap: 'Izin notifikasi: Ditolak',
      detail: 'Aktifkan izin notifikasi di pengaturan HP agar pengingat bisa muncul.',
      warna: AppColors.hutang,
    );
  }
  return const _NotifInfo(
    status: 'Tidak diketahui',
    statusLengkap: 'Izin notifikasi: Tidak diketahui',
    detail: 'Status izin tidak dapat diperiksa di perangkat ini. Pastikan izin notifikasi aktif.',
    warna: AppColors.abuTeks,
  );
}

void _showInfoSheet({
  required BuildContext context,
  required Widget child,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C0F1F1B),
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (context) => Container(
      decoration: const BoxDecoration(
        color: AppColors.putih,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimens.sheetTopRadius),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.garis,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: AppDimens.sectionGap),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class _NotificationPermissionStatus extends ConsumerStatefulWidget {
  const _NotificationPermissionStatus();

  @override
  ConsumerState<_NotificationPermissionStatus> createState() =>
      _NotificationPermissionStatusState();
}

class _NotificationPermissionStatusState
    extends ConsumerState<_NotificationPermissionStatus>
    with WidgetsBindingObserver {
  bool? _aktif;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bacaStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _bacaStatus() async {
    final hasil = await ref
        .read(notificationServiceProvider)
        .areNotificationsEnabled();
    if (!mounted) return;
    setState(() => _aktif = hasil);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _bacaStatus();
  }

  @override
  Widget build(BuildContext context) {
    final info = _notifInfo(_aktif);
    return _SettingRow(
      key: const Key('profile-notif-permission'),
      icon: Icons.notifications_active_outlined,
      label: 'Izin notifikasi',
      value: info.status,
      valueColor: info.warna,
      onTap: () => _showInfoSheet(
        context: context,
        child: _NotifPermissionSheet(info: info),
      ),
    );
  }
}

class _NotifPermissionSheet extends StatelessWidget {
  const _NotifPermissionSheet({required this.info});

  final _NotifInfo info;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Izin notifikasi', style: AppTypography.listName),
        const SizedBox(height: AppDimens.mediumGap),
        Row(
          children: [
            Icon(
              Icons.notifications_active_outlined,
              color: info.warna,
              size: 20,
              semanticLabel: info.statusLengkap,
            ),
            const SizedBox(width: AppDimens.mediumGap),
            Expanded(
              child: Text(
                info.statusLengkap,
                style: AppTypography.fieldContent.copyWith(color: info.warna),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimens.tinyGap),
        Text(info.detail, style: AppTypography.secondary),
      ],
    );
  }
}

class _TipsSheet extends StatelessWidget {
  const _TipsSheet();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Agar pengingat andal', style: AppTypography.listName),
        const SizedBox(height: AppDimens.mediumGap),
        const _Tip(text: 'Izinkan notifikasi untuk aplikasi Kasbon.'),
        const _Tip(
          text: 'Matikan penghemat baterai untuk Kasbon jika pengingat terlambat.',
        ),
        const _Tip(
          text: 'Pastikan jam dan tanggal HP sudah benar.',
          terakhir: true,
        ),
        const SizedBox(height: AppDimens.sectionGap),
        UiButton(
          label: 'Mengerti',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _AboutSheet extends StatelessWidget {
  const _AboutSheet();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: 'Logo Kasbon',
          child: Image.asset(AssetPaths.iconK, width: 64, height: 64),
        ),
        const SizedBox(height: AppDimens.mediumGap),
        Text(AppConstants.appName, style: AppTypography.listName),
        const SizedBox(height: AppDimens.tinyGap),
        Text('Versi ${AppConstants.appVersion}', style: AppTypography.secondary),
        const SizedBox(height: AppDimens.mediumGap),
        const Text(
          'Pencatat hutang dan piutang dengan pengingat. Data tersimpan di HP ini.',
          style: AppTypography.secondary,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppDimens.sectionGap),
        UiButton(
          label: 'Tutup',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/notification_inbox_utils.dart';
import '../../../features/debts/providers/debt_list_provider.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_empty_state.dart';
import '../../../widgets/ui_filter_chip.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_round_button.dart';

class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  NotificationGroup? _filter; // null = Semua

  static const List<NotificationGroup> _groups = [
    NotificationGroup.hariIni,
    NotificationGroup.kemarin,
    NotificationGroup.sebelumnya7Hari,
    NotificationGroup.akanDatang7Hari,
  ];

  @override
  Widget build(BuildContext context) {
    final asyncHutang = ref.watch(
      allDebtsByDirectionProvider(DebtDirection.hutangSaya),
    );
    final asyncPiutang = ref.watch(
      allDebtsByDirectionProvider(DebtDirection.piutang),
    );
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettingsData.defaults();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Notifikasi',
              titleStyle: AppTypography.screenTitle.copyWith(fontSize: 22),
              leading: UiRoundButton(
                icon: Icons.arrow_back,
                semanticLabel: 'Kembali',
                onPressed: () => context.pop(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.screenPadding,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    UiFilterChip(
                      label: 'Semua',
                      selected: _filter == null,
                      onSelected: (_) => setState(() => _filter = null),
                    ),
                    const SizedBox(width: AppDimens.mediumGap),
                    for (final group in _groups) ...[
                      UiFilterChip(
                        label: NotificationInboxUtils.groupLabel(group),
                        selected: _filter == group,
                        onSelected: (_) => setState(() => _filter = group),
                      ),
                      const SizedBox(width: AppDimens.mediumGap),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppDimens.mediumGap),
            Expanded(
              child: RefreshOverlay(
                refreshing: (asyncHutang.isLoading && asyncHutang.hasValue) ||
                    (asyncPiutang.isLoading && asyncPiutang.hasValue),
                child: _buildBody(context, asyncHutang, asyncPiutang, settings),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncValue<List<DebtWithPayments>> asyncHutang,
    AsyncValue<List<DebtWithPayments>> asyncPiutang,
    AppSettingsData settings,
  ) {
    final pemuatanPertama =
        (asyncHutang.isLoading && !asyncHutang.hasValue) ||
            (asyncPiutang.isLoading && !asyncPiutang.hasValue);
    if (pemuatanPertama) {
      return const LoadingIndicator(message: 'Memuat notifikasi');
    }
    if (asyncHutang.hasError || asyncPiutang.hasError) {
      return const Center(
        child: Text('Gagal memuat notifikasi', style: AppTypography.secondary),
      );
    }

    final semua = <DebtWithPayments>[
      ...?asyncHutang.value,
      ...?asyncPiutang.value,
    ];
    final now = DateUtilsApp.nowJakarta();
    final items = NotificationInboxUtils.build(
      items: semua,
      now: now,
      settings: settings,
    );

    final visibleGroups =
        _filter == null ? _groups : <NotificationGroup>[_filter!];
    final hasAny = visibleGroups.any(
      (group) => NotificationInboxUtils.byGroup(items, group).isNotEmpty,
    );
    if (items.isEmpty || !hasAny) {
      return const UiEmptyState(title: 'Belum ada notifikasi');
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenPadding,
        0,
        AppDimens.screenPadding,
        24,
      ),
      children: [
        for (final group in visibleGroups) ...[
          ..._buildGroup(context, items, group, semua),
        ],
      ],
    );
  }

  List<Widget> _buildGroup(
    BuildContext context,
    List<NotificationInboxItem> all,
    NotificationGroup group,
    List<DebtWithPayments> daftar,
  ) {
    final list = NotificationInboxUtils.byGroup(all, group);
    if (list.isEmpty) return const [];

    return [
      Padding(
        padding: const EdgeInsets.only(
          top: AppDimens.mediumGap,
          bottom: AppDimens.mediumGap,
        ),
        child: Text(
          NotificationInboxUtils.groupLabel(group),
          style: AppTypography.sectionTitle,
        ),
      ),
      for (final item in list)
        Padding(
          padding: const EdgeInsets.only(bottom: AppDimens.rowSpacing),
          child: UiCard(
            onTap: () => context.pushNamed(
              RouteNames.debtDetail,
              pathParameters: {'id': item.debtId},
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _avatar(_namaCatatan(item, daftar)),
                const SizedBox(width: AppDimens.mediumGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.judul,
                        style: AppTypography.listName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppDimens.heroLabelGap),
                      Text(
                        item.isi,
                        style: AppTypography.secondary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppDimens.mediumGap),
                Text(
                  _jam(item.waktu),
                  style: AppTypography.secondary,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ),
    ];
  }

  /// Pasangan warna avatar a1/a2/a3 mengikuti nama catatan, sama seperti
  /// UiListRow, supaya warna konsisten antarlayar.
  Widget _avatar(String nama) {
    final indeks =
        nama.codeUnits.fold<int>(0, (jumlah, kode) => jumlah + kode).abs() % 3;
    final latar = [
      AppColors.avatar1Bg,
      AppColors.avatar2Bg,
      AppColors.avatar3Bg,
    ][indeks];
    final teks = [
      AppColors.avatar1Teks,
      AppColors.avatar2Teks,
      AppColors.avatar3Teks,
    ][indeks];

    return Container(
      width: AppDimens.avatarSize,
      height: AppDimens.avatarSize,
      decoration: BoxDecoration(color: latar, shape: BoxShape.circle),
      child: Center(
        child: Icon(
          Icons.notifications_none,
          size: 20,
          color: teks,
          semanticLabel: 'Pengingat $nama',
        ),
      ),
    );
  }

  String _namaCatatan(NotificationInboxItem item, List<DebtWithPayments> daftar) {
    for (final debt in daftar) {
      if (debt.debt.id == item.debtId) return debt.debt.nama;
    }
    return item.judul;
  }

  String _jam(DateTime waktu) {
    final jam = waktu.hour.toString().padLeft(2, '0');
    final menit = waktu.minute.toString().padLeft(2, '0');
    return '$jam.$menit';
  }
}

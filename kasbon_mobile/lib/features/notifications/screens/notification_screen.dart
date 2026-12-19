import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/notification_inbox_utils.dart';
import '../../../features/debts/providers/debt_list_provider.dart';
import '../../../models/debt_with_payments.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/loading_indicator.dart';

class NotificationScreen extends ConsumerStatefulWidget {
  const NotificationScreen({super.key});

  @override
  ConsumerState<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends ConsumerState<NotificationScreen> {
  NotificationGroup? _filter; // null = Semua

  @override
  Widget build(BuildContext context) {
    final asyncHutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.hutangSaya));
    final asyncPiutang = ref.watch(allDebtsByDirectionProvider(DebtDirection.piutang));
    final settings = ref.watch(appSettingsProvider).valueOrNull ?? AppSettingsData.defaults();

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip(label: 'Semua', selected: _filter == null, onSelected: () => setState(() => _filter = null)),
                  const SizedBox(width: 8),
                  for (final g in _groups) ...[
                    _chip(
                      label: NotificationInboxUtils.groupLabel(g),
                      selected: _filter == g,
                      onSelected: () => setState(() => _filter = g),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          Expanded(child: _buildBody(context, asyncHutang, asyncPiutang, settings)),
        ],
      ),
    );
  }

  static const List<NotificationGroup> _groups = [
    NotificationGroup.hariIni,
    NotificationGroup.kemarin,
    NotificationGroup.sebelumnya7Hari,
    NotificationGroup.akanDatang7Hari,
  ];

  Widget _chip({required String label, required bool selected, required VoidCallback onSelected}) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AsyncValue<List<DebtWithPayments>> asyncHutang,
    AsyncValue<List<DebtWithPayments>> asyncPiutang,
    AppSettingsData settings,
  ) {
    if (asyncHutang.isLoading || asyncPiutang.isLoading) {
      return const LoadingIndicator(message: 'Memuat notifikasi');
    }
    if (asyncHutang.hasError || asyncPiutang.hasError) {
      return const Center(child: Text('Gagal memuat notifikasi'));
    }
    final all = <DebtWithPayments>[...?asyncHutang.value, ...?asyncPiutang.value];
    // now berdasarkan Asia/Jakarta (DateUtilsApp.nowJakarta).
    final now = DateUtilsApp.nowJakarta();
    final items = NotificationInboxUtils.build(items: all, now: now, settings: settings);

    final visibleGroups = _filter == null ? _groups : <NotificationGroup>[_filter!];
    final hasAny = visibleGroups.any((g) => NotificationInboxUtils.byGroup(items, g).isNotEmpty);

    if (items.isEmpty || !hasAny) {
      return const EmptyState(
        message: 'Belum ada notifikasi',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        for (final group in visibleGroups) ...[
          ..._buildGroup(context, items, group),
        ],
      ],
    );
  }

  List<Widget> _buildGroup(
    BuildContext context,
    List<NotificationInboxItem> all,
    NotificationGroup group,
  ) {
    final list = NotificationInboxUtils.byGroup(all, group);
    if (list.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Text(
          NotificationInboxUtils.groupLabel(group),
          style: AppTextStyles.label,
        ),
      ),
      for (final item in list)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => context.pushNamed(
              RouteNames.debtDetail,
              pathParameters: {'id': item.debtId},
            ),
            title: Text(item.judul, style: AppTextStyles.bodyMedium),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(item.isi, style: AppTextStyles.body),
            ),
            trailing: const Icon(Icons.chevron_right),
            isThreeLine: true,
          ),
        ),
    ];
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/contact_api.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_round_button.dart';

/// Layar pilih kontak. Izin diminta di sini, yaitu setelah tombol Kontak ditekan.
class ContactPickerScreen extends ConsumerStatefulWidget {
  const ContactPickerScreen({super.key});

  @override
  ConsumerState<ContactPickerScreen> createState() =>
      _ContactPickerScreenState();
}

class _ContactPickerScreenState extends ConsumerState<ContactPickerScreen> {
  final _controller = TextEditingController();
  List<ContactInfo> _hasil = const [];
  ContactInfo? _selected;
  bool _loading = true;
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    final boleh = await ref.read(contactServiceProvider).requestPermission();
    if (!mounted) return;
    if (!boleh) {
      setState(() {
        _loading = false;
        _denied = true;
      });
      return;
    }
    // Muat seluruh kontak saat layar dibuka (query kosong = semua kontak).
    await _cari(_controller.text);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _cari(String query) async {
    final hasil = await ref.read(contactServiceProvider).cari(query);
    if (!mounted) return;
    setState(() {
      _hasil = hasil;
      final terpilih = _selected;
      if (terpilih != null &&
          !hasil.any(
            (c) => c.nama == terpilih.nama && c.nomor == terpilih.nomor,
          )) {
        _selected = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.krem,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimens.screenPadding,
                AppDimens.headerTop,
                AppDimens.screenPadding,
                AppDimens.mediumGap,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pilih kontak',
                      style: AppTypography.screenTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppDimens.mediumGap),
                  UiRoundButton(
                    icon: Icons.close,
                    semanticLabel: 'Tutup',
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.screenPadding),
              child: Container(
                height: AppDimens.fieldHeight,
                decoration: BoxDecoration(
                  color: AppColors.putih,
                  borderRadius: BorderRadius.circular(AppDimens.inputRadius),
                  boxShadow: AppShadows.card,
                ),
                child: TextField(
                  key: const Key('contact-search'),
                  controller: _controller,
                  onChanged: _cari,
                  style: AppTypography.fieldContent,
                  decoration: InputDecoration(
                    hintText: 'Cari nama atau nomor',
                    hintStyle: AppTypography.fieldContent.copyWith(
                      color: AppColors.teksSekunder.withValues(alpha: 0.8),
                    ),
                    prefixIcon: const Icon(Icons.search, color: AppColors.teksSekunder),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const LoadingIndicator()
                  : _denied
                      ? const _DeniedView()
                      : _hasil.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(AppDimens.screenPadding),
                              child: Text(
                                'Tidak ada kontak yang cocok.',
                                style: AppTypography.secondary,
                              ),
                            )
                          : ListView.separated(
                              key: const Key('contact-list'),
                              padding: const EdgeInsets.fromLTRB(
                                AppDimens.screenPadding,
                                0,
                                AppDimens.screenPadding,
                                16,
                              ),
                              itemCount: _hasil.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppDimens.rowSpacing),
                              itemBuilder: (context, index) {
                                final contact = _hasil[index];
                                final terpilih = _selected?.nomor == contact.nomor &&
                                    _selected?.nama == contact.nama;
                                return _ContactRow(
                                  key: Key('contact-${contact.nomor}'),
                                  contact: contact,
                                  selected: terpilih,
                                  onTap: () => setState(() => _selected = contact),
                                );
                              },
                            ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenPadding,
                  8,
                  AppDimens.screenPadding,
                  12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UiButton(
                      key: const Key('contact-pakai'),
                      label: 'Pakai kontak ini',
                      onPressed: _selected == null
                          ? null
                          : () => context.pop(_selected),
                    ),
                    const SizedBox(height: 10),
                    UiButton(
                      key: const Key('contact-manual'),
                      label: 'Ketik nomor manual',
                      variant: UiButtonVariant.secondary,
                      onPressed: () => context.pop(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    super.key,
    required this.contact,
    required this.selected,
    required this.onTap,
  });

  final ContactInfo contact;
  final bool selected;
  final VoidCallback onTap;

  String get _inisial {
    final parts = contact.nama.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first.characters.first.toUpperCase();
    final last = parts.length > 1 ? parts.last.characters.first.toUpperCase() : '';
    return '$first$last';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Pilih kontak ${contact.nama}',
      child: Material(
        color: AppColors.putih,
        borderRadius: BorderRadius.circular(AppDimens.rowRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppDimens.rowRadius),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppDimens.touchTarget),
            padding: const EdgeInsets.all(AppDimens.rowPadding),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppDimens.rowRadius),
              border: Border.all(
                color: selected ? AppColors.piutang : Colors.transparent,
                width: 2,
              ),
              boxShadow: AppShadows.card,
            ),
            child: Row(
              children: [
                Container(
                  width: AppDimens.avatarSize,
                  height: AppDimens.avatarSize,
                  decoration: const BoxDecoration(
                    color: AppColors.avatar1Bg,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _inisial,
                    style: AppTypography.pill.copyWith(
                      fontSize: AppDimens.avatarFontSize,
                      color: AppColors.avatar1Teks,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.nama,
                        style: AppTypography.listName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        contact.nomor,
                        style: AppTypography.secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle,
                    color: AppColors.piutang,
                    size: 22,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeniedView extends StatelessWidget {
  const _DeniedView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppDimens.screenPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Izin kontak ditolak.',
            style: AppTypography.listName,
          ),
          const SizedBox(height: 8),
          Text(
            'Anda tetap bisa mengisi nama dan nomor secara manual.',
            style: AppTypography.secondary,
          ),
        ],
      ),
    );
  }
}

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backup/backup_validator.dart';
import '../../../core/export/export_rows.dart';
import '../../../core/export/report_exporter.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/date_utils.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_filter_chip.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_round_button.dart';
import '../providers/backup_provider.dart';

class BackupExportScreen extends ConsumerStatefulWidget {
  const BackupExportScreen({super.key});

  @override
  ConsumerState<BackupExportScreen> createState() => _BackupExportScreenState();
}

class _BackupExportScreenState extends ConsumerState<BackupExportScreen> {
  ExportFilter _filter = ExportFilter.semua;
  ReportFormat _format = ReportFormat.pdf;
  String? _pesan;
  bool _sedangCadangkan = false;
  bool _sedangPulihkan = false;
  bool _sedangEkspor = false;

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final sectionsAsync = ref.watch(exportSectionsProvider(_filter));

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Cadangkan & Ekspor',
              titleStyle: AppTypography.screenTitle.copyWith(fontSize: 22),
              leading: UiRoundButton(
                icon: Icons.arrow_back,
                semanticLabel: 'Kembali',
                onPressed: () => context.pop(),
              ),
              maxLines: 2,
              overflow: TextOverflow.clip,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenPadding,
                  0,
                  AppDimens.screenPadding,
                  24,
                ),
                children: [
                  UiCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cadangkan data',
                          style: AppTypography.sectionTitle.copyWith(
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        const Text(
                          'Berkas cadangan berisi nama dan nomor WhatsApp. Simpan di tempat yang aman.',
                          style: AppTypography.secondary,
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        settingsAsync.when(
                          loading: () => const Text(
                            'Memuat waktu cadangan...',
                            style: AppTypography.secondary,
                          ),
                          error: (_, _) => const Text(
                            'Terakhir dicadangkan: belum pernah',
                            key: Key('backup-last-never'),
                            style: AppTypography.secondary,
                          ),
                          data: (settings) => Text(
                            settings.lastBackupAt == null
                                ? 'Terakhir dicadangkan: belum pernah'
                                : 'Terakhir dicadangkan: ${DateUtilsApp.formatIsoUtcDisplayWib(settings.lastBackupAt!)}',
                            key: Key(settings.lastBackupAt == null
                                ? 'backup-last-never'
                                : 'backup-last-time'),
                            style: AppTypography.secondary,
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        UiButton(
                          key: const Key('backup-now'),
                          label: 'Cadangkan sekarang',
                          isLoading: _sedangCadangkan,
                          onPressed: _sedangCadangkan ||
                                  _sedangPulihkan ||
                                  _sedangEkspor
                              ? null
                              : _cadangkan,
                        ),
                        const SizedBox(height: 10),
                        UiButton(
                          key: const Key('restore-pick'),
                          label: 'Pulihkan dari berkas',
                          variant: UiButtonVariant.secondary,
                          isLoading: _sedangPulihkan,
                          onPressed: _sedangCadangkan ||
                                  _sedangPulihkan ||
                                  _sedangEkspor
                              ? null
                              : _pulihkan,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Pilih berkas cadangan .json. Data akan digabungkan, bukan menimpa seluruhnya.',
                          style: AppTypography.fieldLabel,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Catatan yang dihapus atau diubah setelah cadangan dibuat tidak akan ditimpa oleh cadangan.',
                          style: AppTypography.fieldLabel,
                        ),
                        if (_pesan != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _pesan!,
                            key: const Key('backup-message'),
                            style: AppTypography.fieldContent.copyWith(
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimens.cardGap),
                  UiCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ekspor laporan',
                          style: AppTypography.sectionTitle.copyWith(
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        Text('Format', style: AppTypography.fieldLabel),
                        const SizedBox(height: AppDimens.mediumGap),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              UiFilterChip(
                                key: const Key('export-pdf'),
                                label: 'PDF',
                                selected: _format == ReportFormat.pdf,
                                onSelected: (_) => setState(
                                  () => _format = ReportFormat.pdf,
                                ),
                              ),
                              const SizedBox(width: AppDimens.mediumGap),
                              UiFilterChip(
                                key: const Key('export-xlsx'),
                                label: 'Excel',
                                selected: _format == ReportFormat.xlsx,
                                onSelected: (_) => setState(
                                  () => _format = ReportFormat.xlsx,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        Text('Isi', style: AppTypography.fieldLabel),
                        const SizedBox(height: AppDimens.mediumGap),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final filter in ExportFilter.values) ...[
                                UiFilterChip(
                                  key: Key('export-filter-${filter.name}'),
                                  label: _labelFilter(filter),
                                  selected: _filter == filter,
                                  onSelected: (_) =>
                                      setState(() => _filter = filter),
                                ),
                                const SizedBox(width: AppDimens.mediumGap),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardPadding),
                        sectionsAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(AppDimens.cardPadding),
                            child: Center(
                              child: LoadingIndicator(message: 'Memuat catatan'),
                            ),
                          ),
                          error: (_, _) => const Text(
                            'Gagal memuat catatan untuk laporan.',
                            style: AppTypography.secondary,
                          ),
                          data: (sections) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${sections.fold<int>(0, (sum, s) => sum + s.rows.length)} catatan akan diekspor.',
                                key: const Key('export-count'),
                                style: AppTypography.secondary,
                              ),
                              const SizedBox(height: AppDimens.cardPadding),
                              UiButton(
                                label: 'Ekspor',
                                isLoading: _sedangEkspor,
                                onPressed: _sedangEkspor ||
                                        _sedangCadangkan ||
                                        _sedangPulihkan
                                    ? null
                                    : () => _ekspor(sections, _format),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _labelFilter(ExportFilter filter) => switch (filter) {
        ExportFilter.semua => 'Semua',
        ExportFilter.belumLunas => 'Belum lunas',
        ExportFilter.bulanIni => 'Bulan ini',
      };

  Future<void> _cadangkan() async {
    setState(() => _sedangCadangkan = true);
    try {
      final pesan = await ref.read(backupControllerProvider.notifier).cadangkan();
      if (!mounted) return;
      if (pesan == 'Cadangan dibatalkan.') return;
      _snack(pesan);
    } catch (_) {
      if (!mounted) return;
      _snack('Gagal membuat cadangan.');
    } finally {
      if (mounted) setState(() => _sedangCadangkan = false);
    }
  }

  Future<void> _pulihkan() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty) return;
    final path = picked.single.path;
    if (path == null) {
      _setPesan('Berkas tidak dapat dibaca.');
      return;
    }

    final file = File(path);
    final sizeError = BackupValidator.validateSize(await file.length());
    if (sizeError != null) {
      _setPesan('Cadangan ditolak: ${sizeError.error}');
      return;
    }

    final raw = await file.readAsString();
    final validation = BackupValidator.fromRaw(raw);
    if (!validation.isValid) {
      // Validasi gagal: database tidak disentuh sama sekali.
      _setPesan('Cadangan ditolak: ${validation.error}');
      return;
    }

    final data = validation.data!;
    if (!mounted) return;
    final setuju = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pulihkan cadangan'),
        content: Text(
          'Ditemukan ${data.debts.length} catatan dan ${data.payments.length} pembayaran. Gabungkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Gabungkan'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;

    setState(() => _sedangPulihkan = true);
    try {
      final result =
          await ref.read(backupControllerProvider.notifier).pulihkan(data);
      if (!mounted) return;
      final total = result.total;
      _setPesan(
        'Selesai. Ditambah ${total.added}, diperbarui ${total.updated}, dilewati ${total.skipped}.',
      );
    } catch (_) {
      if (!mounted) return;
      _setPesan('Gagal memulihkan cadangan.');
    } finally {
      if (mounted) setState(() => _sedangPulihkan = false);
    }
  }

  Future<void> _ekspor(
    List<ExportSection> sections,
    ReportFormat format,
  ) async {
    setState(() => _sedangEkspor = true);
    try {
      final file = await ReportExporter.build(sections, format);
      await ref.read(shareServiceProvider).shareFile(file);
      if (!mounted) return;
      _snack('Laporan dibagikan.');
    } catch (_) {
      if (!mounted) return;
      _snack('Gagal membuat laporan.');
    } finally {
      if (mounted) setState(() => _sedangEkspor = false);
    }
  }

  void _setPesan(String pesan) {
    if (!mounted) return;
    setState(() => _pesan = pesan);
  }

  void _snack(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }
}

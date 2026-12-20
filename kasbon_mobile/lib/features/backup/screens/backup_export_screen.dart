import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backup/backup_validator.dart';
import '../../../core/export/export_rows.dart';
import '../../../core/export/report_exporter.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../providers/backup_provider.dart';

class BackupExportScreen extends ConsumerStatefulWidget {
  const BackupExportScreen({super.key});

  @override
  ConsumerState<BackupExportScreen> createState() => _BackupExportScreenState();
}

class _BackupExportScreenState extends ConsumerState<BackupExportScreen> {
  ExportFilter _filter = ExportFilter.semua;
  String? _pesan;
  bool _sedangCadangkan = false;
  bool _sedangPulihkan = false;
  bool _sedangEkspor = false;

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(appSettingsProvider);
    final sectionsAsync = ref.watch(exportSectionsProvider(_filter));

    return Scaffold(
      appBar: AppBar(title: const Text('Cadangkan & Ekspor')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _Card(
            judul: 'Cadangkan',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Berkas cadangan berisi nama dan nomor WhatsApp. Simpan di tempat yang aman.',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 8),
                settingsAsync.when(
                  loading: () => const Text(
                    'Memuat waktu cadangan...',
                    style: AppTextStyles.caption,
                  ),
                  error: (_, _) => const Text(
                    'Terakhir dicadangkan: belum pernah',
                    key: Key('backup-last-never'),
                    style: AppTextStyles.caption,
                  ),
                  data: (settings) => Text(
                    settings.lastBackupAt == null
                        ? 'Terakhir dicadangkan: belum pernah'
                        : 'Terakhir dicadangkan: ${DateUtilsApp.formatIsoUtcDisplayWib(settings.lastBackupAt!)}',
                    key: Key(settings.lastBackupAt == null
                        ? 'backup-last-never'
                        : 'backup-last-time'),
                    style: AppTextStyles.caption,
                  ),
                ),
                const SizedBox(height: 12),
                AppButton(
                  key: const Key('backup-now'),
                  label: 'Cadangkan sekarang',
                  isLoading: _sedangCadangkan,
                  onPressed: _sedangCadangkan ? null : _cadangkan,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Card(
            judul: 'Pulihkan dari berkas',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pilih berkas cadangan .json. Data akan digabungkan, bukan menimpa seluruhnya.',
                  style: AppTextStyles.body,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Catatan yang dihapus atau diubah setelah cadangan dibuat tidak akan ditimpa oleh cadangan.',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 12),
                AppButton(
                  key: const Key('restore-pick'),
                  label: 'Pilih berkas cadangan',
                  isLoading: _sedangPulihkan,
                  onPressed: _sedangPulihkan ? null : _pulihkan,
                ),
                if (_pesan != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _pesan!,
                    key: const Key('backup-message'),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.arang,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Card(
            judul: 'Ekspor laporan',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final filter in ExportFilter.values)
                      ChoiceChip(
                        key: Key('export-filter-${filter.name}'),
                        label: Text(_labelFilter(filter)),
                        selected: _filter == filter,
                        onSelected: (_) =>
                            setState(() => _filter = filter),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                sectionsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => const Text(
                    'Gagal memuat catatan untuk laporan.',
                    style: AppTextStyles.caption,
                  ),
                  data: (sections) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${sections.fold<int>(0, (sum, s) => sum + s.rows.length)} catatan akan diekspor.',
                        key: const Key('export-count'),
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              key: const Key('export-pdf'),
                              label: 'PDF',
                              fullWidth: false,
                              isOutlined: true,
                              isLoading: _sedangEkspor,
                              onPressed: _sedangEkspor
                                  ? null
                                  : () => _ekspor(sections, ReportFormat.pdf),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppButton(
                              key: const Key('export-xlsx'),
                              label: 'Excel',
                              fullWidth: false,
                              isOutlined: true,
                              isLoading: _sedangEkspor,
                              onPressed: _sedangEkspor
                                  ? null
                                  : () => _ekspor(sections, ReportFormat.xlsx),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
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

class _Card extends StatelessWidget {
  const _Card({required this.judul, required this.child});

  final String judul;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(judul, style: AppTextStyles.title),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

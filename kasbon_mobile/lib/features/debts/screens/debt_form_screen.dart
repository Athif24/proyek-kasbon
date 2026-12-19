import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/contact_api.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/loading_indicator.dart';
import '../providers/debt_form_provider.dart';
import '../widgets/date_picker_field.dart';

class DebtFormScreen extends ConsumerStatefulWidget {
  const DebtFormScreen({super.key, this.debtId});

  final String? debtId;

  @override
  ConsumerState<DebtFormScreen> createState() => _DebtFormScreenState();
}

class _DebtFormScreenState extends ConsumerState<DebtFormScreen> {
  final _namaController = TextEditingController();
  final _nomorController = TextEditingController();
  bool _controllersDisiapkan = false;

  String get _arg => widget.debtId ?? '';

  @override
  void dispose() {
    _namaController.dispose();
    _nomorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(debtFormProvider(_arg));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.debtId == null ? 'Tambah catatan' : 'Edit catatan'),
      ),
      body: SafeArea(
        child: form.when(
          data: (state) => _buildForm(context, ref, state),
          loading: () => const LoadingIndicator(message: 'Memuat catatan'),
          error: (_, _) => const Center(
            child: Text('Catatan tidak ditemukan'),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, WidgetRef ref, DebtFormState state) {
    if (!_controllersDisiapkan) {
      _namaController.text = state.nama;
      _nomorController.text = state.nomorWa;
      _controllersDisiapkan = true;
    }

    final notifier = ref.read(debtFormProvider(_arg).notifier);
    final warna = state.arah == DebtDirection.piutang
        ? AppColors.piutang
        : AppColors.hutang;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        SizedBox(
          height: 48,
          child: SegmentedButton<DebtDirection>(
            segments: [
              ButtonSegment(
                value: DebtDirection.hutangSaya,
                label: Text(DebtDirection.hutangSaya.label),
              ),
              ButtonSegment(
                value: DebtDirection.piutang,
                label: Text(DebtDirection.piutang.label),
              ),
            ],
            selected: {state.arah},
            onSelectionChanged: (values) {
              if (values.isNotEmpty) notifier.setArah(values.first);
            },
          ),
        ),
        const SizedBox(height: 24),
        Text(
          MoneyUtils.formatRupiah(MoneyUtils.parseRupiah(state.nominal)),
          key: const Key('form-nominal-preview'),
          style: AppTextStyles.heading.copyWith(color: warna, fontSize: 32),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('form-nominal'),
          initialValue: state.nominal,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Nominal',
            prefixText: 'Rp ',
            errorText: state.fieldErrors['nominal'],
          ),
          onChanged: notifier.setNominal,
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('form-nama'),
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama',
                  errorText: state.fieldErrors['nama'],
                ),
                onChanged: notifier.setNama,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 56,
              child: OutlinedButton(
                key: const Key('form-kontak'),
                onPressed: () async {
                  final hasil = await context.push<ContactInfo>(
                    RoutePaths.contactPicker,
                  );
                  if (hasil == null || !context.mounted) return;
                  _namaController.text = hasil.nama;
                  _nomorController.text = hasil.nomor;
                  notifier.setNama(hasil.nama);
                  notifier.setNomorWa(hasil.nomor);
                },
                child: const Text('Kontak'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('form-nomor-wa'),
          controller: _nomorController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Nomor WhatsApp (opsional)',
            hintText: '08xxxxxxxxxx',
          ),
          onChanged: notifier.setNomorWa,
        ),
        const SizedBox(height: 16),
        DatePickerField(
          label: 'Tanggal pinjam',
          value: state.tanggalPinjam,
          onChanged: notifier.setTanggalPinjam,
        ),
        const SizedBox(height: 16),
        DatePickerField(
          label: 'Jatuh tempo',
          value: state.jatuhTempo,
          errorText: state.fieldErrors['jatuhTempo'],
          onChanged: notifier.setJatuhTempo,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('form-catatan'),
          initialValue: state.catatan,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
          onChanged: notifier.setCatatan,
        ),
        const SizedBox(height: 16),
        Text('Pengingat', style: AppTextStyles.label),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            SizedBox(
              height: 44,
              child: FilterChip(
                label: const Text('H-3'),
                selected: state.pengingatH3,
                onSelected: notifier.setPengingatH3,
              ),
            ),
            SizedBox(
              height: 44,
              child: FilterChip(
                label: const Text('H-1'),
                selected: state.pengingatH1,
                onSelected: notifier.setPengingatH1,
              ),
            ),
            SizedBox(
              height: 44,
              child: FilterChip(
                label: const Text('Hari H'),
                selected: state.pengingatH0,
                onSelected: notifier.setPengingatH0,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Pengingat dijadwalkan pukul ${ (ref.watch(appSettingsProvider).valueOrNull ?? AppSettingsData.defaults()).reminderTimeLabel.replaceAll(':', '.') } WIB (H-3, H-1, dan Hari H).',
          style: AppTextStyles.caption,
        ),
        if (state.errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            state.errorMessage!,
            style: AppTextStyles.body.copyWith(color: AppColors.hutang),
          ),
        ],
        const SizedBox(height: 24),
        AppButton(
          key: const Key('form-simpan'),
          label: 'Simpan',
          isLoading: state.isSaving,
          onPressed: state.isSaving
              ? null
              : () async {
                  final id = await notifier.submit();
                  if (id == null || !context.mounted) return;
                  final ditolak = ref.read(debtFormProvider(_arg)).value
                          ?.notifikasiDitolak ==
                      true;
                  if (ditolak) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Izin notifikasi ditolak. Pengingat tidak akan tampil.',
                        ),
                      ),
                    );
                  }
                  // Buang state form yang sudah dipakai agar pembukaan
                  // berikutnya (Tambah/Edit) selalu mulai dari data terbaru.
                  ref.invalidate(debtFormProvider(_arg));
                  // Provider submit sudah meng-invalidasi daftar dan Beranda,
                  // jadi layar sebelumnya langsung ter-refresh setelah pop.
                  context.pop();
                },
        ),
      ],
    );
  }
}

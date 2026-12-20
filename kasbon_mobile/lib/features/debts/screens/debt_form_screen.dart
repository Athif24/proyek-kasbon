import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/contact_api.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/money_utils.dart';
import '../../../models/enums/debt_direction.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/loading_indicator.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_field.dart';
import '../../../widgets/ui_filter_chip.dart';
import '../../../widgets/ui_round_button.dart';
import '../../../widgets/ui_segmented_control.dart';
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
  final _catatanController = TextEditingController();
  bool _controllersDisiapkan = false;

  String get _arg => widget.debtId ?? '';

  @override
  void dispose() {
    _namaController.dispose();
    _nomorController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  void _sinkronkanController(DebtFormState state) {
    if (_controllersDisiapkan) return;
    _namaController.text = state.nama;
    _nomorController.text = state.nomorWa;
    _catatanController.text = state.catatan;
    _controllersDisiapkan = true;
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(debtFormProvider(_arg));
    final settings = ref.watch(appSettingsProvider).value ?? AppSettingsData.defaults();

    return Scaffold(
      backgroundColor: AppColors.krem,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: asyncState.when(
          loading: () => const LoadingIndicator(),
          error: (e, _) => Center(child: Text('Gagal memuat form: $e')),
          data: (state) {
            _sinkronkanController(state);
            final notifier = ref.read(debtFormProvider(_arg).notifier);
            final isEdit = widget.debtId != null && widget.debtId!.isNotEmpty;
            final judul = isEdit ? 'Ubah catatan' : 'Catatan baru';
            final labelNama = state.arah == DebtDirection.piutang
                ? 'Nama'
                : 'Berhutang kepada';
            final jam = '${settings.reminderHour.toString().padLeft(2, '0')}.${settings.reminderMinute.toString().padLeft(2, '0')}';

            return Column(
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
                          judul,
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
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.screenPadding,
                      0,
                      AppDimens.screenPadding,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        UiSegmentedControl(
                          labels: const ['Saya berhutang', 'Orang berhutang'],
                          selectedIndex: state.arah == DebtDirection.hutangSaya ? 0 : 1,
                          onChanged: (index) {
                            notifier.setArah(
                              index == 0 ? DebtDirection.hutangSaya : DebtDirection.piutang,
                            );
                          },
                        ),
                        const SizedBox(height: AppDimens.cardGap),
                        _KartuNominal(
                          value: state.nominal,
                          errorText: state.fieldErrors['nominal'],
                          onChanged: notifier.setNominal,
                        ),
                        const SizedBox(height: AppDimens.cardGap),
                        UiCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _FieldDenganKontak(
                                label: labelNama,
                                controller: _namaController,
                                errorText: state.fieldErrors['nama'],
                                onChanged: notifier.setNama,
                                onPilihKontak: () async {
                                  final hasil = await context.pushNamed<ContactInfo>(
                                    RouteNames.contactPicker,
                                  );
                                  if (hasil != null) {
                                    _namaController.text = hasil.nama;
                                    _nomorController.text = hasil.nomor;
                                    notifier.setKontak(nama: hasil.nama, nomorWa: hasil.nomor);
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                              UiField(
                                key: const Key('form-nomor-wa'),
                                label: 'Nomor WhatsApp (opsional)',
                                hint: '08xxxxxxxxxx',
                                controller: _nomorController,
                                keyboardType: TextInputType.phone,
                                onChanged: notifier.setNomorWa,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: DatePickerField(
                                      label: 'Tanggal pinjam',
                                      value: state.tanggalPinjam,
                                      onChanged: notifier.setTanggalPinjam,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DatePickerField(
                                      label: 'Jatuh tempo',
                                      value: state.jatuhTempo,
                                      errorText: state.fieldErrors['jatuhTempo'],
                                      onChanged: notifier.setJatuhTempo,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              UiField(
                                key: const Key('form-catatan'),
                                label: 'Catatan',
                                hint: 'Catatan (opsional)',
                                controller: _catatanController,
                                onChanged: notifier.setCatatan,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppDimens.cardGap),
                        Text('Ingatkan saya', style: AppTypography.fieldLabel),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            UiFilterChip(
                              label: 'H-3',
                              selected: state.pengingatH3,
                              onSelected: (v) => notifier.setPengingatH3(v),
                            ),
                            UiFilterChip(
                              label: 'H-1',
                              selected: state.pengingatH1,
                              onSelected: (v) => notifier.setPengingatH1(v),
                            ),
                            UiFilterChip(
                              label: 'Hari H',
                              selected: state.pengingatH0,
                              onSelected: (v) => notifier.setPengingatH0(v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Pengingat dikirim pukul $jam WIB.',
                          style: AppTypography.secondary.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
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
                    child: UiButton(
                      key: const Key('form-simpan'),
                      label: 'Simpan catatan',
                      isLoading: state.isSaving,
                      onPressed: state.isSaving ? null : () => _simpan(context, ref),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _simpan(BuildContext context, WidgetRef ref) async {
    final id = await ref.read(debtFormProvider(_arg).notifier).submit();
    if (!context.mounted) return;
    if (id != null) {
      final result = ref.read(debtFormProvider(_arg)).value;
      if (result?.notifikasiDitolak == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Izin notifikasi ditolak. Pengingat tidak akan tampil.',
            ),
          ),
        );
      }
      ref.invalidate(debtFormProvider(_arg));
      context.pop();
    }
  }
}

class _KartuNominal extends StatefulWidget {
  const _KartuNominal({
    required this.value,
    required this.errorText,
    required this.onChanged,
  });

  final String value;
  final String? errorText;
  final ValueChanged<String> onChanged;

  @override
  State<_KartuNominal> createState() => _KartuNominalState();
}

class _KartuNominalState extends State<_KartuNominal> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.value));
  }

  @override
  void didUpdateWidget(covariant _KartuNominal oldWidget) {
    super.didUpdateWidget(oldWidget);
    final formatted = _format(widget.value);
    if (formatted != _controller.text) {
      _controller.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _format(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final number = int.tryParse(digits) ?? 0;
    if (number == 0) return '';
    return MoneyUtils.formatRupiah(number);
  }

  @override
  Widget build(BuildContext context) {
    return UiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text(
            'Nominal',
            style: TextStyle(
              fontFamily: AppTextStyles.bodyFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.teksSekunder,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('form-nominal'),
            controller: _controller,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTypography.formAmount,
            decoration: InputDecoration(
              hintText: 'Rp 0',
              hintStyle: AppTypography.formAmount.copyWith(
                color: AppColors.teksSekunder.withValues(alpha: 0.45),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              errorText: widget.errorText,
            ),
            onChanged: (v) {
              final formatted = _format(v);
              if (formatted != _controller.text) {
                _controller.value = TextEditingValue(
                  text: formatted,
                  selection: TextSelection.collapsed(offset: formatted.length),
                );
              }
              widget.onChanged(formatted);
            },
          ),
        ],
      ),
    );
  }
}

class _FieldDenganKontak extends StatelessWidget {
  const _FieldDenganKontak({
    required this.label,
    required this.controller,
    required this.errorText,
    required this.onChanged,
    required this.onPilihKontak,
  });

  final String label;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final VoidCallback onPilihKontak;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppDimens.inputRadius),
      borderSide: BorderSide.none,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTypography.fieldLabel),
        const SizedBox(height: 6),
        Stack(
          alignment: Alignment.centerRight,
          children: [
            TextField(
              key: const Key('form-nama'),
              controller: controller,
              style: AppTypography.fieldContent,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: 'Nama',
                hintStyle: AppTypography.fieldContent.copyWith(
                  color: AppColors.teksSekunder.withValues(alpha: 0.8),
                ),
                filled: true,
                fillColor: AppColors.krem,
                isDense: true,
                contentPadding: const EdgeInsets.fromLTRB(14, 14, 100, 14),
                border: border,
                enabledBorder: border,
                focusedBorder: border,
                errorBorder: border,
                focusedErrorBorder: border,
                errorText: errorText,
              ),
            ),
            Positioned(
              right: 6,
              child: SizedBox(
                height: 36,
                child: Material(
                  color: AppColors.avatar1Bg,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: const Key('form-kontak'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: onPilihKontak,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 16,
                            color: AppColors.avatar1Teks,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Kontak',
                            style: AppTypography.fieldLabel.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.avatar1Teks,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

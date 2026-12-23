import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/whatsapp_template_utils.dart';
import '../../../widgets/ui_button.dart';
import '../../../widgets/ui_card.dart';
import '../../../widgets/ui_filter_chip.dart';
import '../../../widgets/ui_header.dart';
import '../../../widgets/ui_round_button.dart';
import '../../../widgets/ui_segmented_control.dart';

class WaTemplateEditorScreen extends ConsumerStatefulWidget {
  const WaTemplateEditorScreen({super.key});

  @override
  ConsumerState<WaTemplateEditorScreen> createState() =>
      _WaTemplateEditorScreenState();
}

class _WaTemplateEditorScreenState extends ConsumerState<WaTemplateEditorScreen> {
  int _indeks = 0;
  final _piutangController = TextEditingController();
  final _hutangController = TextEditingController();
  final _piutangFocus = FocusNode();
  final _hutangFocus = FocusNode();
  String? _errorPiutang;
  String? _errorHutang;
  bool _loaded = false;
  bool _menyimpan = false;
  bool _mengembalikan = false;

  @override
  void initState() {
    super.initState();
    _piutangController.addListener(() => setState(() {}));
    _hutangController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _piutangController.dispose();
    _hutangController.dispose();
    _piutangFocus.dispose();
    _hutangFocus.dispose();
    super.dispose();
  }

  void _loadOnce(AppSettingsData settings) {
    if (_loaded) return;
    _piutangController.text = settings.waTemplatePiutang;
    _hutangController.text = settings.waTemplateHutang;
    _loaded = true;
  }

  void _insertPlaceholder(String token) {
    final isPiutang = _indeks == 0;
    final c = isPiutang ? _piutangController : _hutangController;
    final focus = isPiutang ? _piutangFocus : _hutangFocus;
    final text = c.text;
    final sel = c.selection;
    final start = (sel.start >= 0 && sel.start <= text.length) ? sel.start : text.length;
    final end = (sel.end >= 0 && sel.end <= text.length && sel.end >= start)
        ? sel.end
        : start;
    final next = text.replaceRange(start, end, token);
    c.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    focus.requestFocus();
    setState(() {});
  }

  String _preview(String template) {
    return WhatsappTemplateUtils.render(
      template,
      nama: 'Budi',
      nominal: 'Rp 900.000',
      tanggal: '16 Des 2026',
    );
  }

  Future<void> _simpan() async {
    if (_menyimpan || _mengembalikan) return;
    final p = _piutangController.text.trim();
    final h = _hutangController.text.trim();
    final eP = WhatsappTemplateUtils.validate(p);
    final eH = WhatsappTemplateUtils.validate(h);
    setState(() {
      _errorPiutang = eP;
      _errorHutang = eH;
    });
    if (eP != null) {
      setState(() => _indeks = 0);
      return;
    }
    if (eH != null) {
      setState(() => _indeks = 1);
      return;
    }

    setState(() => _menyimpan = true);
    try {
      final notifier = ref.read(appSettingsProvider.notifier);
      await notifier.setWaTemplatePiutang(p);
      await notifier.setWaTemplateHutang(h);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Template disimpan')),
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Future<void> _kembalikanBawaan() async {
    if (_menyimpan || _mengembalikan) return;
    setState(() => _mengembalikan = true);
    try {
      final isPiutang = _indeks == 0;
      final notifier = ref.read(appSettingsProvider.notifier);
      if (isPiutang) {
        await notifier.resetWaTemplatePiutang();
        _piutangController.text = AppSettingDefaults.waTemplatePiutang;
        setState(() => _errorPiutang = null);
      } else {
        await notifier.resetWaTemplateHutang();
        _hutangController.text = AppSettingDefaults.waTemplateHutang;
        setState(() => _errorHutang = null);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Template dikembalikan ke bawaan')),
      );
    } finally {
      if (mounted) setState(() => _mengembalikan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettingsData.defaults();
    _loadOnce(settings);

    final isPiutang = _indeks == 0;
    final controller =
        isPiutang ? _piutangController : _hutangController;
    final focus = isPiutang ? _piutangFocus : _hutangFocus;
    final error = isPiutang ? _errorPiutang : _errorHutang;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomInset + AppDimens.cardPadding),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ScreenHeader(
                title: 'Template pesan',
                titleStyle: AppTypography.screenTitle.copyWith(fontSize: 22),
                leading: UiRoundButton(
                  icon: Icons.arrow_back,
                  semanticLabel: 'Kembali',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.screenPadding,
                ),
                child: UiSegmentedControl(
                  labels: const ['Piutang', 'Hutang saya'],
                  selectedIndex: _indeks,
                  onChanged: (index) => setState(() => _indeks = index),
                ),
              ),
              const SizedBox(height: AppDimens.mediumGap),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.screenPadding,
                ),
                child: KeyedSubtree(
                  key: isPiutang
                      ? const Key('wa-template-piutang-tab')
                      : const Key('wa-template-hutang-tab'),
                  child: _EditorTab(
                    controller: controller,
                    focusNode: focus,
                    errorText: error,
                    preview: _preview(controller.text),
                    onInsert: _insertPlaceholder,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimens.screenPadding,
                  AppDimens.mediumGap,
                  AppDimens.screenPadding,
                  0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UiButton(
                      key: const Key('wa-template-save'),
                      label: 'Simpan template',
                      isLoading: _menyimpan,
                      onPressed: _menyimpan || _mengembalikan ? null : _simpan,
                    ),
                    const SizedBox(height: 10),
                    UiButton(
                      key: const Key('wa-template-reset'),
                      label: 'Kembalikan ke bawaan',
                      variant: UiButtonVariant.secondary,
                      isLoading: _mengembalikan,
                      onPressed:
                          _menyimpan || _mengembalikan ? null : _kembalikanBawaan,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorTab extends StatelessWidget {
  const _EditorTab({
    required this.controller,
    required this.focusNode,
    required this.errorText,
    required this.preview,
    required this.onInsert,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? errorText;
  final String preview;
  final void Function(String) onInsert;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UiCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Isi pesan', style: AppTypography.fieldLabel),
              const SizedBox(height: AppDimens.mediumGap),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.krem,
                  borderRadius: BorderRadius.circular(AppDimens.inputRadius),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 110),
                  child: TextFormField(
                    key: const Key('wa-template-field'),
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 5,
                    maxLines: null,
                    maxLength: 500,
                    style: AppTypography.fieldContent.copyWith(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Tulis pesan WhatsApp...',
                      hintStyle: AppTypography.fieldContent.copyWith(
                        fontSize: 14,
                        color: AppColors.teksSekunder.withValues(alpha: 0.8),
                      ),
                      errorText: errorText,
                      filled: true,
                      fillColor: AppColors.krem,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppDimens.fieldPaddingHorizontal,
                        vertical: AppDimens.fieldPaddingHorizontal,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppDimens.mediumGap),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final token in const ['{nama}', '{nominal}', '{tanggal}']) ...[
                      UiFilterChip(
                        key: Key('chip-$token'),
                        label: token,
                        selected: false,
                        onSelected: (_) => onInsert(token),
                      ),
                      const SizedBox(width: AppDimens.mediumGap),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimens.cardGap),
        Text('Pratinjau', style: AppTypography.fieldLabel),
        const SizedBox(height: AppDimens.mediumGap),
        Container(
          key: const Key('wa-template-preview'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.avatar1Bg,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(18),
            ),
          ),
          child: Text(
            preview.isEmpty ? '-' : preview,
            style: AppTypography.fieldContent.copyWith(
              fontSize: 14,
              height: 1.5,
              color: const Color(0xFF3A2A05),
            ),
          ),
        ),
        const SizedBox(height: AppDimens.mediumGap),
        Text(
          'Contoh: Budi, Rp 900.000, 16 Des 2026. Placeholder tak dikenal dibiarkan apa adanya.',
          style: AppTypography.secondary,
        ),
      ],
    );
  }
}

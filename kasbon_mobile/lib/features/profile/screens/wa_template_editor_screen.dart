import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/settings/providers/settings_provider.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/whatsapp_template_utils.dart';
import '../../../widgets/app_button.dart';

class WaTemplateEditorScreen extends ConsumerStatefulWidget {
  const WaTemplateEditorScreen({super.key});

  @override
  ConsumerState<WaTemplateEditorScreen> createState() => _WaTemplateEditorScreenState();
}

class _WaTemplateEditorScreenState extends ConsumerState<WaTemplateEditorScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  final _piutangController = TextEditingController();
  final _hutangController = TextEditingController();
  final _piutangFocus = FocusNode();
  final _hutangFocus = FocusNode();
  String? _errorPiutang;
  String? _errorHutang;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _piutangController.addListener(() => setState(() {}));
    _hutangController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tab.dispose();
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
    final isPiutang = _tab.index == 0;
    final c = isPiutang ? _piutangController : _hutangController;
    final focus = isPiutang ? _piutangFocus : _hutangFocus;
    final text = c.text;
    final sel = c.selection;
    final start = (sel.start >= 0 && sel.start <= text.length) ? sel.start : text.length;
    final end = (sel.end >= 0 && sel.end <= text.length && sel.end >= start) ? sel.end : start;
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
    final p = _piutangController.text.trim();
    final h = _hutangController.text.trim();
    final eP = WhatsappTemplateUtils.validate(p);
    final eH = WhatsappTemplateUtils.validate(h);
    setState(() {
      _errorPiutang = eP;
      _errorHutang = eH;
    });
    if (eP != null) {
      _tab.animateTo(0);
      return;
    }
    if (eH != null) {
      _tab.animateTo(1);
      return;
    }
    final notifier = ref.read(appSettingsProvider.notifier);
    await notifier.setWaTemplatePiutang(p);
    await notifier.setWaTemplateHutang(h);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Template disimpan')),
    );
    Navigator.of(context).pop();
  }

  Future<void> _kembalikanBawaan() async {
    final isPiutang = _tab.index == 0;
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
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider).valueOrNull ?? AppSettingsData.defaults();
    _loadOnce(settings);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Template pesan WhatsApp'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [Tab(text: 'Piutang'), Tab(text: 'Hutang saya')],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: TabBarView(
                controller: _tab,
                children: [
                  _EditorTab(
                    key: const Key('wa-template-piutang-tab'),
                    controller: _piutangController,
                    focusNode: _piutangFocus,
                    errorText: _errorPiutang,
                    preview: _preview(_piutangController.text),
                    onInsert: _insertPlaceholder,
                  ),
                  _EditorTab(
                    key: const Key('wa-template-hutang-tab'),
                    controller: _hutangController,
                    focusNode: _hutangFocus,
                    errorText: _errorHutang,
                    preview: _preview(_hutangController.text),
                    onInsert: _insertPlaceholder,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    key: const Key('wa-template-save'),
                    label: 'Simpan',
                    onPressed: _simpan,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('wa-template-reset'),
                    onPressed: _kembalikanBawaan,
                    child: const Text('Kembalikan ke bawaan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorTab extends StatelessWidget {
  const _EditorTab({
    super.key,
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Isi template', style: AppTextStyles.label),
        const SizedBox(height: 8),
        TextField(
          key: const Key('wa-template-field'),
          controller: controller,
          focusNode: focusNode,
          minLines: 4,
          maxLines: 8,
          maxLength: 500,
          decoration: InputDecoration(
            hintText: 'Tulis pesan WhatsApp...',
            errorText: errorText,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Text('Sisipkan placeholder', style: AppTextStyles.label),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final token in const ['{nama}', '{nominal}', '{tanggal}'])
              ActionChip(
                key: Key('chip-$token'),
                label: Text(token),
                onPressed: () => onInsert(token),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Pratinjau', style: AppTextStyles.label),
        const SizedBox(height: 8),
        Container(
          key: const Key('wa-template-preview'),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(preview.isEmpty ? '-' : preview, style: AppTextStyles.body),
        ),
        const SizedBox(height: 8),
        Text(
          'Contoh: Budi, Rp 900.000, 16 Des 2026. Placeholder tak dikenal dibiarkan apa adanya.',
          style: AppTextStyles.caption,
        ),
      ],
    );
  }
}

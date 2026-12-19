import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/contact_api.dart';
import '../../../core/services/service_providers.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/loading_indicator.dart';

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
      _snack('Izin kontak ditolak. Ketik nomor manual.');
      return;
    }
    await _cari(_controller.text);
  }

  Future<void> _cari(String query) async {
    if (_denied) return;
    setState(() => _loading = true);
    final results = await ref.read(contactServiceProvider).cari(query);
    if (!mounted) return;
    setState(() {
      _hasil = results;
      _loading = false;
    });
  }

  void _snack(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan)),
    );
  }

  String _inisial(String nama) {
    final kata = nama.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    return kata.map((s) => s[0].toUpperCase()).take(2).join();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih kontak')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                key: const Key('contact-search'),
                controller: _controller,
                decoration: const InputDecoration(
                  labelText: 'Cari nama atau nomor',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _cari,
              ),
            ),
            Expanded(
              child: _loading
                  ? const LoadingIndicator(message: 'Memuat kontak')
                  : _hasil.isEmpty
                      ? const Center(
                          child: Text('Tidak ada kontak yang cocok'),
                        )
                      : ListView.builder(
                          key: const Key('contact-list'),
                          itemCount: _hasil.length,
                          itemBuilder: (context, index) {
                            final item = _hasil[index];
                            final dipilih = item.nomor == _selected?.nomor;
                            return ListTile(
                              key: Key('contact-${item.nomor}'),
                              leading: CircleAvatar(
                                child: Text(
                                  _inisial(item.nama),
                                  key: Key('avatar-${item.nomor}'),
                                ),
                              ),
                              title: Text(item.nama),
                              subtitle: Text(item.nomor),
                              trailing: dipilih
                                  ? const Icon(Icons.check_circle,
                                      color: Colors.green)
                                  : null,
                              selected: dipilih,
                              onTap: () {
                                setState(() => _selected = item);
                              },
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  AppButton(
                    key: const Key('contact-pakai'),
                    label: 'Pakai kontak ini',
                    onPressed: _selected == null
                        ? null
                        : () => context.pop(_selected),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    key: const Key('contact-manual'),
                    onPressed: () => context.pop(),
                    child: const Text('Ketik nomor manual'),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../routes/route_names.dart';
import '../providers/auth_gate_provider.dart';
import '../providers/auth_provider.dart';
import '../validators/auth_validators.dart';
import '../widgets/auth_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _wa = TextEditingController();
  final _password = TextEditingController();
  String? _namaErr;
  String? _emailErr;
  String? _waErr;
  String? _passErr;
  bool _obscure = true;

  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    _wa.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final namaErr = AuthValidators.nama(_nama.text);
    final emailErr = AuthValidators.email(_email.text);
    final waErr = AuthValidators.nomorWa(_wa.text);
    final passErr = AuthValidators.password(_password.text);
    setState(() {
      _namaErr = namaErr;
      _emailErr = emailErr;
      _waErr = waErr;
      _passErr = passErr;
    });
    if (namaErr != null || emailErr != null || waErr != null || passErr != null) {
      return;
    }

    final ok = await ref
        .read(authControllerProvider.notifier)
        .register(
          nama: _nama.text,
          email: _email.text,
          password: _password.text,
          nomorWa: AuthValidators.normalizeOptionalNomorWa(_wa.text),
        );
    if (!mounted) return;
    if (ok) {
      ref.read(authGateProvider.notifier).clearBlockedMessage();
      await ref.read(authGateProvider.notifier).refreshOwner();
      if (!mounted) return;
      context.go(RoutePaths.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final blocked = ref.watch(authGateProvider).state.blockedMessage;

    return AuthScaffold(
      title: 'Buat akun',
      subtitle: 'Cukup satu kali, lalu tetap masuk di perangkat ini.',
      headerBottom: Align(
        alignment: Alignment.centerLeft,
        child: Image.asset(
          AssetPaths.logoKasbon,
          width: 48,
          height: 48,
          semanticLabel: 'Logo Kasbon',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorText(blocked ?? auth.error),
          AuthField(
            label: 'Nama',
            controller: _nama,
            hint: 'Nama Anda',
            errorText: _namaErr,
            textInputAction: TextInputAction.next,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
          ),
          const SizedBox(height: 14),
          AuthField(
            label: 'Email',
            controller: _email,
            hint: 'nama@email.com',
            keyboardType: TextInputType.emailAddress,
            errorText: _emailErr,
            textInputAction: TextInputAction.next,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
          ),
          const SizedBox(height: 14),
          AuthField(
            label: 'Nomor WhatsApp (opsional)',
            controller: _wa,
            hint: '62812xxxxxxx',
            keyboardType: TextInputType.phone,
            errorText: _waErr,
            textInputAction: TextInputAction.next,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
          ),
          const SizedBox(height: 14),
          AuthField(
            label: 'Password',
            controller: _password,
            hint: 'Minimal 8 karakter',
            obscureText: _obscure,
            errorText: _passErr,
            textInputAction: TextInputAction.done,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Pastikan email benar, dipakai untuk reset password.',
            style: TextStyle(fontSize: 12, color: Color(0xFF6A645A)),
          ),
          const SizedBox(height: 16),
          AuthPrimaryButton(
            label: 'Buat akun',
            loading: auth.loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 10),
          AuthFooterLink(
            text: 'Sudah punya akun? ',
            action: 'Masuk',
            onTap: () => context.go(RoutePaths.login),
          ),
        ],
      ),
    );
  }
}

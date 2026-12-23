import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../routes/route_names.dart';
import '../providers/auth_gate_provider.dart';
import '../providers/auth_provider.dart';
import '../validators/auth_validators.dart';
import '../widgets/auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailErr;
  String? _passErr;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final emailErr = AuthValidators.email(_email.text);
    final passErr = _password.text.isEmpty ? 'Password wajib diisi.' : null;
    setState(() {
      _emailErr = emailErr;
      _passErr = passErr;
    });
    if (emailErr != null || passErr != null) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .signIn(email: _email.text, password: _password.text);
    if (!mounted) return;
    if (ok) {
      ref.read(authGateProvider.notifier).clearBlockedMessage();
      // refresh owner state agar router redirect mengizinkan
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
      title: 'Masuk',
      subtitle: 'Lanjutkan mencatat hutang dan piutang Anda.',
      headerBottom: Center(
        child: Image.asset(
          AssetPaths.logoKasbon,
          width: 200,
          semanticLabel: 'Logo Kasbon',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorText(blocked ?? auth.error),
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
            label: 'Password',
            controller: _password,
            hint: 'Masukkan password',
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
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => context.push(RoutePaths.forgotPassword),
              child: const Text(
                'Lupa password?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8A5A00),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          AuthPrimaryButton(
            label: 'Masuk',
            loading: auth.loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 10),
          AuthFooterLink(
            text: 'Belum punya akun? ',
            action: 'Daftar',
            onTap: () => context.go(RoutePaths.register),
          ),
        ],
      ),
    );
  }
}

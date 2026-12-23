import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../validators/auth_validators.dart';
import '../widgets/auth_widgets.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _oldPass = TextEditingController();
  final _newPass = TextEditingController();
  final _confirm = TextEditingController();
  String? _oldErr;
  String? _newErr;
  String? _confirmErr;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _oldPass.dispose();
    _newPass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final oldErr = _oldPass.text.isEmpty ? 'Password lama wajib diisi.' : null;
    final newErr = AuthValidators.password(_newPass.text);
    final confirmErr = _confirm.text != _newPass.text
        ? 'Ulangi password baru harus sama.'
        : null;
    setState(() {
      _oldErr = oldErr;
      _newErr = newErr;
      _confirmErr = confirmErr;
    });
    if (oldErr != null || newErr != null || confirmErr != null) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .changePassword(oldPassword: _oldPass.text, newPassword: _newPass.text);
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Password diganti')));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return AuthScaffold(
      title: 'Ganti password',
      subtitle: 'Masukkan password lama untuk memastikan ini Anda.',
      leading: AuthBackButton(onPressed: () => context.pop()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorText(auth.error),
          AuthField(
            label: 'Password lama',
            controller: _oldPass,
            hint: 'Password lama',
            obscureText: _obscureOld,
            errorText: _oldErr,
            textInputAction: TextInputAction.next,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _obscureOld = !_obscureOld),
              icon: Icon(
                _obscureOld
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: _obscureOld
                  ? 'Tampilkan password'
                  : 'Sembunyikan password',
            ),
          ),
          const SizedBox(height: 14),
          AuthField(
            label: 'Password baru',
            controller: _newPass,
            hint: 'Minimal 8 karakter',
            obscureText: _obscureNew,
            errorText: _newErr,
            textInputAction: TextInputAction.next,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
              icon: Icon(
                _obscureNew
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: _obscureNew
                  ? 'Tampilkan password'
                  : 'Sembunyikan password',
            ),
          ),
          const SizedBox(height: 14),
          AuthField(
            label: 'Ulangi password baru',
            controller: _confirm,
            hint: 'Ulangi password baru',
            obscureText: _obscureConfirm,
            errorText: _confirmErr,
            textInputAction: TextInputAction.done,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscureConfirm = !_obscureConfirm),
              icon: Icon(
                _obscureConfirm
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: _obscureConfirm
                  ? 'Tampilkan password'
                  : 'Sembunyikan password',
            ),
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            label: 'Simpan password',
            loading: auth.loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

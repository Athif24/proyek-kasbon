import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../providers/auth_provider.dart';
import '../validators/auth_validators.dart';
import '../widgets/auth_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  String? _emailErr;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final err = AuthValidators.email(_email.text);
    setState(() => _emailErr = err);
    if (err != null) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendReset(_email.text);
    if (!mounted || !ok) return;
    context.push(
      Uri(
        path: RoutePaths.checkEmail,
        queryParameters: {'email': _email.text.trim()},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    return AuthScaffold(
      title: 'Lupa password',
      subtitle: 'Kami kirim tautan untuk membuat password baru ke email Anda.',
      leading: AuthBackButton(onPressed: () => context.pop()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorText(auth.error),
          AuthField(
            label: 'Email',
            controller: _email,
            hint: 'nama@email.com',
            keyboardType: TextInputType.emailAddress,
            errorText: _emailErr,
            textInputAction: TextInputAction.done,
            onChanged: (_) =>
                ref.read(authControllerProvider.notifier).clearError(),
          ),
          const SizedBox(height: 16),
          AuthPrimaryButton(
            label: 'Kirim tautan reset',
            loading: auth.loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 10),
          AuthFooterLink(
            text: 'Ingat password? ',
            action: 'Masuk',
            onTap: () => context.go(RoutePaths.login),
          ),
        ],
      ),
    );
  }
}

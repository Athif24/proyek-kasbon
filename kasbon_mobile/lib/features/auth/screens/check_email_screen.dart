import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_widgets.dart';

class CheckEmailScreen extends ConsumerStatefulWidget {
  const CheckEmailScreen({super.key, this.email});
  final String? email;

  @override
  ConsumerState<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends ConsumerState<CheckEmailScreen> {
  Timer? _timer;
  int _secondsLeft = 60;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _secondsLeft = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    final email = widget.email?.trim();
    if (email == null || email.isEmpty) return;
    final ok = await ref.read(authControllerProvider.notifier).sendReset(email);
    if (!mounted) return;
    if (ok) {
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan reset dikirim ulang.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final canResend =
        _secondsLeft == 0 && (widget.email?.trim().isNotEmpty ?? false);

    return AuthScaffold(
      title: 'Cek email Anda',
      subtitle: 'Jika email terdaftar, tautan reset password sudah dikirim.',
      leading: AuthBackButton(onPressed: () => context.go(RoutePaths.login)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthErrorText(auth.error),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Buka tautan di email, buat password baru, lalu kembali ke sini untuk masuk. Belum ada? Periksa folder Spam.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.arang,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            label: 'Kembali ke Masuk',
            onPressed: () => context.go(RoutePaths.login),
          ),
          const SizedBox(height: 12),
          AuthSecondaryButton(
            label: _secondsLeft > 0
                ? 'Kirim ulang ($_secondsLeft dtk)'
                : 'Kirim ulang',
            onPressed: canResend && !auth.loading ? _resend : () {},
          ),
        ],
      ),
    );
  }
}

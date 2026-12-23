import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/ui_button.dart';
import '../../auth/providers/auth_gate_provider.dart';
import '../../auth/providers/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cekDatabase();
  }

  Future<void> _cekDatabase() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Query sederhana untuk memastikan database benar-benar terbuka.
      await ref.read(databaseProvider).customSelect('SELECT 1 AS hasil').get();
      await ref.read(notificationServiceProvider).initialize();
      await ref.read(reminderSchedulerProvider).rescheduleAll();
      // Splash minimal tampil sekitar 1 detik.
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _loading = false);

      // 6A: tentukan tujuan berdasarkan auth/owner gate (best-effort).
      String destination = RoutePaths.home;
      try {
        final gate = ref.read(authGateProvider);
        if (!gate.state.initialized) {
          await ref.read(authGateProvider.notifier).initialize();
        }
        if (!mounted) return;
        final state = ref.read(authGateProvider).state;
        if (state.isOwnerAllowed) {
          // Sinkron profil di latar: jangan menunggu, error ditelan, pending tetap.
          unawaited(
            ref.read(profileSyncServiceProvider).syncIfNeeded().catchError((_) {}),
          );
          destination = RoutePaths.home;
        } else {
          destination = RoutePaths.login;
        }
      } catch (_) {
        // Firebase belum siap (mis. test) -> fallback beranda seperti perilaku lama.
        destination = RoutePaths.home;
      }
      if (!mounted) return;
      context.go(destination);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Database lokal gagal dibuka. Silakan coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.arang,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.arang,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppDimens.screenPadding),
              child: _error != null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 56,
                          color: AppColors.hutang,
                          semanticLabel: 'Galat database',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: AppTypography.secondary.copyWith(
                            color: AppColors.putih,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        UiButton(
                          label: 'Coba lagi',
                          variant: UiButtonVariant.dark,
                          fullWidth: false,
                          onPressed: _cekDatabase,
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          AssetPaths.logoKasbon,
                          width: 260,
                          errorBuilder: (_, _, _) => Text(
                            'Kasbon',
                            style: AppTypography.screenTitle.copyWith(
                              color: AppColors.putih,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Pengingat hutang & piutang',
                          style: AppTypography.secondary.copyWith(
                            fontSize: 13,
                            color: AppColors.teksAtasGelapSekunder,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (_loading) ...[
                          const SizedBox(height: 24),
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: AppColors.emas,
                              strokeWidth: 2,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

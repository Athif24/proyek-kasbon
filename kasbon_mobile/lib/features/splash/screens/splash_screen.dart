import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/asset_paths.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/service_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../routes/route_names.dart';
import '../../../widgets/app_button.dart';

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
      context.go(RoutePaths.home);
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
    return Scaffold(
      backgroundColor: AppColors.arang,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _error != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 56, color: AppColors.hutang),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.putih,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    AppButton(label: 'Coba lagi', onPressed: _cekDatabase),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      AssetPaths.logoKasbon,
                      width: 240,
                      errorBuilder: (_, _, _) => const Text(
                        'Kasbon',
                        style: AppTextStyles.heading,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Pengingat hutang & piutang',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.putih,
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
    );
  }
}

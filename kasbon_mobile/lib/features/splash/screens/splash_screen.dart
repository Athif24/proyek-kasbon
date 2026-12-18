import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Tahap 6: cek token tersimpan lalu arahkan ke Beranda/Login.
    // Tahap 1: splash tersedia sebagai route, start app langsung ke Beranda.
    return const Scaffold(
      backgroundColor: AppColors.krem,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.account_balance_wallet, size: 64, color: AppColors.emas),
            SizedBox(height: 16),
            Text('Kasbon', style: AppTextStyles.heading),
            SizedBox(height: 8),
            Text('Pengingat hutang & piutang', style: AppTextStyles.caption),
          ],
        ),
      ),
    );
  }
}

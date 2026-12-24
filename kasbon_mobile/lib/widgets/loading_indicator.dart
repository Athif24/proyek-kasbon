import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class LoadingIndicator extends StatelessWidget {
  const LoadingIndicator({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: AppColors.emas),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(message!),
          ],
        ],
      ),
    );
  }
}

/// Garis tipis di tepi atas saat refresh berlangsung sementara data lama tetap tampil.
/// Memakai Stack agar kemunculannya tidak menggeser konten.
class RefreshOverlay extends StatelessWidget {
  const RefreshOverlay({
    super.key,
    required this.refreshing,
    required this.child,
  });

  final bool refreshing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (refreshing)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 2.5,
              child: LinearProgressIndicator(
                minHeight: 2.5,
                color: AppColors.emas,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
      ],
    );
  }
}
